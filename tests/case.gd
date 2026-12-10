class_name TestCase
extends RefCounted
## Base class for tests. The runner reads `checks` and `failures`.

var checks := 0
var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, expected, actual])


func check_near(actual: float, expected: float, message: String, tolerance := 0.001) -> void:
	check(absf(actual - expected) <= tolerance,
			"%s (expected %s, got %s)" % [message, expected, actual])
