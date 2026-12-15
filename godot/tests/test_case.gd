class_name TestCase
extends RefCounted
## Tiny assertion base for the headless test runner (tests/run_tests.gd).
## Each test_* method runs on a fresh instance.

var failures: PackedStringArray = []
var tree: SceneTree


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func near(a: float, b: float, tol: float, msg: String) -> void:
	check(absf(a - b) <= tol, "%s: expected %.4f ± %.4f, got %.4f" % [msg, b, tol, a])


func near_vec(a: Vector2, b: Vector2, tol: float, msg: String) -> void:
	check(a.distance_to(b) <= tol, "%s: expected %s ± %.4f, got %s" % [msg, b, tol, a])
