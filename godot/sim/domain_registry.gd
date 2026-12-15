class_name DomainRegistry
extends RefCounted
## Maps domain ids from level JSON onto DomainModule implementations.
##
## Every domain in the spec has an id here so levels and concept data can
## already refer to it. Only mechanics is implemented; a level that asks for
## a planned module fails validation with a readable message instead of
## silently running with missing physics.

const BASE := "mechanics"
const PLANNED := {
	"thermo": "ThermoModule",
	"fluid": "FluidModule",
	"wave": "WaveModule",
	"optics": "OpticsModule",
	"em": "EMModule",
	"quantum": "QuantumModule",
	"solid_state": "SolidStateModule",
	"theoretical": "TheoreticalPhysicsModule",
}


static func is_implemented(id: String) -> bool:
	return id == BASE


static func is_known(id: String) -> bool:
	return id == BASE or PLANNED.has(id)


static func create(id: String) -> DomainModule:
	match id:
		"mechanics":
			return MechanicsModule.new()
	return null


## Build the stack for a level. Mechanics is always the bottom layer, the
## rest follow in the order the level lists them.
static func build_stack(ids: PackedStringArray, rules: Dictionary = {}) -> RuleStack:
	var stack := RuleStack.new()
	var ordered := PackedStringArray([BASE])
	for id in ids:
		if id != BASE and not ordered.has(id):
			ordered.append(id)
	for id in ordered:
		var m := create(id)
		if m == null:
			push_error("DomainRegistry: module '%s' is not implemented yet" % id)
			continue
		m.configure(rules)
		stack.push(m)
	return stack
