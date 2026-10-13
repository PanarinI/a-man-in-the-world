extends SceneTree
## Снимок пробы «тепло» — сама «играет» по сценарию N кадров и снимает (2026-10-09).
## Godot --path proby/teplo --script res://tools/snimok.gd -- --kadr 300 --out /путь/к.png
## Сценарий: спутник ведёт Фотона к ближайшему недогретому огоньку и держит кнопку, пока тепло есть.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var kadr := 0
	var out := "user://snimok.png"
	for i in args.size():
		match args[i]:
			"--kadr": kadr = int(args[i + 1])
			"--out": out = args[i + 1]
	var uzel: Node = load("res://teplo.tscn").instantiate()
	root.add_child(uzel)
	await process_frame
	uzel.set_process(false)
	for _n in kadr:
		var cel: Vector2 = uzel.foton
		var zhat := false
		var luchshe := 1e9
		for p in uzel.poputchiki:
			var d: float = uzel.foton.distance_to(p.dom)
			if not p.polon and d < luchshe:
				luchshe = d
				cel = p.dom
		if luchshe < 1e9:
			# ведём к огоньку, остановившись чуть поодаль, и жмём, когда достаём
			cel = cel + (uzel.foton - cel).normalized() * 90.0
			zhat = uzel.foton.distance_to(cel) < 40.0
		uzel.shag(1.0 / 60.0, cel, zhat)
	for _i in 4:
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("снимок: ", out, " ", img.get_size(), " тепло=", snapped(uzel.teplo, 0.01), " спит=", uzel.spit,
		" попутчики=", uzel.poputchiki.map(func(p): return snapped(p.teplo, 0.01)))
	quit()
