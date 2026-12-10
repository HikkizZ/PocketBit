class_name ObjectPool
extends RefCounted
## Reuses objects to avoid allocations during a wave.

var created := 0
var _factory: Callable
var _free: Array = []


func _init(factory: Callable) -> void:
	_factory = factory


func acquire() -> Variant:
	if _free.is_empty():
		created += 1
		return _factory.call()
	return _free.pop_back()


func release(item: Variant) -> void:
	_free.append(item)
