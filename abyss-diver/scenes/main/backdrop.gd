# res://scenes/main/backdrop.gd
# Keeps the water and marine-snow layers centred on the camera. The shaders read
# world position, so the water scrolls and the snow parallaxes on its own.
extends Node2D

@export var follow: Node2D


func _process(_delta: float) -> void:
	if follow:
		global_position = follow.global_position
