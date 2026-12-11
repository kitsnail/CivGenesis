class_name BalancedBot
extends RefCounted
## The existing AutoPlayer strategy, wrapped as a bot so playtest can name it.


func play_turn(g: Game) -> void:
	AutoPlayer.play_turn(g)
