#!/usr/bin/env python3
"""Plays chosen levels of the built web game in a real browser.

    python3 tests/web/play_levels.py osc_01 wave_04          # some levels
    python3 tests/web/play_levels.py --chapter ch6_waves      # a whole chapter

tests/web/smoke.py only reaches the menu. This goes into the levels
themselves, the way a player gets there: for each level it seeds the
browser's save (IndexedDB, where Godot keeps user://) so that every
earlier level is done, presses Play, watches the chapter intro when the
level opens a chapter, then drags the joystick along the level's
"solution" plan. It reports console errors and CSP violations and writes
screenshots to --shots (default /tmp/bob-levels) for a human look.

The browser runs on wall-clock time with a software GPU, so a solution
that wins headless (tools/autopilot.gd) can miss here: a miss is not an
error. What matters is that every level loads, draws and reacts without
errors in the slim web engine, which lacks features the desktop editor
has (for example deprecated calls such as Image.create).
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

import smoke

GODOT = smoke.ROOT / "godot"
VIEWPORT = {"width": 844, "height": 390}
PLAY_BUTTON = (187, 337)       # the big Play/Continue button at this viewport
STICK_ANCHOR = (420, 260)      # where the floating joystick is grabbed
STICK_REACH = 110              # CSS px; more than a full push

SEED = """async ([files]) => new Promise((res, rej) => {
  const q = indexedDB.open('/userfs', 21);
  q.onupgradeneeded = () => q.result.createObjectStore('FILE_DATA');
  q.onsuccess = () => {
    const tx = q.result.transaction('FILE_DATA', 'readwrite');
    const s = tx.objectStore('FILE_DATA');
    const now = new Date();
    const dir = '/userfs/godot/app_userdata/Bob';
    for (const d of ['/userfs/godot', '/userfs/godot/app_userdata', dir]) s.put({timestamp: now, mode: 16877}, d);
    for (const [k, v] of Object.entries(files))
      s.put({timestamp: now, mode: 33188, contents: new TextEncoder().encode(v)}, dir + '/' + k);
    tx.oncomplete = () => res(true);
    tx.onerror = () => rej(tx.error);
  };
  q.onerror = () => rej(q.error);
})"""


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def level_files() -> list[tuple[str, dict]]:
    out = []
    for name in load_json(GODOT / "levels/index.json")["levels"]:
        out.append((name, load_json(GODOT / "levels" / name)))
    return out


def chapters() -> list[dict]:
    data = load_json(GODOT / "data/chapters.json")
    return data["chapters"] if isinstance(data, dict) else data


def play(browser, base: str, levels, chaps, target: str, shots: Path) -> list[str]:
    ids = [lvl["id"] for _, lvl in levels]
    i = ids.index(target)
    level = levels[i][1]
    chapter = next((c for c in chaps if target in c.get("levels", [])), {})
    opens_chapter = bool(chapter) and chapter["levels"][0] == target
    seen = [c["id"] for c in chaps if not (opens_chapter and c["id"] == chapter["id"])]
    # Concepts don't gate levels, only the order does; but abilities unlock
    # with concepts, so Bob knows what the earlier levels taught.
    known: list[str] = []
    for _, lvl in levels[:i]:
        known += [c for c in lvl.get("physics_unlock", []) if c not in known]
    progress = {"completed": ids[:i], "physics_known": known, "math_known": []}
    settings = {"sound_on": True, "music_on": True, "seen_intros": seen}

    context = browser.new_context(viewport=VIEWPORT, device_scale_factor=1, is_mobile=True,
                                  has_touch=True, user_agent=smoke.UA)
    context.add_init_script(smoke.INIT_SCRIPT)
    page = context.new_page()
    errors: list[str] = []
    page.on("console", lambda m: errors.append(m.text)
            if m.type == "error" or "SCRIPT ERROR" in m.text else None)
    page.on("pageerror", lambda e: errors.append(f"exception: {e}"))
    missing: list[str] = []
    page.on("response", lambda r: missing.append(r.url) if r.status == 404 else None)
    # ?dev=1 opens the levels that are still "coming soon" for players.
    page.goto(base + smoke.PAGE + "?dev=1")
    time.sleep(1)
    page.evaluate(SEED, [{"progress.json": json.dumps(progress), "settings.json": json.dumps(settings)}])
    page.reload()
    deadline = time.monotonic() + smoke.READY_TIMEOUT_MS / 1000
    while page.evaluate("!!document.getElementById('status')") and time.monotonic() < deadline:
        time.sleep(0.3)
    time.sleep(2.5)
    page.screenshot(path=str(shots / f"{target}_0menu.png"))
    page.mouse.click(*PLAY_BUTTON)
    time.sleep(2)
    if opens_chapter:
        for beat in range(len(chapter.get("intro", [])) + 1):
            page.screenshot(path=str(shots / f"{target}_1intro{beat}.png"))
            page.mouse.click(*STICK_ANCHOR)   # finish the text
            time.sleep(1.5)
            page.mouse.click(*STICK_ANCHOR)   # next beat
            time.sleep(1.5)
    if level.get("dimensions") == 3:
        # The slim 2D engine has no 3D: the game reloads the page on the 3D
        # engine (?engine=3d&level=<id>) and opens the level there.
        deadline = time.monotonic() + 30
        while "engine=3d" not in page.url and time.monotonic() < deadline:
            time.sleep(0.3)
        deadline = time.monotonic() + smoke.READY_TIMEOUT_MS / 1000
        while not page.evaluate("!!window.bobLevel3d") and time.monotonic() < deadline:
            time.sleep(0.3)
        time.sleep(1.5)
    page.screenshot(path=str(shots / f"{target}_2start.png"))
    # Every level opens with its briefing card; only "Let's go" (or Enter)
    # closes it. Without this the plan below is played into the card.
    page.keyboard.press("Enter")
    time.sleep(0.8)

    shot, t0 = 0, time.monotonic()
    ax, ay = STICK_ANCHOR
    for seg in level.get("solution", []):
        if seg.get("ability"):
            page.keyboard.press("e")   # the ability button's key
        px, py = seg.get("push", seg.get("stick"))
        if px or py:
            page.mouse.move(ax, ay)
            page.mouse.down()
            page.mouse.move(ax + px * STICK_REACH, ay - py * STICK_REACH, steps=3)
        end = time.monotonic() + float(seg["duration"])
        while time.monotonic() < end:
            time.sleep(max(0.0, min(0.5, end - time.monotonic())))
            if time.monotonic() - t0 > shot * 1.5:
                page.screenshot(path=str(shots / f"{target}_3play{shot:02d}.png"))
                shot += 1
        if px or py:
            page.mouse.up()
    time.sleep(3)
    page.screenshot(path=str(shots / f"{target}_4end.png"))
    if level.get("dimensions") == 3:
        state = page.evaluate("window.bobLevel3d ? [window.bobLevel3d.state, window.bobLevel3d.view] : null")
        print(f"     3D: {target} ended {state} on {page.url}")
    # The static test server has no /api/scores (the arcade score beacon after a win);
    # that 404 is the proof of a win here, not an error.
    others = [u for u in missing if not u.endswith("/api/scores")]
    errors = [e for e in errors if others or "Failed to load resource" not in e]
    errors += [f"404 {u}" for u in others]
    errors += [f"CSP: {v}" for v in page.evaluate("window.__csp")]
    context.close()
    return errors


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("levels", nargs="*", help="level ids, e.g. wave_01")
    ap.add_argument("--chapter", action="append", default=[], help="chapter id, e.g. ch6_waves")
    ap.add_argument("--shots", default="/tmp/bob-levels")
    ap.add_argument("--chromium", default=None, help="browser binary, e.g. /opt/pw-browsers/chromium")
    args = ap.parse_args()

    from playwright.sync_api import sync_playwright

    levels, chaps = level_files(), chapters()
    targets = list(args.levels)
    for cid in args.chapter:
        targets += next(c["levels"] for c in chaps if c["id"] == cid)
    if not targets:
        ap.error("name at least one level or --chapter")
    shots = Path(args.shots)
    shots.mkdir(parents=True, exist_ok=True)
    base = smoke.start_local_server()
    failed = False
    with sync_playwright() as p:
        browser = smoke.launch(p, args.chromium)
        for target in targets:
            errors = play(browser, base, levels, chaps, target, shots)
            print(("FAIL " if errors else "ok   ") + target + "".join(f"\n     {e}" for e in errors))
            failed |= bool(errors)
    print(f"screenshots in {shots}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
