"""Watch GitHub Actions CI for a pushed commit and optionally feed failures to agy."""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path
from typing import Any

API_ROOT = "https://api.github.com"
ERROR_KEYWORDS = (
    "ERROR:",
    "SCRIPT ERROR:",
    "FAILURE:",
    "Execution failed",
    "Parse Error:",
    "Process completed with exit code",
    "Fatal signal",
)


class _NoRedirectHandler(urllib.request.HTTPRedirectHandler):
    """Capture 3xx Location headers instead of forwarding auth across domains."""

    def redirect_request(self, req: Any, fp: Any, code: int, msg: str, headers: Any, newurl: str) -> None:
        return None


def _run_git(args: list[str], cwd: Path) -> str:
    """Run a read-only git command and return stripped stdout."""
    res = subprocess.run(
        ["git", *args],
        cwd=str(cwd),
        capture_output=True,
        text=True,
        check=True,
    )
    return res.stdout.strip()


def resolve_tag_commit(tag: str, cwd: Path, remote: str = "origin") -> str:
    """Resolve a git tag to its commit SHA locally, falling back to `git ls-remote` when tags aren't fetched."""
    try:
        return _run_git(["rev-parse", f"{tag}^{{commit}}"], cwd)
    except subprocess.CalledProcessError:
        pass

    ls_out = _run_git(["ls-remote", "--tags", remote, f"refs/tags/{tag}^{{}}", f"refs/tags/{tag}"], cwd)
    peeled_sha = ""
    direct_sha = ""
    for line in ls_out.splitlines():
        parts = line.split()
        if len(parts) < 2:
            continue
        obj_sha, ref_name = parts[0].strip(), parts[1].strip()
        if ref_name == f"refs/tags/{tag}^{{}}":
            peeled_sha = obj_sha
        elif ref_name == f"refs/tags/{tag}":
            direct_sha = obj_sha

    resolved = peeled_sha or direct_sha
    if not resolved:
        raise RuntimeError(f"Could not resolve git tag '{tag}' locally or on '{remote}'.")
    return resolved


def parse_github_repo(remote_url: str) -> tuple[str, str]:
    """Extract (owner, repo) from an HTTPS or SSH GitHub remote URL."""
    cleaned = remote_url.strip()
    if cleaned.endswith(".git"):
        cleaned = cleaned[:-4]
    https_match = re.search(r"github\.com[:/]([^/]+)/([^/]+)$", cleaned)
    if not https_match:
        raise ValueError(f"Unsupported GitHub remote URL: {remote_url}")
    return https_match.group(1), https_match.group(2)


