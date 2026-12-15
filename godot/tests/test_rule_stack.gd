extends TestCase
## Rule stack composition and the domain registry.


class Recorder extends DomainModule:
	var log: Array
	func _init(p_id: String, p_log: Array) -> void:
		id = p_id
		log = p_log
	func accumulate_forces(_k: SimKernel, _dt: float) -> void:
		log.append(id + ":forces")
	func integrate(_k: SimKernel, _dt: float) -> void:
		log.append(id + ":integrate")
	func resolve_constraints(_k: SimKernel, _dt: float) -> void:
		log.append(id + ":constraints")


func test_phases_run_across_all_layers_in_order() -> void:
	var log := []
	var stack := RuleStack.new()
	stack.push(Recorder.new("base", log))
	stack.push(Recorder.new("extra", log))
	stack.step(SimKernel.new(), 0.01)
	check(log == ["base:forces", "extra:forces", "base:integrate", "extra:integrate",
		"base:constraints", "extra:constraints"], "phase order was %s" % [log])


func test_mechanics_is_always_the_base_layer() -> void:
	var stack := DomainRegistry.build_stack(PackedStringArray([]))
	check(stack.ids() == PackedStringArray(["mechanics"]), "empty list still gets mechanics")
	stack = DomainRegistry.build_stack(PackedStringArray(["mechanics", "mechanics"]))
	check(stack.ids().size() == 1, "no duplicate layers")


func test_every_spec_domain_is_known() -> void:
	for id in ["mechanics", "thermo", "fluid", "wave", "optics", "em", "quantum", "solid_state", "theoretical"]:
		check(DomainRegistry.is_known(id), "%s should be a known domain" % id)
	check(not DomainRegistry.is_known("astrology"), "unknown ids are rejected")
	check(DomainRegistry.is_implemented("mechanics"), "mechanics is implemented")
	check(not DomainRegistry.is_implemented("optics"), "optics is not implemented yet")
	check(DomainRegistry.create("optics") == null, "planned modules cannot be created")
