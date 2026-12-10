class_name Economy
extends RefCounted
## Credits and base lives of one run.

var credits := 0
var lives := 0


func _init(start_credits: int, start_lives: int) -> void:
	credits = start_credits
	lives = start_lives


func spend(amount: int) -> bool:
	if amount > credits:
		return false
	credits -= amount
	return true


func earn(amount: int) -> void:
	credits += amount


func lose_lives(amount: int) -> void:
	lives = maxi(lives - amount, 0)
