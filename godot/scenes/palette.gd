class_name Palette
extends RefCounted
## The visual language (spec §12). Bob's early worlds are deliberately
## nearly monochrome: colour is something he earns, and the optics domain
## is where the world will "light up". Until then, the only saturated
## colours are the mechanics perception layer — velocity and acceleration
## arrows — plus goal and danger cues.

const BACKGROUND := Color("0f1115")
const PANEL := Color("1a1d24")
const GRID := Color(1, 1, 1, 0.05)
const BOUNDS := Color(1, 1, 1, 0.22)
const WALL := Color("3a3f4b")
const WALL_EDGE := Color("596070")
const HAZARD := Color("c2413a")
const GOAL := Color("3fbf7f")
const FIELD := Color("6f8fbf")
const TEXT := Color("e7e9ee")
const TEXT_DIM := Color("9aa1ad")

const BOB := Color("f4f4f0")
const BOB_GLOW := Color(1, 1, 1, 0.10)
const TRAIL := Color(1, 1, 1, 0.35)
const VELOCITY := Color("38c6e8")
const ACCELERATION := Color("f2a33a")
const PUSH := Color(1, 1, 1, 0.5)
