#!/usr/bin/env python3
"""Fail on code that the live page's Content-Security-Policy would block.

    python3 tests/web/check_csp.py

The homeserver serves /game/bob with the policy in homeserver_csp.txt
(a copy of its nginx $csp_policy map, which a Homeserver test keeps in
sync). It allows WebAssembly ('wasm-unsafe-eval') but not eval(), and
it only lets the page talk to its own origin plus a few CDNs. Twice a
change worked locally and broke live because nothing checked this:
JavaScriptBridge.eval() silenced the music and the arcade button.

Static and fast, so it runs before the browser smoke test (smoke.py),
which then proves the real build under the real header.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CSP_FILE = Path(__file__).with_name("homeserver_csp.txt")

# Godot scripts that ship (tests/ is excluded from the export and talks
# about the forbidden call on purpose).
GD_FORBIDDEN = [
    (re.compile(r"JavaScriptBridge\s*\.\s*eval\b"),
     "JavaScriptBridge.eval needs 'unsafe-eval'; use JavaScriptBridge.get_interface()"),
]

# Hand-written page code: the Godot page shell and the old JS intro.
JS_FORBIDDEN = [
    (re.compile(r"(?<![\w.$])eval\s*\("), "eval() needs 'unsafe-eval'"),
    (re.compile(r"\bnew\s+Function\s*\("), "new Function() needs 'unsafe-eval'"),
    (re.compile(r"\bset(?:Timeout|Interval)\s*\(\s*['\"`]"),
     "setTimeout/setInterval with a string needs 'unsafe-eval'; pass a function"),
    (re.compile(r"\bjavascript:", re.I), "javascript: URLs are blocked"),
]
URL_RE = re.compile(r"\b(?:https?:)?//([a-z0-9.-]+\.[a-z]{2,})", re.I)


def policy() -> dict[str, list[str]]:
    """The CSP as {directive: [sources]}."""
    out: dict[str, list[str]] = {}
    for part in CSP_FILE.read_text(encoding="utf-8").split(";"):
        words = part.split()
        if words:
            out[words[0]] = words[1:]
    return out


def gd_files() -> list[Path]:
    godot = ROOT / "godot"
    return sorted(p for p in godot.rglob("*.gd")
                  if "tests" not in p.relative_to(godot).parts)


def page_files() -> list[Path]:
    files = [ROOT / "godot" / "tools" / "web_shell.html", ROOT / "web" / "bob.html"]
    files += sorted((ROOT / "templates").glob("*.html"))
    files += sorted((ROOT / "static").glob("*.js"))
    return [p for p in files if p.is_file()]


def _strip_comments(text: str, suffix: str) -> str:
    """Drop comments (they may mention eval) but keep line numbers."""
    blank = lambda m: re.sub(r"[^\n]", " ", m.group(0))  # noqa: E731
    if suffix == ".gd":
        return re.sub(r"#[^\n]*", blank, text)
    text = re.sub(r"<!--.*?-->", blank, text, flags=re.S)
    text = re.sub(r"/\*.*?\*/", blank, text, flags=re.S)
    return re.sub(r"(?<![:'\"\\])//[^\n]*", blank, text)


def check() -> list[str]:
    csp = policy()
    problems: list[str] = []
    script_src = csp.get("script-src", [])
    if "'wasm-unsafe-eval'" not in script_src:
        problems.append(f"{CSP_FILE.name}: script-src lacks 'wasm-unsafe-eval', the engine cannot start")
    if "'unsafe-eval'" in script_src:
        problems.append(f"{CSP_FILE.name}: the live policy has no 'unsafe-eval'; this copy is stale")

    # Hosts any directive allows; everything else must stay same-origin.
    allowed_hosts = {s.split("//", 1)[1].rstrip("/") for v in csp.values() for s in v if "//" in s}

    def scan(path: Path, rules: list) -> None:
        text = _strip_comments(path.read_text(encoding="utf-8"), path.suffix)
        rel = path.relative_to(ROOT)
        for n, line in enumerate(text.splitlines(), 1):
            for pattern, why in rules:
                if pattern.search(line):
                    problems.append(f"{rel}:{n}: {why}")
            for host in URL_RE.findall(line):
                if host.lower() not in allowed_hosts:
                    problems.append(f"{rel}:{n}: {host} is not allowed by the CSP (same origin only)")

    for p in gd_files():
        scan(p, GD_FORBIDDEN)
    for p in page_files():
        scan(p, JS_FORBIDDEN)
    return problems


def main() -> int:
    problems = check()
    for p in problems:
        print(f"::error::{p}" if "GITHUB_ACTIONS" in __import__("os").environ else p)
    if not problems:
        print(f"CSP check: {len(gd_files())} scripts and {len(page_files())} pages are clean")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
