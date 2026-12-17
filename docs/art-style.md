# Bob art style

Everything is drawn in code (`draw_*` calls), no texture assets, so the first load stays small and a restyle is a readable diff. The look is "ink and moonlight" (see `godot/scenes/palette.gd`): deep blue-black space, Bob is the warm light, and saturated colour only marks perception arrows, goals and danger.

## Rules for anything drawn on or next to Bob
- **Units:** sizes and positions in multiples of Bob's radius `r`, never in pixels.
- **Frame:** draw in Bob's own frame (`UiKit.draw_bob` passes his squash and stretch), so a hat stays on his head when he stretches.
- **Light from the top left:** each shape gets one base tone, one shadow tone (lower right, about `darkened(0.3)`) and at most one highlight. Shadow trick: fill the polygon in the shadow tone, then the same polygon scaled 0.84-0.88 towards a top-left point in the base tone.
- **Ink outline:** `Costumes.INK` (Bob's eye colour), width `clamp(0.05 r, 1, 2.5)` px. Bob himself has none. The antialiased outline also hides the jagged edges of `draw_colored_polygon`.
- **Shapes:** curves as quadratic Beziers (8+ segments) or sampled curves, no `draw_rect`, no hard corners. A shape is one polygon: never build it from overlapping semi-transparent pieces (seams). Fade out by shrinking, not by alpha.
- **Fit:** costumes sit on arcs around Bob's centre (brims and bands between 0.84 r and 1.1 r) and stay above y = -0.3 r, so the eyes stay free.
- **Motion:** secondary only. Idle sway of 0.05-0.1 rad with a 2-3 s period, plus a lean against his motion taken from the stretch vector (max 0.3 rad).
- **Small sizes:** at r >= 20 everything; 12 <= r < 20 no highlights, fur bumps or buckles; r < 12 silhouette only (base tone + 1 px outline), 15 % bigger, no animation. In levels Bob is about 9-14 px, so the silhouette is what players see most.
- **Palette:** costume colours are muted for moonlight and never reuse the signal colours (GOAL, HAZARD, FIELD, VELOCITY, ACCELERATION, ACCENT). The hex values live in `godot/scenes/costumes.gd`.

## Checking a change
```
xvfb-run godot --path godot --resolution 860x1100 -s tools/costume_sheet.gd -- sheet.png   # every costume, r 48/24/11
xvfb-run godot --path godot --resolution 1600x520 -s tools/costume_sheet.gd -- zoom.png zoom
xvfb-run godot --path godot --resolution 844x390 -s tools/screenshot.gd -- menu 0 menu.png egg=hat
```
Judge both the close-up and the 11 px column; a costume that only works big is not done.

## Loading screen
The web page's loading screen (`godot/tools/web_shell.html`) shows Bob before the engine exists, so it has the costumes as SVG, generated from `costumes.gd` by `tools/costume_svg.gd`. After changing a costume run `godot --headless --path godot -s tools/costume_svg_write.gd`; `tests/test_web_shell.gd` fails until you do.
