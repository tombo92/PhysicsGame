class_name ConceptGraph
extends RefCounted
## The physics and math concept graphs plus Bob's evolution ladder
## (spec §4, §6, §9.4), read from res://data/concept_graph.json.

const PATH := "res://data/concept_graph.json"

var physics_edges: Array = []
var math_edges: Array = []
## Array of {id, name, requires: [concept ids], blurb}
var evolution: Array = []


static func load_default() -> ConceptGraph:
	var g := ConceptGraph.new()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ConceptGraph: %s is missing or malformed" % PATH)
		return g
	g.physics_edges = parsed.get("physics", {}).get("edges", [])
	g.math_edges = parsed.get("math", {}).get("edges", [])
	g.evolution = parsed.get("evolution", [])
	return g


## The furthest evolution stage whose requirements are all met. Stages are
## ordered, so Bob cannot skip one even if a later stage's concepts are
## known.
func stage_for(known: PackedStringArray) -> Dictionary:
	var current: Dictionary = evolution[0] if not evolution.is_empty() else {}
	for stage in evolution:
		for req in stage.get("requires", []):
			if not known.has(req):
				return current
		current = stage
	return current
