# Physics Learning Game — Master Design Spec

> Source: Tom's master design prompt, 2026-12-15. This is the reference design
> for the Godot game in [`godot/`](../../godot). It supersedes the roadmap in the
> top-level README, which describes the browser-only intro. How the spec maps
> onto code is in [`docs/architecture.md`](../architecture.md).

## Vision

A cross-platform 3D educational physics game built in **Godot 4.x**. The player
begins as a simple point mass named **Bob** and evolves through progressively
complex physical and mathematical worlds.

The game runs on:

- 🌐 Browser (Web export)
- 📱 iOS
- 📱 Android
- 💻 Desktop (primary development platform)

The experience must feel like a funny, light narrative adventure, not a
classroom simulation.

## 1. Core narrative frame

### Main character

The player is a point mass named **Bob**. Bob is:

- initially clueless
- physically simple (point particle)
- curious and reactive
- slowly becomes a "universal physics explorer"

Bob does not "study physics". Bob:

- discovers how reality works by interacting with it
- evolves new abilities by surviving / solving systems

### Narrative tone

- light humor
- playful scientific curiosity
- minimal exposition
- "aha moments" instead of lectures

Example tone:

- "Bob seems to slide faster when space is tilted… weird."
- "Bob suspects gravity is bullying him."

## 2. Core game philosophy

- **Physics = world rules.** Each level modifies reality itself.
- **Math = hidden control layer.** Math is never shown as school content. It is
  discovered, embodied, and gradually formalized.
- **Story = evolution of Bob.** Bob evolves from
  particle → agent → field explorer → quantum entity → theoretical observer.

## 3. Platform requirements

Must support Web (browser-first experience), iOS, Android, and Desktop
(development + reference platform).

Engine implications:

- lightweight rendering options
- scalable UI system
- input abstraction layer (mouse, touch, controller)
- resolution-adaptive design

## 4. Dual progression system

**Physics complexity axis:**
1D → 2D → 3D → fields → waves → fluids → optics → electromagnetism →
quantum mechanics → solid state → theoretical physics

**Mathematics complexity axis:**
no math → intuition → arithmetic → algebra → functions → calculus →
differential equations → linear algebra → probability systems

Both axes are tightly coupled to gameplay abilities.

## 5. Physics domains (world system)

Each domain is a "rule-set world" applied to Bob.

| Domain | Concepts | Gameplay |
|---|---|---|
| Mechanics | motion, forces, momentum, energy | movement puzzles, trajectories, collisions |
| Thermodynamics | temperature = randomness, entropy = disorder, heat flow = diffusion | stabilize chaotic systems, energy balancing |
| Fluids | velocity fields, pressure fields, flow behavior | navigate currents, control vortices |
| Waves | oscillations, interference, resonance | signal alignment, pattern stabilization |
| Optics | see below | see below |
| Electromagnetism | charge, electric/magnetic fields | attraction/repulsion puzzles, field navigation |
| Quantum mechanics | probability fields, wavefunction behavior, collapse mechanics | probabilistic outcomes, tunneling, superposition puzzles |
| Solid state | lattices, band structure, conductivity | material design puzzles, transport systems |
| Theoretical physics (meta layer) | symmetry, invariants, coordinate transforms, conservation laws | rule manipulation, system simplification, frame shifting |

### 🌈 Optics world (key visual evolution system)

Optics is the first major visual transformation of the game world.

1. **Geometric optics** — rays, reflection, refraction. Gameplay: mirror
   puzzles, beam routing.
2. **Wave optics** — interference, diffraction, phase. Gameplay: pattern
   control, constructive/destructive interference.
3. **Field optics** — medium-dependent propagation, EM interpretation.
4. **Quantum optics** (late bridge) — probabilistic photons, measurement effects.

#### 🔴 Visual evolution rule (important)

Optics introduces a new visual language layer:

- light becomes colored
- intensity becomes color gradients
- interference produces visible color patterns
- wave phase shifts affect hue

Result: **the world literally becomes more colorful as Bob understands light.**

## 6. Bob's evolution system

Point Bob → Moving Bob → Force-aware Bob → Energy-aware Bob →
Field-interacting Bob → Wave Bob → Quantum Bob → Theoretical Bob

Each evolution unlocks new interaction mechanics, new perception layers, and
new visual rendering modes.

## 7. Mathematics as gameplay abilities

| Level | Ability |
|---|---|
| No math | direct interaction |
| Arithmetic | scaling actions |
| Algebra | parameter control |
| Functions | system prediction |
| Calculus | continuous change understanding, e.g. `∫ F(x) dx` |
| Differential equations | dynamic system control, e.g. `dx/dt = f(x, t)` |
| Linear algebra | vectors, transformations, state spaces |

## 8. Dimensional progression

1D → 2D → 3D → field space → abstract state space

Each dimension adds degrees of freedom, visual complexity, and math
requirements.

## 9. Core simulation architecture

### 9.1 Unified simulation kernel

Must support particles (Bob + objects), vector fields, scalar fields, waves,
rays (optics), and statistical systems (thermodynamics).

### 9.2 Rule stack system

Worlds modify physics via layered rules:

```
Base mechanics
+ thermodynamics
+ fluids
+ waves
+ optics
+ electromagnetism
+ quantum
```

### 9.3 Domain modules

MechanicsModule, ThermoModule, FluidModule, WaveModule, OpticsModule,
EMModule, QuantumModule, SolidStateModule, TheoreticalPhysicsModule.

### 9.4 Concept graphs

- Physics: velocity → acceleration → force → energy → fields → waves → quantum
- Math: arithmetic → algebra → functions → calculus → differential equations →
  linear algebra

## 10. Gameplay loop

Observe world → interact as Bob → unexpected behavior → adapt strategy →
infer rule → unlock ability → apply in new world

## 11. Content system

Fully data-driven levels:

```json
{
  "id": "optics_01",
  "domain": "optics",
  "title": "Bob Meets Light",
  "objectives": ["guide beam to target"],
  "concepts": ["reflection", "refraction"],
  "math_unlock": ["geometry"],
  "physics_unlock": ["optics_basics"]
}
```

## 12. Visual language system

Each domain has a distinct perception layer:

- Mechanics → motion trails, vectors
- Thermodynamics → heat noise, diffusion blur
- Fluids → flow fields
- Waves → oscillating surfaces
- Optics → rays + color evolution
- Quantum → probabilistic glow clouds
- Fields → gradient maps

## 13. Key constraint

No concept is introduced unless Bob must use it to solve an immediate gameplay
problem.

## 14. MVP scope

Start small:

- Bob (point mass)
- 1D + 2D motion
- velocity + acceleration
- simple force puzzles
- basic obstacles

Goal: ensure movement + force gameplay is fun before adding complexity.

---

This design must scale from Bob as a point mass in a simple world to Bob as a
quantum + theoretical physics entity in a multi-domain simulation universe
across browser and mobile platforms.
