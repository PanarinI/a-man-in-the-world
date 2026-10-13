extends SceneTree
## Проба сцены «Остров, где шёл дождь» v2 (режим А) щелчками, как от руки (11.10.2026).
## Путь: пузырь-мечта → лужа → под стул → плед (без ветра — не поднять) → у пледа ждём порыв → держать край
## в порыв → плед на спинке → угол → шалаш → реплика → звёздочка → огонёк рядом — смех.
## Godot --path igra --script res://tools/proba_dozhd2.gd -- --out <папка для снимков>

var s: Node
var out := "user://"
var pos := Vector2(900, 250)


func _initialize() -> void:
	create_timer(170.0).timeout.connect(quit)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out":
			out = args[i + 1]
	s = load("res://dozhd/dozhd.tscn").instantiate()
	root.add_child(s)
	await _zhdat(1.5)
	_otchet("старт")
	await _snimok("01-start")
	await _shchelk(s.golova() + Vector2(0, 40))
	await _zhdat(0.8)
	_otchet("щёлк по Фотону — пузырь")
	await _snimok("02-puzyr")
	await _shchelk(Vector2(910, 730))
	await _poka(func() -> bool: return s.delo == 4, 12.0)        # LUZHA
	await _zhdat(1.0)
	_otchet("лужа")
	await _snimok("03-luzha")
	await _shchelk(Vector2(450, 600))
	await _poka(func() -> bool: return s.delo == 0 and absf(s.foton_x - 560.0) < 4.0, 15.0)
	_otchet("под стулом")
	await _snimok("04-pod-stulom")
	await _shchelk(Vector2(1000, 550))                            # плед, когда ветра нет
	await _poka(func() -> bool: return s.delo == 2 or s.pled == 1, 12.0)
	await _poka(func() -> bool: return s.delo != 2 or s.pled == 1, 6.0)
	_otchet("тянул без ветра")
	var popytok := 0
	while s.pled == 0 and popytok < 6:
		await _poka(func() -> bool: return s.veter_t > 0.2 and s.veter_t < 0.7, 15.0)
		_otchet("слышен порыв — щёлк по пледу")
		await _shchelk(Vector2(1000, 550))
		await _zhdat(0.9)
		if s.perehod >= 0.0:
			await _snimok("05-veter")
		await _poka(func() -> bool: return s.pled == 1 or (s.delo != 2 and s.perehod < 0.0), 6.0)
		popytok += 1
	await _zhdat(0.5)
	_otchet("плед на спинке, попыток: %d" % popytok)
	await _snimok("06-spinka")
	await _shchelk(Vector2(640, 380))
	await _poka(func() -> bool: return s.pled == 2, 12.0)
	await _zhdat(1.0)
	_otchet("шалаш")
	await _snimok("07-shalash")
	await _poka(func() -> bool: return s.glavnaya and s.rech_t > 3.2, 15.0)
	_otchet("реплика: «%s»" % s.replika.text.replace("\n", " / "))
	await _snimok("08-replika")
	await _poka(func() -> bool: return s.rech_t < 0.0, 8.0)
	await _shchelk(s.ZVEZDOCHKA)
	await _zhdat(1.6)
	_otchet("звёздочка: «%s»" % s.replika.text)
	await _snimok("09-zvezdochka")
	await _poka(func() -> bool: return s.rech_t < 0.0, 8.0)
	await _vesti(s.golova() + Vector2(40, -8), 1.0)
	await _poka(func() -> bool: return s.konec_t >= 0.0, 8.0)
	await _zhdat(0.3)
	_otchet("смех")
	await _snimok("10-smeh")
	await _zhdat(4.5)
	_otchet("конец")
	await _snimok("11-konec")
	quit()


func _otchet(chto: String) -> void:
	print("[%5.1f с] %-36s плед=%d дело=%d тепло=%.2f x=%.0f ветер=%.1f" % [s.vremya, chto, s.pled, s.delo, s.teplo,
			s.foton_x, s.veter_t])


func _v_okno(p: Vector2) -> Vector2:
	var okno := Vector2(DisplayServer.window_get_size())
	var k := minf(okno.x / 1440.0, okno.y / 832.0)
	return p * k + (okno - Vector2(1440, 832) * k) / 2.0


func _vesti(k: Vector2, sek: float) -> void:
	var ot := pos
	var t0 := Time.get_ticks_msec()
	while true:
		var dolya := clampf(float(Time.get_ticks_msec() - t0) / (sek * 1000.0), 0.0, 1.0)
		pos = ot.lerp(k, dolya)
		var e := InputEventMouseMotion.new()
		e.position = _v_okno(pos)
		e.global_position = e.position
		Input.parse_input_event(e)
		s.mysh = pos
		await process_frame
		if dolya >= 1.0:
			break


func _shchelk(p: Vector2) -> void:
	await _vesti(p, 0.4)
	for nazhato in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = nazhato
		e.position = _v_okno(p)
		e.global_position = e.position
		Input.parse_input_event(e)
		await process_frame


func _poka(uslovie: Callable, sek: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not uslovie.call() and Time.get_ticks_msec() - t0 < sek * 1000.0:
		s.mysh = pos
		await process_frame


func _snimok(imya: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(imya + ".png"))


func _zhdat(sek: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sek * 1000.0:
		s.mysh = pos
		await process_frame
