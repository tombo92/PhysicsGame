class_name DomainModule
extends RefCounted
## One layer of the rule stack (spec §9.2/§9.3).
##
## A module contributes to up to three phases of every simulation step. The
## RuleStack runs each phase across all modules, in stack order, before
## moving to the next phase, so later layers see the forces of earlier ones:
##
##   1. accumulate_forces  — add forces to particles
##   2. integrate          — advance velocities and positions
##   3. resolve_constraints — collisions, boundaries, projections
##
## Only the base layer (MechanicsModule) integrates; higher layers are
## expected to add forces or constraints, or to replace integration
## explicitly by declaring `owns_integration`.

var id := ""
var owns_integration := false


func configure(_rules: Dictionary) -> void:
	pass


func accumulate_forces(_kernel: SimKernel, _dt: float) -> void:
	pass


func integrate(_kernel: SimKernel, _dt: float) -> void:
	pass


func resolve_constraints(_kernel: SimKernel, _dt: float) -> void:
	pass
