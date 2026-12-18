class_name DomainRegistry
extends RefCounted
## Maps domain ids from level JSON onto DomainModule implementations.
##
## Every domain in the spec has an id here so levels and concept data can
## already refer to it. Mechanics, electricity and magnetism (em), radioactivity
## (nuclear), the wave layer (oscillations, waves),
## optics, momentum (collisions) and thermo (heat) are implemented; a level that asks for a planned module fails
## validation with a readable message instead of silently running with
## missing physics.

const BASE := "mechanics"
const PLANNED := {
	"fluid": "FluidModule",
	"quantum": "QuantumModule",
	"solid_state": "SolidStateModule",
	"theoretical": "TheoreticalPhysicsModule",
}


## Implemented layers above the base.
const IMPLEMENTED := ["em", "nuclear", "wave", "optics", "momentum", "thermo", "gas", "rotation", "relativity"]


static func is_implemented(id: String) -> bool:
	return id == BASE or IMPLEMENTED.has(id)


static func is_known(id: String) -> bool:
	return id == BASE or IMPLEMENTED.has(id) or PLANNED.has(id)


static func create(id: String) -> DomainModule:
	var made: Variant = {
		"mechanics": MechanicsModule,
		"em": EMModule,
		"nuclear": NuclearModule,
		"wave": WaveModule,
		"optics": OpticsModule,
		"momentum": MomentumModule,
		"thermo": ThermoModule,
		"gas": GasModule,
		"rotation": RotationModule,
		"relativity": RelativityModule,
	}.get(id)
	return null if made == null else (made as GDScript).new()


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
