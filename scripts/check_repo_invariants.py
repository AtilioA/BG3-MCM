"""Check BG3-MCM repo-local invariants that generic bg3-lint cannot own.

Checks:
1. No `_Class:New(...)` or `_Class.New(...)` calls (`_Class` only defines `Create`;
   instances use `ClassName:New(...)` or `setmetatable({}, ClassName)`).
2. Every `*.test.lua` under `Shared|Client|Server/DribbleSpec/` is required from
   its context's `DribbleSpec/_Init.lua`, and every listed test exists on disk.
3. `.vscode/schema.json` matches generated `BlueprintContract.lua` (via
   `scripts/sync_blueprint_contract.py --check`).
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
LUA_ROOT = REPO / "Mod Configuration Menu" / "Mods" / "BG3MCM" / "ScriptExtender" / "Lua"

LUA_BLOCK_COMMENT = re.compile(r"--\[(=*)\[.*?\]\1\]", re.S)
LUA_LINE_COMMENT = re.compile(r"""^((?:[^"'-]|"[^"]*"|'[^']*'|-(?!-))*)--.*$""", re.M)
CLASS_NEW_CALL = re.compile(r"\b_Class\s*[:.]\s*New\s*\(")
REQUIRE_TEST = re.compile(r"""Ext\.Require\(\s*["']((?:Shared|Client|Server)/DribbleSpec/[^"']+\.test\.lua)["']\s*\)""")


def strip_lua_comments(text: str) -> str:
    # Preserve line numbers by replacing comment text with matching newlines.
    def keep_newlines(match: re.Match[str]) -> str:
        return "\n" * match.group(0).count("\n")

    no_block = LUA_BLOCK_COMMENT.sub(keep_newlines, text)
    return LUA_LINE_COMMENT.sub(r"\1", no_block)


def check_no_class_new() -> list[str]:
    errors: list[str] = []
    for path in sorted(LUA_ROOT.rglob("*.lua")):
        rel = path.relative_to(REPO).as_posix()
        if "/Lib/" in f"/{rel}/":
            continue
        cleaned = strip_lua_comments(path.read_text(encoding="utf-8", errors="replace"))
        for lineno, line in enumerate(cleaned.splitlines(), start=1):
            if CLASS_NEW_CALL.search(line):
                errors.append(
                    f"{rel}:{lineno}: `_Class` has no `New`; define classes with `_Class:Create(...)` "
                    "and instantiate with `ClassName:New(...)`."
                )
    return errors


def check_dribblespec_registration() -> list[str]:
    errors: list[str] = []
    for context in ("Shared", "Client", "Server"):
        spec_dir = LUA_ROOT / context / "DribbleSpec"
        if not spec_dir.is_dir():
            continue
        init_file = spec_dir / "_Init.lua"
        if not init_file.is_file():
            errors.append(f"{spec_dir.relative_to(REPO).as_posix()}: missing `_Init.lua`.")
            continue
        cleaned = strip_lua_comments(init_file.read_text(encoding="utf-8", errors="replace"))
        listed = set(REQUIRE_TEST.findall(cleaned))
        on_disk = {
            f"{context}/DribbleSpec/{p.relative_to(spec_dir).as_posix()}"
            for p in spec_dir.rglob("*.test.lua")
        }
        for missing in sorted(on_disk - listed):
            errors.append(
                f"{init_file.relative_to(REPO).as_posix()}: test file `{missing}` is on disk but not required in `_Init.lua`."
            )
        for ghost in sorted(listed - on_disk):
            errors.append(
                f"{init_file.relative_to(REPO).as_posix()}: required test `{ghost}` does not exist on disk."
            )
    return errors


def check_blueprint_contract() -> list[str]:
    proc = subprocess.run(
        [sys.executable, str(REPO / "scripts" / "sync_blueprint_contract.py"), "--check"],
        capture_output=True,
        text=True,
        cwd=REPO,
    )
    if proc.returncode != 0:
        msg = (proc.stdout + proc.stderr).strip() or "sync_blueprint_contract.py --check failed"
        return [f"BlueprintContract drift: {msg}"]
    return []


def main() -> int:
    errors = []
    errors.extend(check_no_class_new())
    errors.extend(check_dribblespec_registration())
    errors.extend(check_blueprint_contract())
    if errors:
        for err in errors:
            print(err, file=sys.stderr)
        return 1
    print("OK: repo invariants passed (_Class:New, DribbleSpec _Init registration, BlueprintContract parity).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
