class_name RuleStack
extends RefCounted
## Ordered layers of world rules: base mechanics, then whatever a world adds.

var modules: Array[DomainModule] = []


func push(module: DomainModule) -> void:
	modules.append(module)


func has_module(id: String) -> bool:
	return get_module(id) != null


func get_module(id: String) -> DomainModule:
	for m in modules:
		if m.id == id:
			return m
	return null


func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for m in modules:
		out.append(m.id)
	return out


func step(kernel: SimKernel, dt: float) -> void:
	for m in modules:
		m.accumulate_forces(kernel, dt)
	for m in modules:
		m.integrate(kernel, dt)
	for m in modules:
		m.resolve_constraints(kernel, dt)