def _resolve_token(cli_token: str | None) -> str:
    """Resolve GitHub token from CLI argument, GITHUB_TOKEN, or GH_TOKEN environment variable."""
    token = (cli_token or os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN") or "").strip()
    return token


def _has_authenticated_gh() -> bool:
    """Return True when the `gh` CLI is installed and already authenticated."""
    gh_bin = shutil.which("gh")
    if not gh_bin:
        return False
    try:
        proc = subprocess.run(
            [gh_bin, "auth", "status"],
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )
        return proc.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def _api_endpoint(url: str) -> str:
    if url.startswith(API_ROOT + "/"):
        return url[len(API_ROOT) + 1 :]
    return url


def _github_headers(token: str) -> dict[str, str]:
    headers = {
        "Accept": "application/vnd.github+json",
        "User-Agent": "vocab-game-ci-watcher/1.0",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    if token:
        headers["Authorization"] = f"Bearer {token}"
    return headers


def github_get_json(url: str, token: str, use_gh: bool = False) -> dict[str, Any]:
    """Fetch JSON from GitHub REST API (via `gh api` when `use_gh=True` and no token)."""
    if not token and use_gh:
        gh_bin = shutil.which("gh") or "gh"
        res = subprocess.run(
            [gh_bin, "api", _api_endpoint(url)],
            capture_output=True,
            text=True,
            timeout=30,
            check=True,
        )
        return json.loads(res.stdout)
    req = urllib.request.Request(url, headers=_github_headers(token))
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def download_run_logs_zip(owner: str, repo: str, run_id: int, token: str, use_gh: bool = False) -> bytes:
    """Download GitHub Actions workflow logs ZIP without leaking Authorization to Azure Blob."""
    endpoint = f"repos/{owner}/{repo}/actions/runs/{run_id}/logs"
    if not token and use_gh:
        gh_bin = shutil.which("gh") or "gh"
        res = subprocess.run(
            [gh_bin, "api", endpoint],
            capture_output=True,
            timeout=60,
            check=False,
        )
        if res.returncode != 0:
            err_msg = res.stderr.decode("utf-8", errors="replace").strip() or f"gh api exited {res.returncode}"
            raise RuntimeError(err_msg)
        return res.stdout

    url = f"{API_ROOT}/{endpoint}"
    opener = urllib.request.build_opener(_NoRedirectHandler())
    req = urllib.request.Request(url, headers=_github_headers(token))
    try:
        with opener.open(req, timeout=60) as resp:
            return resp.read()
    except urllib.error.HTTPError as err:
        if err.code not in (301, 302, 303, 307, 308):
            raise
        redirect_url = err.headers.get("Location", "")
        if not redirect_url:
            raise
        # Pre-signed Azure Blob URLs reject forwarded GitHub Bearer headers.
        clean_req = urllib.request.Request(redirect_url, headers={"User-Agent": "vocab-game-ci-watcher/1.0"})
        with urllib.request.urlopen(clean_req, timeout=60) as blob_resp:
            return blob_resp.read()


def find_matching_run(
    owner: str,
    repo: str,
    sha: str,
    token: str,
    workflow_name: str | None = None,
    branch: str | None = None,
    preferred_ref: str | None = None,
    use_gh: bool = False,
) -> dict[str, Any] | None:
    """Return the newest workflow run for a commit SHA (optionally scoped to branch or tag)."""
    query: dict[str, Any] = {"head_sha": sha, "per_page": 20}
    if branch and branch != "HEAD":
        query["branch"] = branch
    params = urllib.parse.urlencode(query)
    url = f"{API_ROOT}/repos/{owner}/{repo}/actions/runs?{params}"
    payload = github_get_json(url, token, use_gh=use_gh)
    runs = payload.get("workflow_runs") or []
    if workflow_name:
        runs = [r for r in runs if r.get("name") == workflow_name]
    if branch and branch != "HEAD":
        runs = [r for r in runs if r.get("head_branch") == branch]
    if preferred_ref:
        ref_runs = [r for r in runs if r.get("head_branch") == preferred_ref]
        if ref_runs:
            runs = ref_runs
    if not runs:
        return None
    runs.sort(key=lambda r: int(r.get("run_number", 0)), reverse=True)
    return runs[0]


def fetch_failed_jobs_and_steps(
    owner: str,
    repo: str,
    run_id: int,
    token: str,
    use_gh: bool = False,
) -> list[dict[str, Any]]:
    """Return failing jobs and their failed steps for a workflow run."""
    url = f"{API_ROOT}/repos/{owner}/{repo}/actions/runs/{run_id}/jobs?per_page=50"
    payload = github_get_json(url, token, use_gh=use_gh)
    failed: list[dict[str, Any]] = []
    for job in payload.get("jobs") or []:
        if job.get("conclusion") in (None, "success", "skipped", "neutral"):
            continue
        bad_steps = [
            step.get("name", "")
            for step in (job.get("steps") or [])
            if step.get("conclusion") not in (None, "success", "skipped", "neutral")
        ]
        failed.append(
            {
                "name": job.get("name", "unknown-job"),
                "conclusion": job.get("conclusion", "failure"),
                "html_url": job.get("html_url", ""),
                "failed_steps": bad_steps,
            }
        )
    return failed


def _strip_ansi_and_timestamp(line: str) -> str:
    no_ts = re.sub(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z\s?", "", line)
    return re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", no_ts)


def _normalize_token(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "", text.lower())


def extract_failure_excerpt(zip_bytes: bytes, failed_jobs: list[dict[str, Any]], max_lines: int = 120) -> str:
    """Extract relevant error lines and trailing context for failed jobs/steps from a GitHub logs ZIP."""
    job_tokens = [_normalize_token(j.get("name", "")) for j in failed_jobs if j.get("name")]
    step_tokens = [
        _normalize_token(s)
        for j in failed_jobs
        for s in (j.get("failed_steps") or [])
        if s
    ]

    sections: list[str] = []
    with zipfile.ZipFile(io.BytesIO(zip_bytes)) as zf:
        txt_names = sorted(n for n in zf.namelist() if n.endswith(".txt") and "/" in n)
        matched_names = [
            n
            for n in txt_names
            if (not job_tokens or any(jt in _normalize_token(n.split("/", 1)[0]) for jt in job_tokens))
            and (not step_tokens or any(st in _normalize_token(n) for st in step_tokens))
        ]
        target_names = matched_names or [
            n for n in txt_names if not job_tokens or any(jt in _normalize_token(n.split("/", 1)[0]) for jt in job_tokens)
        ] or txt_names[:5]

        for name in target_names:
            raw_text = zf.read(name).decode("utf-8", errors="replace")
            lines = [_strip_ansi_and_timestamp(ln) for ln in raw_text.splitlines()]
            hit_indices: set[int] = set()
            for idx, line in enumerate(lines):
                if any(kw in line for kw in ERROR_KEYWORDS):
                    for ctx in range(max(0, idx - 3), min(len(lines), idx + 8)):
                        hit_indices.add(ctx)
            tail_start = max(0, len(lines) - max_lines)
            for idx in range(tail_start, len(lines)):
                hit_indices.add(idx)

            chosen = [lines[i] for i in sorted(hit_indices)][-max_lines:]
            sections.append(f"=== {name} ===\n" + "\n".join(chosen))

    return "\n\n".join(sections).strip()


def build_agy_prompt(
    branch: str,
    sha: str,
    run: dict[str, Any],
    failed_jobs: list[dict[str, Any]],
    excerpt: str,
) -> str:
    """Format a structured repair prompt for agy."""
    job_summary_lines = [
        f"- Job: {j['name']} ({j['conclusion']}), failed steps: {', '.join(j['failed_steps']) or 'unknown'}"
        for j in failed_jobs
    ]
    return (
        f"GitHub Actions CI failed on branch `{branch}` at commit `{sha[:8]}`.\n"
        f"Workflow: {run.get('name', 'CI')} (#{run.get('run_number', '?')})\n"
        f"URL: {run.get('html_url', '')}\n\n"
        f"Failed jobs:\n" + ("\n".join(job_summary_lines) or "- See log excerpt below") + "\n\n"
        "Relevant CI log excerpt:\n```text\n"
        f"{excerpt}\n"
        "```\n\n"
        "Diagnose the root cause, fix the affected files in this workspace, run the applicable local checks, "
        "and report what was fixed. Do NOT run `git push`."
    )


def feed_to_agy(prompt: str, cwd: Path, new_chat: bool = False, auto_approve: bool = False) -> int:
    """Invoke local agy CLI interactively (-i) or headless with --auto-approve (-p --dangerously-skip-permissions)."""
    agy_bin = shutil.which("agy")
    if not agy_bin:
        print("Error: `agy` executable not found on PATH.", file=sys.stderr)
        return 127
    cmd = [agy_bin]
    if not new_chat:
        cmd.append("-c")
    if auto_approve:
        # Headless -p mode cannot prompt for command approval; pass --dangerously-skip-permissions explicitly.
        cmd.extend(["--mode", "auto", "--dangerously-skip-permissions", "-p", prompt])
    else:
        cmd.extend(["-i", prompt])
    proc = subprocess.run(cmd, cwd=str(cwd))
    return proc.returncode


def _parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Watch GitHub Actions CI for HEAD and feed failures to agy.")
    parser.add_argument("--repo", help="GitHub repository in owner/name form (defaults to git origin).")
    parser.add_argument("--sha", help="Commit SHA to watch (defaults to git rev-parse HEAD).")
    parser.add_argument("--branch", help="Branch name for reporting (defaults to current branch).")
    parser.add_argument("--tag", help="Git tag name pushed for a release run (resolves tag commit SHA).")
    parser.add_argument("--run-id", type=int, help="Watch a specific GitHub Actions run ID directly.")
    parser.add_argument("--token", help="Read-only GitHub token (defaults to GITHUB_TOKEN env var).")
    parser.add_argument("--workflow", default="Cloud Build & Export (Godot CI)", help="Workflow display name filter.")
    parser.add_argument("--interval", type=int, default=15, help="Polling interval in seconds (default: 15).")
    parser.add_argument("--timeout", type=int, default=1800, help="Max wait in seconds (default: 1800).")
    parser.add_argument("--feed-agy", action="store_true", help="Invoke `agy` with the CI failure details.")
    parser.add_argument(
        "--auto-approve",
        action="store_true",
        help="With --feed-agy, run headless `-p --dangerously-skip-permissions` instead of interactive `-i`.",
    )
    parser.add_argument("--new-chat", action="store_true", help="Start a fresh agy conversation instead of `-c`.")
    return parser.parse_args(argv)


def _format_failed_jobs_summary(failed_jobs: list[dict[str, Any]]) -> str:
    if not failed_jobs:
        return "- See run URL for job details"
    lines: list[str] = []
    for j in failed_jobs:
        steps_txt = ", ".join(j.get("failed_steps") or []) or "unknown"
        url_txt = f" ({j['html_url']})" if j.get("html_url") else ""
        lines.append(f"- Job: {j['name']} ({j['conclusion']}), failed steps: {steps_txt}{url_txt}")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    args = _parse_args(argv)
    repo_root = Path.cwd()
    token = _resolve_token(args.token)
    use_gh = (not token) and _has_authenticated_gh()
    if not token and not use_gh:
        print(
            "Warning: GITHUB_TOKEN is not set and `gh` is not authenticated. Status polling works on public repos, "
            "but downloading step log ZIPs requires GITHUB_TOKEN or `gh auth`.",
            file=sys.stderr,
        )

    if args.repo:
        owner, repo = args.repo.split("/", 1)
    else:
        owner, repo = parse_github_repo(_run_git(["remote", "get-url", "origin"], repo_root))

    if args.run_id:
        sha = args.sha or ""
        ref_label = args.tag or args.branch or f"run-{args.run_id}"
        query_branch: str | None = None
        preferred_ref: str | None = None
    elif args.tag:
        sha = args.sha or resolve_tag_commit(args.tag, repo_root)
        ref_label = args.tag
        query_branch = None
        preferred_ref = args.tag
    else:
        sha = args.sha or _run_git(["rev-parse", "HEAD"], repo_root)
        ref_label = args.branch or _run_git(["rev-parse", "--abbrev-ref", "HEAD"], repo_root)
        query_branch = ref_label
        preferred_ref = None
    deadline = time.monotonic() + args.timeout

    sha_tag = f" @ {sha[:8]}" if sha else ""
    print(f"Watching {owner}/{repo} [{ref_label}{sha_tag}]...")
    run: dict[str, Any] | None = None
    last_state = ""

    while time.monotonic() < deadline:
        if args.run_id:
            run = github_get_json(f"{API_ROOT}/repos/{owner}/{repo}/actions/runs/{args.run_id}", token, use_gh=use_gh)
        else:
            run = find_matching_run(
                owner,
                repo,
                sha,
                token,
                args.workflow,
                query_branch,
                preferred_ref=preferred_ref,
                use_gh=use_gh,
            )

        if run is None:
            if last_state != "waiting":
                print("Waiting for GitHub Actions run to appear...")
                last_state = "waiting"
            time.sleep(args.interval)
            continue

        status = str(run.get("status", "unknown"))
        conclusion = str(run.get("conclusion") or "")
        state_label = f"{status}:{conclusion}"
        if state_label != last_state:
            print(f"Run #{run.get('run_number')} ({run.get('html_url')}) -> {status} {conclusion}".strip())
            last_state = state_label

        if status == "completed":
            break
        time.sleep(args.interval)

    if run is None or run.get("status") != "completed":
        print("Timed out waiting for GitHub Actions run completion.", file=sys.stderr)
        return 2

    sha = sha or str(run.get("head_sha") or "unknown")
    if args.run_id and not (args.tag or args.branch):
        ref_label = str(run.get("head_branch") or ref_label)

    if run.get("conclusion") == "success":
        artifacts_payload = github_get_json(
            f"{API_ROOT}/repos/{owner}/{repo}/actions/runs/{run['id']}/artifacts",
            token,
            use_gh=use_gh,
        )
        names = [a.get("name", "") for a in (artifacts_payload.get("artifacts") or [])]
        print(f"CI PASSED! Artifacts: {', '.join(names) if names else 'none'}")
        return 0

    run_id = int(run["id"])
    failed_jobs = fetch_failed_jobs_and_steps(owner, repo, run_id, token, use_gh=use_gh)
    jobs_summary = _format_failed_jobs_summary(failed_jobs)
    excerpt = ""
    if token or use_gh:
        try:
            zip_bytes = download_run_logs_zip(owner, repo, run_id, token, use_gh=use_gh)
            excerpt = extract_failure_excerpt(zip_bytes, failed_jobs)
        except (urllib.error.URLError, urllib.error.HTTPError, subprocess.CalledProcessError, zipfile.BadZipFile, OSError, RuntimeError) as exc:
            excerpt = (
                f"Failed jobs:\n{jobs_summary}\n\n"
                f"(Full log ZIP unavailable from this environment: {exc})"
            )
    else:
        excerpt = (
            f"Failed jobs:\n{jobs_summary}\n\n"
            "(Cannot download full log ZIP without GITHUB_TOKEN or authenticated `gh`; "
            "set GITHUB_TOKEN to a read-only Actions PAT.)"
        )

    tmp_dir = repo_root / ".tmp"
    tmp_dir.mkdir(parents=True, exist_ok=True)
    log_out = tmp_dir / f"ci_failure_{run_id}.log"
    log_out.write_text(excerpt + "\n", encoding="utf-8")
    print(f"\nCI FAILED ({run.get('conclusion')}). Saved failure excerpt -> {log_out}")
    print(excerpt)

    prompt = build_agy_prompt(ref_label, sha, run, failed_jobs, excerpt)
    if args.feed_agy:
        mode_note = "headless (--dangerously-skip-permissions)" if args.auto_approve else "interactive (-i)"
        print(f"\nFeeding failure details to agy [{mode_note}]...")
        return feed_to_agy(prompt, repo_root, new_chat=args.new_chat, auto_approve=args.auto_approve)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
