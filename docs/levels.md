# Level format

Levels are JSON files in `godot/levels/`, played in the order listed in
`godot/levels/index.json`. Units are metres, seconds, kilograms; y points
up. Rectangles are `[x, y, width, height]` with `(x, y)` the bottom-left
corner.

```jsonc
{
  // Spec §11 metadata
  "id": "mech_02",                       // unique
  "domain": "mechanics",
  "title": "Brakes Are Just Backwards Pushes",
  "objectives": ["stop Bob inside the green zone"],
  "concepts": ["velocity", "acceleration"],
  "math_unlock": ["direction"],          // added to progress on a win
  "physics_unlock": ["acceleration"],    // drives Bob's evolution

  // Engine
  "dimensions": 1,                       // 1 = x axis only, 2 = plane
  "modules": ["mechanics"],              // rule stack; mechanics is always the base
  "story": {
    "intro": ["line", "line"],           // Bob's opening lines, one bubble each
    "hint": "shown after two failed tries",
    "win": "shown on the win card",
    "fail_hazard": "optional, on touching spikes",
    "fail_time": "optional, on running out of time"
  },
  "rules": {
    "push_force": 4,                     // newtons at full push
    "fuel": 0.6,                         // seconds of full push; -1 or absent = unlimited
    "time_limit": 30                     // seconds; 0 or absent = none
  },
  "world": {
    "bounds": [0, -1, 30, 2],            // solid edges
    "bounds_restitution": 0.5,
    "gravity": [0, -3],                  // N/kg, everywhere
    "bob": { "position": [3, 0], "velocity": [0, 0], "mass": 1 },
    "walls":       [{ "rect": [11, 0, 1, 5], "restitution": 0.3 }],
    "hazards":     [{ "rect": [10, 13, 8, 1] }],
    "force_zones": [{ "rect": [10, 0, 4, 16], "field": [0, 4.5], "label": "updraft" }],
    // Radial pull towards a point, strength / r² (N/kg), capped inside `core`.
    // deadly: touching the core counts as a hazard. Walls with
    // restitution >= 0.9 are drawn (and sound) as springy bounce pads.
    "wells":       [{ "center": [14, 8], "strength": 40, "core": 1.4, "deadly": true, "label": "tiny moon" }],
    "goal": { "rect": [20, -1, 3, 2], "max_speed": 0.6 }   // max_speed optional: "stop here"
  },

  // Proof the level can be won; replayed by tests/test_levels.gd
  "solution": [
    { "push": [1, 0], "duration": 0.75 },
    { "push": [0, 0], "duration": 5.3 },
    { "push": [-1, 0], "duration": 0.75 }
  ]
}
```

## Adding a level

1. Write the JSON and add its file name to `levels/index.json`, and add
   its id to a chapter's `levels` in `data/chapters.json` (a new topic
   gets a new chapter with an animated intro; see
   [architecture.md](architecture.md#story-chapters-2-6)).
2. Find a solution: by hand with `tools/try_solution.gd`, let
   `tools/autopilot.gd` fly through waypoints and print one, or let
   `tools/search_solution.gd` try random short push plans (best when Bob
   mostly coasts: launches, bounces, orbits). Then check how forgiving
   the level is by replaying a few near-miss variants of the solution:
   a window of a few tenths of a second is about right for a phone.
3. Run the tests. They check the level is valid, winnable with its
   solution, and not won by doing nothing.
4. Keep the spec's key constraint (§13): the level should only introduce a
   concept Bob needs right now to reach the goal.
