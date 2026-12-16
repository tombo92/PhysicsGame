#!/usr/bin/env python3
"""Browser smoke test of the built game, the way a phone sees it live.

    pip install -r tests/web/requirements.txt && python -m playwright install chromium
    python3 tests/web/smoke.py                 # web/ through router.py, live CSP
    python3 tests/web/smoke.py --url https://tombra.ddns.net   # after a deploy
    (set HOMESERVER_SMOKE_TOKEN in CI so the live WAF does not rate-limit the runner)

Local mode serves the committed web/ build through this repo's router.py
with the homeserver's real Content-Security-Policy (homeserver_csp.txt),
so what passes here also passes behind nginx. --url runs the same checks
against a deployed server and also compares its CSP header with that file.

For an upright and a sideways phone it checks that:
  - the page gets the expected CSP and the engine starts under it
    (loading screen gone = Godot is running and showed the menu),
  - nothing violates the CSP and nothing logs an error,
  - the canvas fills the screen and the page does not scroll sideways,
  - no music is fetched before the first tap, and it is after one.
Screenshots go to --shots (default /tmp/bob-smoke) for a human look.

What the menu looks like inside the canvas is checked in Godot itself
(godot/tests/test_layout.gd), where every control's rectangle is known.
"""

from __future__ import annotations

import argparse
import os
import re
import socket
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CSP_FILE = Path(__file__).with_name("homeserver_csp.txt")
PAGE = "/game/bob"

# A real phone browser's user agent: the homeserver's WAF turns away
# HeadlessChrome, also on the audio worklet requests.
UA = ("Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36")
VIEWPORTS = {
    "portrait": {"width": 390, "height": 844},
    "landscape": {"width": 844, "height": 390},
}
# Swiftshader (no GPU) compiles the engine slowly; a phone takes ~5 s.
READY_TIMEOUT_MS = 120_000
MUSIC_RE = re.compile(r"/music_[\w-]+\.ogg(\?|$)")

# Records CSP violations before any page script runs.
INIT_SCRIPT = """
window.__csp = [];
document.addEventListener('securitypolicyviolation', e =>
    window.__csp.push(e.violatedDirective + ' blocked ' + (e.blockedURI || 'inline/eval')
                      + ' at ' + (e.sourceFile || '?') + ':' + (e.lineNumber || 0)));
"""


def csp_directives(text: str) -> dict[str, set[str]]:
    out: dict[str, set[str]] = {}
    for part in text.split(";"):
        words = part.split()
        if words:
            out[words[0]] = set(words[1:])
    return out


def start_local_server() -> str:
    """Serve router.py with the live CSP on a free port; returns the base URL."""
    import uvicorn
    from fastapi import FastAPI, Request
    from fastapi.responses import HTMLResponse

    sys.path.insert(0, str(ROOT))
    import router as bob_router  # the module's own router.py

    csp = CSP_FILE.read_text(encoding="utf-8").strip()
    app = FastAPI()
    app.include_router(bob_router.router)

    @app.get("/game", response_class=HTMLResponse)
    async def arcade() -> str:  # where "Back to the arcade" goes
        return "<!doctype html><title>Arcade</title>"

    @app.middleware("http")
    async def headers(request: Request, call_next):
        response = await call_next(request)
        # Like nginx: the policy rides on the page, assets need none.
        if request.url.path.rstrip("/") == PAGE:
            response.headers["Content-Security-Policy"] = csp
        response.headers["X-Content-Type-Options"] = "nosniff"
        return response

    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    server = uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=port, log_level="warning"))
    threading.Thread(target=server.run, daemon=True).start()
    for _ in range(100):
        if server.started:
            return f"http://127.0.0.1:{port}"
        time.sleep(0.05)
    raise RuntimeError("local server did not start")


def launch(playwright, executable: str | None):
    args = ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
            "--autoplay-policy=no-user-gesture-required", f"--user-agent={UA}"]
    kwargs = {"args": args}
    if executable:
        kwargs["executable_path"] = executable
    return playwright.chromium.launch(**kwargs)


