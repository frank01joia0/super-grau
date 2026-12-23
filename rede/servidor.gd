extends Node
## Servidor dedicado, sem tela. Uso: super-grau-servidor -- --porta=24680


func _ready() -> void:
	var porta: int = Rede.PORTA
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--porta="):
			porta = argumento.get_slice("=", 1).to_int()
	# Sem isto o laço roda sem parar e ocupa um núcleo inteiro.
	Engine.max_fps = 120
	Engine.physics_ticks_per_second = 1
	if Rede.hospedar(false, porta) != OK:
		push_error(Rede.aviso)
		get_tree().quit(1)
		return
	print("Servidor do Super Grau na porta %d/UDP" % porta)
	multiplayer.peer_connected.connect(func(id: int) -> void: print("entrou %d" % id))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: print("saiu %d (%d salas)" % [id, Rede.quantas_salas()]))
