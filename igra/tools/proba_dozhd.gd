extends SceneTree
## Проба сцены «Остров, где шёл дождь» настоящим вводом (11.10.2026): мышь идёт через Input, как от руки.
## Сценарий игрока: дождь бьёт Фотона → огонёк над головой укрывает → огонёк показывает укрытие под стулом →
## Фотон идёт → под стулом реплика → огонёк подсаживается ближе и замирает → смех, дождь стихает.
## Godot --path igra --script res://tools/proba_dozhd.gd -- --out <папка для снимков>

var scena: Node
var out := "user://"
var pos := Vector2(1000, 250)


func _initialize() -> void:
	create_timer(150.0).timeout.connect(quit)
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out":
			out = args[i + 1]
	scena = load("res://dozhd/dozhd.tscn").instantiate()
	root.add_child(scena)
	await _zhdat(0.5)
	await _vesti(Vector2(1000, 250), 0.3)
	await _zhdat(3.0)
	_otchet("1 дождь бьёт, огонёк в стороне")
	await _snimok("1-dozhd")
	var g: Vector2 = scena.golova()
	await _vesti(g + Vector2(0, -60), 1.2)
	for _i in 10:
		await _vesti(scena.golova() + Vector2(randf_range(-8, 8), -58), 0.5)
	_otchet("2 огонёк над головой 5 с")
	await _snimok("2-shchit")
	await _vesti(Vector2(528, 560), 1.5)
	var t := 0.0
	while scena.shag == 0 and t < 20.0:
		await _vesti(Vector2(528 + randf_range(-3, 3), 560), 0.25)
		t += 0.25
	_otchet("3 Фотон пошёл через %.1f с ожидания в укрытии" % t)
	await _zhdat(3.0)
	await _snimok("3-idet")
	t = 0.0
	while scena.shag < 2 and t < 20.0:
		await _zhdat(0.25)
		t += 0.25
	await _zhdat(2.5)
	_otchet("4 под стулом")
	await _snimok("4-pod")
	t = 0.0
	while scena.shag < 4 and t < 20.0:
		await _zhdat(0.25)
		t += 0.25
	_otchet("5 реплика: «%s»" % scena.replika.text.replace("\n", " / "))
	await _snimok("5-replika")
	await _vesti(scena.golova() + Vector2(34, -10), 1.5)
	t = 0.0
	while scena.shag < 5 and t < 10.0:
		await _vesti(scena.golova() + Vector2(34, -10), 0.2)
		t += 0.2
	_otchet("6 огонёк рядом и замер %.1f с → смех" % t)
	await _zhdat(0.4)
	await _snimok("6-smeh")
	await _zhdat(5.0)
	_otchet("7 конец")
	await _snimok("7-konec")
	print("звук: пустота ", scena.z_pustota.playing, " гул ", scena.z_gul.playing,
			" под стулом ", scena.z_vnutri.playing, " (петли живы после ", int(scena.vremya), " с)")
	quit()


func _otchet(chto: String) -> void:
	print("[%5.1f с] %s | шаг=%d тепло=%.2f доверие=%.2f огонёк=%s голова=%s" % [scena.vremya, chto, scena.shag,
			scena.teplo, scena.doverie, scena.ogonek.round(), scena.golova().round()])


func _v_okno(p: Vector2) -> Vector2:
	var okno := Vector2(DisplayServer.window_get_size())
	var k := minf(okno.x / 1440.0, okno.y / 832.0)
	return p * k + (okno - Vector2(1440, 832) * k) / 2.0


func _vesti(k: Vector2, sek: float) -> void:
	# по настоящему времени, а не по кадрам: кадров в секунду бывает больше 60
	var ot := pos
	var t0 := Time.get_ticks_msec()
	while true:
		var dolya := clampf(float(Time.get_ticks_msec() - t0) / (sek * 1000.0), 0.0, 1.0)
		pos = ot.lerp(k, dolya)
		var e := InputEventMouseMotion.new()
		e.position = _v_okno(pos)
		e.global_position = e.position
		Input.parse_input_event(e)
		scena.mysh = pos          # поверх событий: настоящий курсор под окном не должен мешать пробе
		await process_frame
		if dolya >= 1.0:
			break


func _snimok(imya: String) -> void:
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(imya + ".png"))


func _zhdat(sek: float) -> void:
	await create_timer(sek).timeout
