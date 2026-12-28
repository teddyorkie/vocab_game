"""Unit tests for scripts/watch_ci.py."""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import watch_ci  # noqa: E402


class WatchCiTests(unittest.TestCase):
    def test_resolve_tag_commit_local_hit(self) -> None:
        with mock.patch.object(watch_ci, "_run_git", return_value="abc12345") as m_git:
            sha = watch_ci.resolve_tag_commit("alpha-completed-v1.1.0", Path("."))
        self.assertEqual(sha, "abc12345")
        m_git.assert_called_once_with(["rev-parse", "alpha-completed-v1.1.0^{commit}"], Path("."))

    def test_resolve_tag_commit_falls_back_to_ls_remote_peeled(self) -> None:
        ls_output = (
            "ba8c1b225ee4f41ec18785d7e944fef56ea7a8d9\trefs/tags/alpha-completed-v1.2.2\n"
            "cb2e7acd7c844a3506bcec7dcfc4fe09b454d31b\trefs/tags/alpha-completed-v1.2.2^{}\n"
        )
        with mock.patch.object(
            watch_ci,
            "_run_git",
            side_effect=[subprocess.CalledProcessError(128, ["git"]), ls_output],
        ):
            sha = watch_ci.resolve_tag_commit("alpha-completed-v1.2.2", Path("."))
        self.assertEqual(sha, "cb2e7acd7c844a3506bcec7dcfc4fe09b454d31b")

    def test_resolve_tag_commit_falls_back_to_lightweight_tag(self) -> None:
        ls_output = "38f7c342c8e2b8aa6f5b2be30c7a1467cd4d6a88\trefs/tags/alpha-completed-v1.2.1\n"
        with mock.patch.object(
            watch_ci,
            "_run_git",
            side_effect=[subprocess.CalledProcessError(128, ["git"]), ls_output],
        ):
            sha = watch_ci.resolve_tag_commit("alpha-completed-v1.2.1", Path("."))
        self.assertEqual(sha, "38f7c342c8e2b8aa6f5b2be30c7a1467cd4d6a88")

    def test_github_get_json_uses_gh_api_when_no_token(self) -> None:
        proc = subprocess.CompletedProcess(["gh"], 0, stdout=json.dumps({"ok": True}), stderr="")
        with mock.patch.object(watch_ci.shutil, "which", return_value="/opt/antigravity/bin/gh"):
            with mock.patch.object(watch_ci.subprocess, "run", return_value=proc) as m_run:
                res = watch_ci.github_get_json("https://api.github.com/repos/o/r/actions/runs/1", "", use_gh=True)
        self.assertEqual(res, {"ok": True})
        m_run.assert_called_once()
        self.assertEqual(m_run.call_args.args[0], ["/opt/antigravity/bin/gh", "api", "repos/o/r/actions/runs/1"])

    def test_download_logs_zip_surfaces_gh_stderr(self) -> None:
        proc = subprocess.CompletedProcess(
            ["gh"], 1, stdout=b"", stderr=b"error connecting to results-receiver.actions.githubusercontent.com\n"
        )
        with mock.patch.object(watch_ci.shutil, "which", return_value="/opt/antigravity/bin/gh"):
            with mock.patch.object(watch_ci.subprocess, "run", return_value=proc):
                with self.assertRaisesRegex(RuntimeError, "results-receiver.actions.githubusercontent.com"):
                    watch_ci.download_run_logs_zip("o", "r", 1, "", use_gh=True)

    def test_main_handles_blocked_log_zip_gracefully(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            repo_dir = Path(tmpdir)
            run_payload = {
                "id": 999,
                "run_number": 31,
                "html_url": "https://github.com/o/r/actions/runs/999",
                "status": "completed",
                "conclusion": "failure",
                "head_sha": "cb2e7acd7c844a3506bcec7dcfc4fe09b454d31b",
                "head_branch": "alpha-completed-v1.2.1",
            }
            failed_jobs = [
                {
                    "name": "Headless Import & Automated Tests",
                    "conclusion": "failure",
                    "html_url": "https://github.com/o/r/actions/runs/999/job/1",
                    "failed_steps": ["Compile Check & Run Headless Tests"],
                }
            ]
            with (
                mock.patch.object(watch_ci.Path, "cwd", return_value=repo_dir),
                mock.patch.object(watch_ci, "_resolve_token", return_value=""),
                mock.patch.object(watch_ci, "_has_authenticated_gh", return_value=True),
                mock.patch.object(watch_ci, "_run_git", return_value="https://github.com/o/r.git"),
                mock.patch.object(watch_ci, "github_get_json", return_value=run_payload),
                mock.patch.object(watch_ci, "fetch_failed_jobs_and_steps", return_value=failed_jobs),
                mock.patch.object(watch_ci, "download_run_logs_zip", side_effect=RuntimeError("blocked redirect host")),
            ):
                rc = watch_ci.main(["--run-id", "999"])
            self.assertEqual(rc, 1)
            saved_log = (repo_dir / ".tmp" / "ci_failure_999.log").read_text(encoding="utf-8")
            self.assertIn("Headless Import & Automated Tests", saved_log)
            self.assertIn("blocked redirect host", saved_log)


if __name__ == "__main__":
    unittest.main()