def check_viewport(browser, base: str, name: str, viewport: dict, shots: Path, live: bool) -> list[str]:
    problems: list[str] = []
    context = browser.new_context(viewport=viewport, device_scale_factor=2, is_mobile=True,
                                  has_touch=True, user_agent=UA)
    if live:
        host = re.sub(r"^https?://", "", base).split("/")[0].split(":")[0]
        context.add_cookies([{"name": "sec_consent", "value": "1", "domain": host, "path": "/"}])
        # The homeserver's smoke token (CI secret): its WAF otherwise answers
        # 429 to a CI runner IP that an earlier job's attack tests got banned.
        # The page only talks to its own origin, so the header goes nowhere else.
        token = os.environ.get("HOMESERVER_SMOKE_TOKEN", "")
        if token:
            context.set_extra_http_headers({"X-Smoke-Token": token})
    context.add_init_script(INIT_SCRIPT)
    page = context.new_page()
    errors: list[str] = []
    page.on("console", lambda m: errors.append(f"console.{m.type}: {m.text}")
            if m.type == "error" else None)
    page.on("pageerror", lambda e: errors.append(f"exception: {e}"))
    music: list[tuple[float, str, int]] = []
    page.on("response", lambda r: music.append((time.monotonic(), r.url, r.status))
            if MUSIC_RE.search(r.url) else None)
    failed: list[str] = []
    page.on("requestfailed", lambda r: failed.append(f"{r.url} ({r.failure})"))

    t0 = time.monotonic()
    response = page.goto(base + PAGE, wait_until="domcontentloaded")
    if response is None or response.status != 200:
        return [f"{name}: {PAGE} answered {response.status if response else 'nothing'}"]

    got = csp_directives(response.headers.get("content-security-policy", ""))
    want = csp_directives(CSP_FILE.read_text(encoding="utf-8"))
    if got != want:
        diff = sorted(f"{d}: live {sorted(got.get(d, []))} vs file {sorted(want.get(d, []))}"
                      for d in set(got) | set(want) if got.get(d) != want.get(d))
        problems.append(f"{name}: CSP header differs from {CSP_FILE.name}: " + "; ".join(diff))

    # Polled with evaluate(): wait_for_function() compiles its predicate
    # in the page, which this very CSP forbids, so it would never return.
    deadline = t0 + READY_TIMEOUT_MS / 1000
    while page.evaluate("!!document.getElementById('status')") and time.monotonic() < deadline:
        page.wait_for_timeout(250)
    if page.evaluate("!!document.getElementById('status')"):
        notice = page.evaluate("(document.getElementById('status-notice') || {}).textContent || ''")
        page.screenshot(path=str(shots / f"{name}-stuck.png"))
        return problems + [f"{name}: the game did not start within {READY_TIMEOUT_MS // 1000} s"
                           + (f" (page says: {notice.strip()})" if notice.strip() else "")] + errors
    ready_s = time.monotonic() - t0
    page.wait_for_timeout(1500)  # menu fade-in, hand-off from the loading screen
    page.screenshot(path=str(shots / f"{name}-menu.png"))

    layout = page.evaluate("""() => {
        const c = document.querySelector('canvas'), r = c ? c.getBoundingClientRect() : null;
        return {w: innerWidth, h: innerHeight, sw: document.documentElement.scrollWidth,
                cw: r && r.width, ch: r && r.height, cx: r && r.left, cy: r && r.top};
    }""")
    if layout["cw"] is None:
        problems.append(f"{name}: no canvas on the page")
    elif (abs(layout["cw"] - layout["w"]) > 1 or abs(layout["ch"] - layout["h"]) > 1
          or abs(layout["cx"]) > 1 or abs(layout["cy"]) > 1):
        problems.append(f"{name}: canvas {layout['cw']}x{layout['ch']} at {layout['cx']},{layout['cy']}"
                        f" does not fill the {layout['w']}x{layout['h']} screen")
    if layout["sw"] > layout["w"] + 1:
        problems.append(f"{name}: page is {layout['sw']} px wide on a {layout['w']} px screen")

    if music:
        problems.append(f"{name}: music fetched before the first tap: {music[0][1]}")
    # An empty spot in the top left corner: the tap unlocks audio and
    # must not start a level.
    page.touchscreen.tap(8, 8)
    deadline = time.monotonic() + 20
    while not music and time.monotonic() < deadline:
        page.wait_for_timeout(250)
    if not music:
        problems.append(f"{name}: no music request within 20 s of the first tap")
    elif any(status != 200 for _, _, status in music):
        problems.append(f"{name}: music answered {[(u, s) for _, u, s in music]}")
    page.wait_for_timeout(1000)
    page.screenshot(path=str(shots / f"{name}-after-tap.png"))

    violations = page.evaluate("window.__csp")
    problems += [f"{name}: CSP violation: {v}" for v in violations]
    problems += [f"{name}: {e}" for e in errors]
    problems += [f"{name}: request failed: {f}" for f in failed]
    print(f"  {name}: ready after {ready_s:.1f} s, music {'ok' if music else 'missing'}, "
          f"{len(violations)} CSP violations, {len(errors)} errors")
    context.close()
    return problems


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--url", help="test a deployed server instead, e.g. https://tombra.ddns.net")
    ap.add_argument("--shots", default="/tmp/bob-smoke", help="where screenshots go")
    ap.add_argument("--chromium", help="path to a Chromium binary (default: Playwright's)")
    args = ap.parse_args()

    from playwright.sync_api import sync_playwright

    shots = Path(args.shots)
    shots.mkdir(parents=True, exist_ok=True)
    base = args.url.rstrip("/") if args.url else start_local_server()
    print(f"Bob smoke test against {base}{PAGE}")
    problems: list[str] = []
    with sync_playwright() as p:
        browser = launch(p, args.chromium)
        try:
            for name, viewport in VIEWPORTS.items():
                problems += check_viewport(browser, base, name, viewport, shots, bool(args.url))
        finally:
            browser.close()
    for problem in problems:
        print(f"FAIL {problem}")
    print(f"{'FAILED' if problems else 'OK'}: screenshots in {shots}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
