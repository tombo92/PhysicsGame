class_name Particle
extends RefCounted
## A point mass. Bob is one of these; so is anything else the kernel moves.
##
## Units are SI throughout (metres, seconds, kilograms, newtons) with y
## pointing up, as in a physics textbook. The renderer flips y.

var id: String
var position := Vector2.ZERO
var velocity := Vector2.ZERO
var mass := 1.0
## Collision radius only. Physically Bob is still a point; the radius keeps
## him from slipping through the corners of walls between two steps.
var radius := 0.15
## Force the particle applies to itself this step (Bob's push).
var thrust := Vector2.ZERO
## Net force accumulated by the rule stack during the current step.
var force := Vector2.ZERO
## Acceleration from the last integration step, kept for the perception layer.
var acceleration := Vector2.ZERO


func _init(p_id := "", p_position := Vector2.ZERO, p_velocity := Vector2.ZERO, p_mass := 1.0) -> void:
	id = p_id
	position = p_position
	velocity = p_velocity
	mass = p_mass


func apply_force(f: Vector2) -> void:
	force += f
