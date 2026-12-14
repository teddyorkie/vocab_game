"""CI helper to configure Android export_presets.cfg and unpack android_source.zip."""

from __future__ import annotations

import argparse
from pathlib import Path
import re
import zipfile


def patch_export_presets(
    cfg_path: Path,
    *,
    build_mode: str,
    version_code: int,
    version_name: str,
    target_sdk: str,
    keystore_path: str = "",
    keystore_user: str = "",
) -> str:
    """Update Android preset options in a working copy of export_presets.cfg."""
    text = cfg_path.read_text(encoding="utf-8")
    is_aab = build_mode == "play_store_aab"

    updates: dict[str, str] = {
        "gradle_build/use_gradle_build": "true" if is_aab else "false",
        "gradle_build/export_format": "1" if is_aab else "0",
        "gradle_build/target_sdk": f'"{target_sdk}"' if is_aab else '""',
        "version/code": str(version_code),
        "version/name": f'"{version_name}"',
    }
    if keystore_path:
        updates["keystore/release"] = f'"{keystore_path}"'
    if keystore_user:
        updates["keystore/release_user"] = f'"{keystore_user}"'

    # Only mutate inside [preset.1] / [preset.1.options] (Android preset)
    section_re = re.compile(r"^(\[preset\.1(?:\.options)?\].*?)(?=^\[preset\.2|\Z)", re.DOTALL | re.MULTILINE)
    match = section_re.search(text)
    if match is None:
        raise ValueError("Could not find Android preset [preset.1] in export_presets.cfg")

    android_block = match.group(1)
    for key, val in updates.items():
        key_re = re.compile(rf"^{re.escape(key)}=.*$", re.MULTILINE)
        if key_re.search(android_block):
            android_block = key_re.sub(f"{key}={val}", android_block, count=1)
        else:
            android_block = android_block.rstrip() + f"\n{key}={val}\n"

    updated = text[: match.start(1)] + android_block + text[match.end(1) :]
    cfg_path.write_text(updated, encoding="utf-8")
    return updated


def unpack_android_template(templates_root: Path, dest_dir: Path) -> Path:
    """Find android_source.zip under Godot export_templates and extract into android/build."""
    candidates = sorted(templates_root.glob("**/android_source.zip"))
    if not candidates:
        raise FileNotFoundError(f"android_source.zip not found under {templates_root}")
    src_zip = candidates[-1]
    dest_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(src_zip, "r") as zf:
        zf.extractall(dest_dir)
    return src_zip


def main() -> None:
    parser = argparse.ArgumentParser(description="Prepare Godot Android export presets for CI")
    parser.add_argument("--presets", type=Path, default=Path("export_presets.cfg"))
    parser.add_argument("--build-mode", choices=["play_store_aab", "debug_apk"], required=True)
    parser.add_argument("--version-code", type=int, required=True)
    parser.add_argument("--version-name", required=True)
    parser.add_argument("--target-sdk", default="35")
    parser.add_argument("--keystore-path", default="")
    parser.add_argument("--keystore-user", default="")
    parser.add_argument("--templates-root", type=Path, default=None)
    parser.add_argument("--android-build-dir", type=Path, default=Path("android/build"))
    args = parser.parse_args()

    patch_export_presets(
        args.presets,
        build_mode=args.build_mode,
        version_code=args.version_code,
        version_name=args.version_name,
        target_sdk=args.target_sdk,
        keystore_path=args.keystore_path,
        keystore_user=args.keystore_user,
    )
    print(f"Patched {args.presets} for mode={args.build_mode} v={args.version_name} ({args.version_code})")

    if args.templates_root is not None and args.build_mode == "play_store_aab":
        used_zip = unpack_android_template(args.templates_root, args.android_build_dir)
        print(f"Unpacked {used_zip} -> {args.android_build_dir}")


if __name__ == "__main__":
    main()
