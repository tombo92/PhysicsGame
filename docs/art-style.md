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

## Bob's form grows with the dimension
`UiKit.draw_bob(..., form)`: `form` is the dimension Bob lives in, so a level's `dimensions` goes straight in and fractions blend.
- **1 (dot):** a fat point with a glow and no face. Chapter 1, the menu's Point Bob and Moving Bob, and the loading screen. Without a face the mood shows differently: `sleep`/`dead` dim the dot, `happy` makes it glow.
- **2 (disc):** the round face. It arrives in chapter 2 ("Up Is a Thing"): the intro scene `up` grows the dot into the disc, the eyes coming out of the middle.
- **3 (head and body):** reserved. The face stays the big head and a small body hangs under it (`UiKit._draw_body`, only drawn for form > 2, no level uses it yet). Feet shuffle with his speed.
- **3D Bob (spike, `godot/spike3d/spike_bob.gd`):** deliberately out of proportion (Tom, 2026-12-17): a huge head (radius 0.85 units) on a tiny, properly proportioned body (torso, short legs with oval feet, stubby arms), about 2.4 units tall. Cute on purpose: tall oval eyes with a glint, blush ovals, a small smile of seven dots, a blink every 3.2 s. He walks in quick short steps (stride 4.6 rad per unit walked), the heavy head lags a beat behind the body and tilts with the steps, and the face turns towards the camera so it stays visible while he walks sideways. Contact sheet: `xvfb-run godot --path godot --resolution 1400x520 --fixed-fps 60 -s tools/bob3d_sheet.gd -- out.png`.
- **Round, not flat:** Bob is one sphere of 18 opaque circles that shrink towards the light (`UiKit._draw_sphere`, no alpha seams, no texture), a small oval glint (from 9 px) and bounce light on the shadow side (from 14 px). He breathes at rest (2.5 %, period 2.6 s, underside fixed on the shadow); the dot has no face, so its glow breathes instead. Squash keeps the volume (`sy = 1 / sx`). The contact shadow is one soft blob (the glow texture in black), not stacked ellipses. The loading screen's dot is built from the same steps in SVG (opaque circles; no `url(` allowed there).
- **Slightly from above:** the camera looks down a little (`UiKit.TILT`). A flat contact shadow lies under every Bob, the eyes sit low on the head (`EYE_Y`), and the 3D body hangs from the same foot point (`UiKit.foot_of`), so dot, disc and body hand over without a jump. The loading screen has the same shadow.
- Look at the growth with `xvfb-run godot --path godot --resolution 1200x700 -s tools/costume_sheet.gd -- forms.png 0.8 forms`.

## Checking a change
```
xvfb-run godot --path godot --resolution 860x1100 -s tools/costume_sheet.gd -- sheet.png   # every costume, r 48/24/11
xvfb-run godot --path godot --resolution 1600x520 -s tools/costume_sheet.gd -- zoom.png zoom
xvfb-run godot --path godot --resolution 844x390 -s tools/screenshot.gd -- menu 0 menu.png egg=hat
```
Judge both the close-up and the 11 px column; a costume that only works big is not done.

## Loading screen
The web page's loading screen (`godot/tools/web_shell.html`) shows Bob before the engine exists, so it has the costumes as SVG, generated from `costumes.gd` by `tools/costume_svg.gd`. After changing a costume run `godot --headless --path godot -s tools/costume_svg_write.gd`; `tests/test_web_shell.gd` fails until you do.
