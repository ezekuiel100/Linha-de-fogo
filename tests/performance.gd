extends Node
## Mede a partida na posição inicial, com a simulação rodando e sem capturas de tela.
## Use --fixed-fps 60 para simular os mesmos instantes em cada execução.

const MAIN := preload("res://scenes/main.tscn")
const WARMUP := 60
const SAMPLES := 180


func _ready() -> void:
	if not Game.testing:
		push_error("Execute o teste de desempenho com -- --test.")
		get_tree().quit(1)
		return
	if DisplayServer.get_name() == "headless":
		print("Sem renderização")
	else:
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = Vector2i(1600, 900)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		await get_tree().process_frame
		print("%s · %s" % [RenderingServer.get_video_adapter_name(), get_window().size])
	print("mapa | carga (ms) | média (ms) | p95 (ms) | nós | chamadas de desenho | primitivas")
	for index in range(Game.BASE, MissionList.ALL.size()):
		seed(42)
		Game.mission = index
		Game.night = false
		var title: String = "Base" if Game.at_base() else MissionList.ALL[index].title
		var start := Time.get_ticks_usec()
		var main := MAIN.instantiate()
		add_child(main)
		while not main.ready_to_play:
			if Time.get_ticks_usec() - start > 30000000:
				push_error("Tempo de carga excedido em %s" % title)
				get_tree().quit(1)
				return
			await get_tree().process_frame
		var load_ms := (Time.get_ticks_usec() - start) / 1000.0
		for i in WARMUP:
			await get_tree().process_frame
		var samples := PackedInt64Array()
		start = Time.get_ticks_usec()
		var last := start
		for i in SAMPLES:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			samples.append(now - last)
			last = now
		samples.sort()
		var mean := (last - start) / (1000.0 * SAMPLES)
		var p95 := samples[ceili(SAMPLES * 0.95) - 1] / 1000.0
		print("%s | %.1f | %.2f | %.2f | %d | %d | %d" % [title, load_ms, mean, p95,
			get_tree().get_node_count(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		main.queue_free()
		await get_tree().process_frame
	# A sirene da última missão pode começar no último quadro da amostra.
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for sound in get_tree().root.find_children("*", kind, true, false):
			sound.stop()
	for i in 6:
		OS.delay_msec(20)
		await get_tree().process_frame
	get_tree().quit()
