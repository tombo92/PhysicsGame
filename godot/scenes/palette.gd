class_name Palette
extends RefCounted
## The visual language (spec §12). Bob's early worlds are deliberately
## ink-and-moonlight: deep blue-black space, soft light, no paint yet.
## Colour is something he earns, and the optics domain is where the world
## will "light up". Until then the only saturated colours are the
## mechanics perception layer (velocity and acceleration arrows) plus goal
## and danger cues, and they glow because they are the only light there is.

## How much colour the world has earned, 0..1: 1 once Bob has seen white
## light split by the prism (chapter 7, concept "colour"). GameProgress sets
## it; the backdrop fades towards it, so the first time it blooms.
static var colour := 0.0

## The spectrum the backdrop gains (no pure red or goal mint: those stay cues).
const SPECTRUM: Array[Color] = [Color("ff8a4c"), Color("ffd84a"), Color("b8f23e"), Color("4fc3ff"), Color("9a7bff")]

# Space and surfaces.
const BACKGROUND := Color("0b0e17")
const BACKGROUND_TOP := Color("161b2e")
const BACKGROUND_BOTTOM := Color("07090f")
const NEBULA := Color("3b4a8a")
const PANEL := Color("161a28")
const PANEL_HI := Color("1e2436")
const PANEL_EDGE := Color("2c3450")
const WORLD := Color("111522")
const GRID := Color(0.62, 0.7, 1.0, 0.10)
const BOUNDS := Color(0.62, 0.7, 1.0, 0.28)
const WALL := Color("262d44")
const WALL_TOP := Color("3a4466")
const WALL_EDGE := Color("55618c")

# Cues.
const HAZARD := Color("ff4d5e")
const HAZARD_DARK := Color("5a1622")
const GOAL := Color("4ef0a0")
const FIELD := Color("8aa2ff")

# Text.
const TEXT := Color("eef1f8")
const TEXT_DIM := Color("98a2bd")
const TEXT_FAINT := Color("5f6a88")

# Bob and his perception layer.
const BOB := Color("fff8ec")
const BOB_GLOW := Color("ffe2a8")
const BOB_EYE := Color("1a1d2b")
const TRAIL := Color("ffe9c4")
const VELOCITY := Color("4fd8ff")
const ACCELERATION := Color("ffb347")
const PUSH := Color(1, 1, 1, 0.6)

# Interface accent (buttons, focus, progress).
const ACCENT := Color("ffc861")
const ACCENT_DARK := Color("3a2c12")
