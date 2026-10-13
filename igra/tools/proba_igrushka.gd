extends SceneTree
## Проба игрушки «тянуть плед» с окном и снимками (11.10.2026): покой → наведение → щёлк, Фотон берётся →
## ведёшь его руку без ветра → порыв поднимает плед с Фотоном → к спинке → зацеп.
var s: Node
var out := "user://"
var pos := Vector2(1000, 300)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(quit)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out":
			out = args[i + 1]
	s = load("res://igrushka/igrushka.tscn").instantiate()
	root.add_child(s)
	s.do_poryva = 100.0
	await _zhdat(2.5)
	await _snimok("1-pokoj")
	var kon: Vector2 = s.tochki[s.N - 1]
	await _vesti(kon, 0.6)
	await _zhdat(0.4)
	await _snimok("2-navedeno")
	_knopka(true)
	var t0 := Time.get_ticks_msec()
	while not s.derzhit and Time.get_ticks_msec() - t0 < 12000:
		await _zhdat(0.1)
	await _snimok("2b-vzyalsya")
	await _vesti(Vector2(380, 160), 2.5)
	await _zhdat(1.0)
	await _snimok("3-tyazhelo")
	_knopka(false)
	pos = s.tochki[s.N - 1]
	s.veter_t = 0.0
	await _zhdat(1.6)
	await _snimok("4-poryv")
	pos = s.tochki[s.N - 1]
	_knopka(true)
	await _vesti(Vector2(330, 160), 0.6)
	await _snimok("4b-letit")
	await _vesti(Vector2(300, 120), 0.6)
	await _zhdat(0.3)
	_knopka(false)
	await _zhdat(1.2)
	await _snimok("5-zacepilsya")
	print("оторвался ", s.svoboden, " зацепился ", s.zacepilsya)
	quit()


func _v_okno(p: Vector2) -> Vector2:
	var okno := Vector2(DisplayServer.window_get_size())
	var k := minf(okno.x / 1440.0, okno.y / 832.0)
	return p * k + (okno - Vector2(1440, 832) * k) / 2.0


func _knopka(nazhato: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = nazhato
	e.position = _v_okno(pos)
	e.global_position = e.position
	Input.parse_input_event(e)


func _vesti(k: Vector2, sek: float) -> void:
	var ot := pos
	var t0 := Time.get_ticks_msec()
	while true:
		var d := clampf(float(Time.get_ticks_msec() - t0) / (sek * 1000.0), 0.0, 1.0)
		pos = ot.lerp(k, d)
		s.mysh = pos
		await process_frame
		if d >= 1.0:
			break


func _snimok(imya: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(imya + ".png"))


func _zhdat(sek: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sek * 1000.0:
		s.mysh = pos
		await process_frame
