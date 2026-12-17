#!/usr/bin/env python3
"""Measures the 3D spike (docs/design/3d-entry.md §7 step 1) in a browser.

    python3 tests/web/spike3d.py --chromium /opt/pw-browsers/chromium

Serves web/ through router.py like tests/web/smoke.py and reports, under the
same throttling as the first-load work (10 Mbit/s, 80 ms, 4x CPU):

  - first visit straight into /game/bob?engine=3d&spike=3d (empty cache);
  - the chapter switch: the 2D game first, then a navigation to the 3D
    engine with a warm cache (what a player sees when reaching the chapter);
  - a repeat 2D visit (baseline) and the same switch when the 3D engine was fetched before (prefetch);
  - bytes over the wire for all of them;
  - frame rate while Bob is driven through the view ring (no CPU throttle;
    the browser has no GPU here, so compare runs with each other, never with
    a phone);
  - console errors and CSP violations; screenshots to --shots.
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

import smoke

SPIKE = "?engine=3d&spike=3d"
NET = {"offline": False, "latency": 80, "downloadThroughput": 10e6 / 8, "uploadThroughput": 2e6 / 8}


def new_page(browser, viewport: dict, throttle: bool):
    context = browser.new_context(viewport=viewport, device_scale_factor=1, is_mobile=True,
                                  has_touch=True, user_agent=smoke.UA)
    context.add_init_script(smoke.INIT_SCRIPT)
    page = context.new_page()
    cdp = context.new_cdp_session(page)
    cdp.send("Network.enable")
    if throttle:
        cdp.send("Network.emulateNetworkConditions", NET)
        cdp.send("Emulation.setCPUThrottlingRate", {"rate": 4})
    stats = {"bytes": 0, "errors": []}
    cdp.on("Network.loadingFinished", lambda e: stats.__setitem__("bytes", stats["bytes"] + e["encodedDataLength"]))
    page.on("console", lambda m: stats["errors"].append(m.text) if m.type == "error" else None)
    page.on("pageerror", lambda e: stats["errors"].append(str(e)))
    return context, page, cdp, stats


def wait_ready(page) -> None:
    page.wait_for_selector("#status", state="detached", timeout=smoke.READY_TIMEOUT_MS)


def wait_for(page, js: str, timeout_s: float) -> None:
    """Polls a JS function (the page's CSP forbids wait_for_function's eval)."""
    end = time.monotonic() + timeout_s
    while not page.evaluate(js):
        if time.monotonic() > end:
            raise TimeoutError(js)
        page.wait_for_timeout(100)


def timed_load(page, url: str, stats: dict) -> tuple[float, int]:
    stats["bytes"] = 0
    t0 = time.monotonic()
    page.goto(url)
    wait_ready(page)
    return time.monotonic() - t0, stats["bytes"]


def drive_and_measure(page, shots: Path, name: str) -> dict:
    wait_for(page, "() => !!(window.bobSpike && window.bobSpike.fps > 0)", 60)
    page.screenshot(path=str(shots / f"{name}_1_front.png"))
    # Walking right only bumps the wall (lane view).
    page.keyboard.down("ArrowRight")
    page.wait_for_timeout(600)
    page.screenshot(path=str(shots / f"{name}_1a_walk.png"))
    page.wait_for_timeout(1200)
    page.keyboard.up("ArrowRight")
    # Back through the gate behind Bob: the camera swings to the floor view.
    page.keyboard.down("ArrowLeft")
    wait_for(page, "() => window.bobSpike.view === 'floor'", 20)
    page.keyboard.up("ArrowLeft")
    page.wait_for_timeout(300)
    page.screenshot(path=str(shots / f"{name}_2_swing.png"))
    page.wait_for_timeout(800)
    page.keyboard.down("ArrowUp")  # away, around the wall
    page.wait_for_timeout(1500)
    page.keyboard.up("ArrowUp")
    page.keyboard.down("ArrowRight")
    samples = []
    for _ in range(10):
        page.wait_for_timeout(500)
        samples.append(page.evaluate("() => window.bobSpike.fps"))
    wait_for(page, "() => window.bobSpike.won", 10)
    page.keyboard.up("ArrowRight")
    page.screenshot(path=str(shots / f"{name}_3_end.png"))
    state = page.evaluate("() => ({won: window.bobSpike.won, slow: window.bobSpike.slow, csp: window.__csp})")
    return {"fps_min": round(min(samples), 1), "fps_avg": round(sum(samples) / len(samples), 1), **state}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chromium", help="browser binary (e.g. /opt/pw-browsers/chromium)")
    ap.add_argument("--shots", default="/tmp/bob-spike3d")
    args = ap.parse_args()
    shots = Path(args.shots)
    shots.mkdir(parents=True, exist_ok=True)
    from playwright.sync_api import sync_playwright

    base = smoke.start_local_server() + smoke.PAGE
    report: dict = {}
    with sync_playwright() as p:
        browser = smoke.launch(p, args.chromium)
        # First visit straight into the 3D engine.
        ctx, page, _, stats = new_page(browser, smoke.VIEWPORTS["landscape"], throttle=True)
        report["first_visit_3d_s"], report["first_visit_3d_bytes"] = timed_load(page, base + SPIKE, stats)
        ctx.close()
        # 2D first, then the chapter switch to the 3D engine (warm cache).
        ctx, page, _, stats = new_page(browser, smoke.VIEWPORTS["landscape"], throttle=True)
        report["first_visit_2d_s"], report["first_visit_2d_bytes"] = timed_load(page, base, stats)
        report["switch_to_3d_s"], report["switch_to_3d_bytes"] = timed_load(page, base + SPIKE, stats)
        # Prefetched: the 3D engine is already in the cache (e.g. fetched in the
        # background during the chapter before), then 2D, then the switch.
        report["repeat_2d_s"], report["repeat_2d_bytes"] = timed_load(page, base, stats)
        report["switch_prefetched_s"], report["switch_prefetched_bytes"] = timed_load(page, base + SPIKE, stats)
        report["errors_load"] = stats["errors"]
        ctx.close()
        for name, vp in smoke.VIEWPORTS.items():
            ctx, page, _, stats = new_page(browser, vp, throttle=False)
            page.goto(base + SPIKE)
            wait_ready(page)
            report[name] = drive_and_measure(page, shots, name)
            report[name]["errors"] = stats["errors"]
            ctx.close()
        browser.close()
    print(json.dumps(report, indent=2))
    bad = report["errors_load"] or any(report[n]["errors"] or report[n]["csp"] for n in smoke.VIEWPORTS)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
