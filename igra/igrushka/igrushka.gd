extends Node2D
## Игрушка (11.10.2026): одна механика, настроенная на ощупь, — тянуть мокрый плед. Сначала игрушка, потом сцена
## (исследование агентами: Experimental Gameplay Project / World of Goo; game-sim-lab/remeslo/mehaniki.md).
## • Правило (11.10, автор: «действие делает указатель, а не герой»): огонёк сам ничего не двигает — он свет.
##   Щёлкнул по пледу — Фотон идёт и берётся за угол; дальше мышь ведёт ЕГО руку (как в Machinarium тянут
##   самого Йозефа). Мокрый плед тяжёлый: рука вязнет, выше головы не поднять, Фотон пыхтит. Замёрз — не берётся.
## • В порыв плед лёгкий: ветер поднимает его вместе с Фотоном, ты ведёшь их к спинке стула. Стих — падают.
## • В порыв ветра плед почти невесомый, ветер сам задирает угол — так мир показывает правило. В порыв можно
##   закинуть угол на спинку стула — плед повисает, тёплый аккорд.
## • Тепло видно на Фотоне тремя ступенями: тепло — зябко — уголёк (цвет пальто, свет головы, поза, «брр»).
##   Под сиденьем сухо — отогревается. Щелчок по земле — Фотон идёт туда. R — сначала.

const W := 1440.0
const H := 832.0
const POL_Y := 724.0
const START_X := 1385.0
const KUKLA_NOGI := Vector2(25.2, 179.6)
const KUKLA_GOLOVA := Vector2(6.1, -152.8)
const KUKLA_SHIRINA := 62.0
const R_GOLOVY := 22.0
const POD_SIDENEM := Vector2(262.0, 680.0)
const STUL := Rect2(205.0, 300.0, 490.0, 450.0)
const PLED_KOM := Rect2(700.0, 360.0, 650.0, 360.0)
const ZONA_SPINKA := Rect2(140.0, 15.0, 320.0, 230.0)
const SIDENE := [[250, 318], [688, 318]]

const N := 14                      # точек в полосе пледа
const SEG := 32.0                  # длина звена
const YAKOR := Vector2(935.0, 560.0)
const KONEC_POKOJ := Vector2(792.0, 668.0)

var vremya := 0.0
var teplo := 0.85
var stupen := 2                    # 2 тепло · 1 зябко · 0 уголёк
var foton_x := START_X
var cel_x := START_X
var idet := false
var vpravo := false
var faza := 0.0
var naklon := 0.0
var hop := 0.0
var vzdrog := 0.0
var cvet := Color(1, 1, 1)
var svet_k := 1.0
var foton_y := POL_Y
var foton_vy := 0.0
var derzhit := false                 # Фотон держит угол пледа
var k_uglu := false                  # идёт к углу, чтобы взяться
var nazhato := false                 # кнопка мыши зажата

var tochki := PackedVector2Array()
var prezhnie := PackedVector2Array()
var pokoj := PackedVector2Array()
var derzhu := false                  # ты ведёшь его руку (кнопка зажата, пока он держит)
var konec_cel := Vector2.ZERO
var navedeno := false
var napryag := 0.0
var skorost_konca := 0.0
var zacepilsya := false
var svoboden := false                # плед оторвался от кучи и весь у тебя в руке
var zacep_t := -1.0
var tkan_a := 1.0

var mysh := Vector2(1000.0, 300.0)
var ogonek := Vector2(1000.0, 300.0)
var veter_t := -1.0
var do_poryva := 3.5
var kapli: Array = []
var iskry: Array = []
var puzyr_t := -1.0
var pyhtel_t := -10.0
var poslednij_udar := -1.0
var poslednij_shag_znak := 1.0

var fon_pustoj: Sprite2D
var fon_kom: Sprite2D
var fon_spinka: Sprite2D
var kukla: Sprite2D
var tex_svet: GradientTexture2D
var tex_tkan: Texture2D
var tex_puzyr: Texture2D
var sloj_tkan: Sloj
var sloj_svet: Sloj
var sloj_dozhd: Sloj
var sloj_verh: Sloj
var snova: Label
var z_pustota: AudioStreamPlayer
var z_dozhd: AudioStreamPlayer
var z_gul: AudioStreamPlayer
var z_shoroh: AudioStreamPlayer
var z_razovye := {}
var z_nomer := {}


class Sloj:
	extends Node2D
	var risovat: Callable

	func _draw() -> void:
		risovat.call(self)


func _ready() -> void:
	randomize()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	fon_pustoj = _sprite("res://dozhd/fon.png", 1.0)
	fon_kom = _sprite("res://dozhd/fon-kom.png", 1.0)
	fon_spinka = _sprite("res://dozhd/fon-spinka.png", 0.0)
	tex_svet = _svet_tex()
	tex_tkan = load("res://igrushka/tkan.png")
	tex_puzyr = load("res://dozhd/puzyr.png")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sloj_tkan = _sloj(_risovat_tkan, null)
	sloj_tkan.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	kukla = Sprite2D.new()
	kukla.texture = load("res://dozhd/foton.png")
	kukla.centered = false
	add_child(kukla)
	sloj_svet = _sloj(_risovat_svet, add)
	sloj_dozhd = _sloj(_risovat_dozhd, null)
	sloj_verh = _sloj(_risovat_verh, null)
	snova = Label.new()
	var shrift := SystemFont.new()
	shrift.font_names = PackedStringArray(["Georgia", "Times New Roman"])
	shrift.font_italic = true
	snova.add_theme_font_override("font", shrift)
	snova.add_theme_font_size_override("font_size", 24)
	snova.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86))
	snova.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.06, 0.85))
	snova.add_theme_constant_override("outline_size", 8)
	snova.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	snova.position = Vector2(0.0, H - 60.0)
	snova.size = Vector2(W, 40.0)
	snova.text = "R — снова"
	snova.modulate.a = 0.0
	add_child(snova)
	for i in N:
		var t := float(i) / float(N - 1)
		var p := YAKOR.lerp(KONEC_POKOJ, t) + Vector2(0.0, sin(t * PI) * 26.0)
		pokoj.append(p)
		tochki.append(p)
		prezhnie.append(p)
	z_pustota = _petlya("pustota")
	z_dozhd = _petlya("dozhd_snaruzhi")
	z_gul = _petlya("gul")
	z_shoroh = _petlya("shoroh")
	for imya in ["shag", "udar", "golos", "veter", "hlop", "akkord"]:
		var pl: Array = []
		for _i in (5 if imya == "golos" else 2):
			var p := AudioStreamPlayer.new()
			p.stream = load("res://dozhd/zvuk/%s.wav" % imya)
			add_child(p)
			pl.append(p)
		z_razovye[imya] = pl
		z_nomer[imya] = 0
	_kukla(0.0)


func _sprite(put: String, a: float) -> Sprite2D:
	var f := Sprite2D.new()
	f.texture = load(put)
	f.centered = false
	f.modulate.a = a
	add_child(f)
	return f


func _sloj(f: Callable, mat: Material) -> Sloj:
	var s := Sloj.new()
	s.risovat = f
	if mat:
		s.material = mat
	add_child(s)
	return s


func _svet_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 256
	tx.height = 256
	return tx


func _petlya(imya: String) -> AudioStreamPlayer:
	var s: AudioStreamWAV = load("res://dozhd/zvuk/%s.wav" % imya)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	add_child(p)
	p.play()
	return p


func _razovyj(imya: String, db: float, vysota := 1.0) -> void:
	var pl: Array = z_razovye[imya]
	var i: int = z_nomer[imya]
	var p: AudioStreamPlayer = pl[i]
	p.volume_db = db
	p.pitch_scale = vysota
	p.play()
	z_nomer[imya] = (i + 1) % pl.size()


# ── ввод ────────────────────────────────────────────────────────────────────

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mysh = (make_input_local(e) as InputEventMouseMotion).position
	elif e is InputEventMouseButton:
		var b := make_input_local(e) as InputEventMouseButton
		if b.button_index != MOUSE_BUTTON_LEFT:
			return
		if b.pressed:
			nazhat(b.position)
		else:
			otpustit()
	elif e is InputEventKey:
		var k := e as InputEventKey
		if k.pressed and k.keycode == KEY_R:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().reload_current_scene()


func mozhno_vzyat(p: Vector2) -> bool:
	return not zacepilsya and p.distance_to(tochki[N - 1]) < 55.0


func nazhat(p: Vector2) -> void:
	mysh = p
	nazhato = true
	if zacepilsya:
		return
	if mozhno_vzyat(p) or (not svoboden and PLED_KOM.has_point(p)):
		if derzhit:
			derzhu = true                         # ведёшь его руку
		elif stupen == 0:
			vzdrog = 1.0
			_bormotat(2, 0.7)                     # замёрз — не берётся, мотает головой
			naklon = 0.08
		else:
			k_uglu = true
			_idti(clampf(tochki[N - 1].x + 20.0, 120.0, 1390.0))
		return
	if po_fotonu(p):
		puzyr_t = 0.0
		return
	if derzhit and not svoboden:
		derzhit = false                           # отпускает угол и идёт, куда показали
	k_uglu = false
	if STUL.has_point(p):
		_idti(470.0)
	else:
		_idti(clampf(p.x, 110.0, 1390.0))

func otpustit() -> void:
	nazhato = false
	if not derzhu:
		return
	derzhu = false
	if svoboden and ZONA_SPINKA.has_point(tochki[N - 1]):
		_zacepit()

func _idti(x: float) -> void:
	cel_x = x
	idet = true


# ── мир ─────────────────────────────────────────────────────────────────────

func sila_vetra() -> float:
	if veter_t < 0.0:
		return 0.0
	return clampf(minf(veter_t / 1.0, (3.4 - veter_t) / 0.7), 0.0, 1.0)


func legkost() -> float:
	return clampf(0.25 + 0.75 * sila_vetra(), 0.0, 1.0)


func pod_sidenem() -> bool:
	return foton_x > POD_SIDENEM.x and foton_x < POD_SIDENEM.y


func golova() -> Vector2:
	var gl := KUKLA_GOLOVA * kukla.scale
	if vpravo:
		gl.x = -gl.x
	return kukla.position + gl.rotated(kukla.rotation)


func po_fotonu(p: Vector2) -> bool:
	var g := golova()
	return p.distance_to(g) < 40.0 or (absf(p.x - foton_x) < 30.0 and p.y > g.y and p.y < foton_y + 5.0)


func _process(dt: float) -> void:
	vremya += dt
	vzdrog = maxf(0.0, vzdrog - dt * 2.5)
	ogonek = ogonek.lerp(mysh, 1.0 - exp(-dt * 12.0))
	_veter(dt)
	_teplo(dt)
	_foton(dt)
	_tkan(dt)
	_dozhd(dt)
	_kukla(dt)
	_zvuk()
	if puzyr_t >= 0.0:
		puzyr_t = -1.0 if puzyr_t > 3.2 else puzyr_t + dt
	if vremya > 1.8 and puzyr_t < 0.0 and not has_meta("mechta"):
		set_meta("mechta", true)
		puzyr_t = 0.0
	if not zacepilsya:
		var blizko_k := clampf(1.0 - tochki[N - 1].distance_to(ZONA_SPINKA.get_center()) / 700.0, 0.0, 1.0)
		var prizrak := (0.16 + 0.3 * blizko_k + 0.06 * sin(vremya * 3.0)) if derzhit else 0.0
		if not derzhit and veter_t >= 0.0:
			prizrak = 0.1 * sila_vetra()                 # порыв сам намекает, куда несёт
		fon_spinka.modulate.a = move_toward(fon_spinka.modulate.a, prizrak, dt * 1.5)
	if zacep_t >= 0.0:
		zacep_t += dt
		fon_kom.modulate.a = minf(fon_kom.modulate.a, 1.0 - clampf(zacep_t / 1.0, 0.0, 1.0))
		fon_spinka.modulate.a = clampf(zacep_t / 1.0, 0.0, 1.0)
		tkan_a = 1.0 - clampf(zacep_t / 0.8, 0.0, 1.0)
		if zacep_t > 2.5:
			snova.modulate.a = move_toward(snova.modulate.a, 0.8, dt * 0.5)
	var ost: Array = []
	for s in iskry:
		s[1] = float(s[1]) + dt
		if s[1] < 0.35:
			ost.append(s)
	iskry = ost
	for s in [sloj_tkan, sloj_svet, sloj_dozhd, sloj_verh]:
		s.queue_redraw()


func _veter(dt: float) -> void:
	if veter_t < 0.0:
		do_poryva -= dt
		if do_poryva <= 0.0:
			veter_t = 0.0
			_razovyj("veter", -3.0)
	else:
		veter_t += dt * (0.55 if derzhit and svoboden else 1.0)
		if veter_t > 3.4:
			veter_t = -1.0
			do_poryva = randf_range(6.0, 9.0)


func _teplo(dt: float) -> void:
	if pod_sidenem() and not idet:
		if teplo < 0.6:
			teplo = minf(0.6, teplo + 0.04 * dt)
	else:
		teplo = maxf(0.1, teplo - 0.003 * dt)
	var nov := 2 if teplo > 0.6 else (1 if teplo > 0.3 else 0)
	if nov != stupen:
		if nov < stupen:
			vzdrog = 1.0
			_bormotat(2, 0.8 if nov == 1 else 0.7)    # «брр»
		stupen = nov
	var cel_cvet: Color = [Color(0.5, 0.56, 0.72), Color(0.74, 0.79, 0.93), Color(1, 1, 1)][stupen]
	cvet = cvet.lerp(cel_cvet, 1.0 - exp(-dt * 2.0))
	svet_k = lerpf(svet_k, float([0.32, 0.65, 1.0][stupen]), 1.0 - exp(-dt * 2.0))


func _foton(dt: float) -> void:
	naklon = move_toward(naklon, 0.0, dt * 0.6)
	hop = move_toward(hop, 0.0, dt * 60.0)
	var letit := derzhit and svoboden
	if letit:
		# висит на пледе: ветер несёт обоих
		foton_x = tochki[N - 1].x
		foton_y = minf(POL_Y, tochki[N - 1].y + 168.0)
		foton_vy = 0.0
		vpravo = false
	else:
		if foton_y < POL_Y:                       # падает на землю
			foton_vy += 1700.0 * dt
			foton_y = minf(POL_Y, foton_y + foton_vy * dt)
			if foton_y >= POL_Y:
				hop = 10.0
				_razovyj("shag", -8.0, 0.7)
		if derzhit:
			# держит угол: идёт туда, куда ты тянешь, — медленно, плед тяжёлый
			vpravo = tochki[N - 1].x > foton_x
			if derzhu:
				var nado := clampf(mysh.x, tochki[N - 1].x - 70.0, tochki[N - 1].x + 70.0) - foton_x
				if absf(nado) > 6.0:
					foton_x += signf(nado) * minf(absf(nado), lerpf(22.0, 70.0, legkost()) * dt)
					faza += dt * 5.0
				naklon = (0.1 if vpravo else -0.1) * (0.5 + 0.5 * napryag) + 0.03 * sin(vremya * 9.0) * napryag
	if idet:
		var nado := cel_x - foton_x
		if absf(nado) < 3.0:
			foton_x = cel_x
			idet = false
			faza = 0.0
			if k_uglu:
				k_uglu = false
				derzhit = true
				konec_cel = tochki[N - 1]
				vpravo = false
				_razovyj("hlop", -10.0, 0.85)
				if nazhato:
					derzhu = true
		else:
			vpravo = nado > 0.0
			var bystro: float = [28.0, 55.0, 90.0][stupen]
			foton_x += signf(nado) * minf(absf(nado), bystro * dt)
			faza += dt * (6.0 + 2.0 * stupen)
			var znak := signf(sin(faza))
			if znak != poslednij_shag_znak:
				poslednij_shag_znak = znak
				_razovyj("shag", -15.0)

func _zacepit() -> void:
	zacepilsya = true
	derzhu = false
	derzhit = false
	foton_x = clampf(foton_x, 300.0, 640.0)      # отпускает и спрыгивает под стул
	zacep_t = 0.0
	hop = 34.0
	_razovyj("hlop", -4.0)
	_razovyj("akkord", -4.0)


func _tkan(dt: float) -> void:
	if zacepilsya:
		return
	var l := legkost()
	var veter := Vector2(-520.0, -420.0) * sila_vetra()
	var g := Vector2(0.0, 900.0 * (1.0 - 0.75 * sila_vetra()))
	if svoboden and not derzhit:
		g.y = 1400.0
	var konec_byl := tochki[N - 1]
	# куда тянет рука: вязко, и выше предела не поднять — тяжесть мокрой шерсти
	navedeno = not derzhit and mozhno_vzyat(ogonek)
	if derzhit:
		var cel := mysh if derzhu else konec_cel
		if not svoboden:
			cel.x = clampf(cel.x, foton_x - 55.0, foton_x + 55.0)      # рука — у Фотона
			cel.y = clampf(cel.y, POL_Y - 182.0, POL_Y - 40.0)          # выше головы не поднять
		elif not derzhu:
			# ветер поднимает и держит их в воздухе, чуть сносит влево; к спинке ведёшь ты
			cel = Vector2(konec_cel.x - 25.0 * sila_vetra() * dt, lerpf(konec_cel.y, 330.0, 1.0 - exp(-dt * 1.5)))
		konec_cel = konec_cel.lerp(cel, 1.0 - exp(-dt * lerpf(2.0, 13.0, l)))
		napryag = clampf((mysh - konec_cel).length() / 220.0, 0.0, 1.0) if derzhu else 0.0
		if napryag > 0.6 and vremya - pyhtel_t > 1.6:
			pyhtel_t = vremya
			_bormotat(2, 0.82)
			if veter_t < 0.0 and do_poryva > 2.0:
				do_poryva = 2.0
		if derzhu and svoboden and ZONA_SPINKA.has_point(konec_cel) and sila_vetra() > 0.3:
			_zacepit()
			return
		if not svoboden and sila_vetra() > 0.45:
			svoboden = true                       # ветер подхватил плед вместе с Фотоном
			_razovyj("hlop", -3.0)
			_bormotat(3, 1.2)
		if svoboden and sila_vetra() <= 0.0:
			derzhit = false                       # ветер стих — падают
			derzhu = false
	else:
		napryag = move_toward(napryag, 0.0, dt * 2.0)
	if svoboden and not zacepilsya:
		fon_kom.modulate.a = move_toward(fon_kom.modulate.a, 0.0, dt * 3.0)
		if not derzhit:
			var niz := 0.0
			for t in tochki:
				niz += t.y
			if niz / N > POL_Y - 25.0:
				_obratno_v_kuchu()
				return
	for i in N:
		if (i == 0 and not svoboden) or (derzhit and i == N - 1):
			continue
		var v := (tochki[i] - prezhnie[i]) * 0.94
		prezhnie[i] = tochki[i]
		var ves := float(i) / float(N - 1)
		tochki[i] += v + (g + veter * ves) * dt * dt
		if not derzhit and not svoboden:
			# сползает обратно на кучу; в порыв свободный конец задирает ветер — мир показывает правило
			var k := 2.6 * (1.0 - 0.95 * sila_vetra() * ves)
			tochki[i] = tochki[i].lerp(pokoj[i] + Vector2(0.0, -4.0 if navedeno and i == N - 1 else 0.0),
					1.0 - exp(-dt * k))
		tochki[i].y = minf(tochki[i].y, POL_Y + 8.0)
	if not svoboden:
		tochki[0] = YAKOR
	if derzhit:
		tochki[N - 1] = konec_cel
	for _it in 14:
		for i in N - 1:
			var a := tochki[i]
			var b := tochki[i + 1]
			var d := b - a
			var dl := d.length()
			if dl < 0.001:
				continue
			var popr := d * ((dl - SEG) / dl) * 0.5
			if i != 0 or svoboden:
				tochki[i] = a + popr
			if not (derzhit and i + 1 == N - 1):
				tochki[i + 1] = b - popr
		if not svoboden:
			tochki[0] = YAKOR
		if derzhit:
			tochki[N - 1] = konec_cel
	# натяжение держит руку: пока плед на куче, угол не уходит дальше его длины
	if derzhit and not svoboden and konec_cel.distance_to(YAKOR) > SEG * (N - 1) * 1.02:
		konec_cel = YAKOR + (konec_cel - YAKOR).limit_length(SEG * (N - 1) * 1.02)
	skorost_konca = lerpf(skorost_konca, tochki[N - 1].distance_to(konec_byl) / maxf(dt, 0.001), 1.0 - exp(-dt * 8.0))


func _obratno_v_kuchu() -> void:
	# ветер стих, плед шлёпнулся — и снова куча
	svoboden = false
	_razovyj("hlop", -8.0, 0.7)
	_bormotat(2, 0.85)
	for i in N:
		tochki[i] = pokoj[i]
		prezhnie[i] = pokoj[i]
	fon_kom.modulate.a = 1.0


func _verh_y(x: float) -> float:
	var a: Array = SIDENE[0]
	var b: Array = SIDENE[1]
	if x >= float(a[0]) and x <= float(b[0]):
		return 318.0
	return INF


func _dozhd(dt: float) -> void:
	var nado := 230.0 * dt
	while nado > 0.0:
		if randf() < nado:
			kapli.append([randf_range(-60.0, W + 260.0), randf_range(-90.0, -10.0), randf_range(950.0, 1350.0),
					randf_range(28.0, 64.0), randf_range(690.0, 830.0)])
		nado -= 1.0
	var vx := -380.0 * sila_vetra()
	var g := golova()
	var ostalis: Array = []
	for k in kapli:
		var x: float = float(k[0]) + vx * dt
		var y: float = float(k[1]) + float(k[2]) * dt
		k[0] = x
		k[1] = y
		var verh := _verh_y(x)
		if y >= verh and y < verh + 60.0:
			continue
		var v_foton := Vector2(x, y).distance_to(g) < R_GOLOVY + 4.0 or (absf(x - foton_x) < 24.0 and y > g.y + 20.0 and y < foton_y - 10.0)
		if v_foton:
			teplo = maxf(0.1, teplo - 0.0035)
			vzdrog = maxf(vzdrog, 0.3)
			iskry.append([Vector2(x, y), 0.0])
			if vremya - poslednij_udar > 0.25:
				poslednij_udar = vremya
				_razovyj("udar", -18.0)
			continue
		if y >= float(k[4]):
			continue
		ostalis.append(k)
	kapli = ostalis


func _bormotat(n: int, vysota: float) -> void:
	for i in n:
		get_tree().create_timer(0.13 * i).timeout.connect(
				func() -> void: _razovyj("golos", -5.0, vysota * (1.0 - 0.08 * i)))


func _kukla(_dt: float) -> void:
	var szhat := 0.8 if stupen == 0 else 0.0
	var bob := absf(sin(faza)) * 4.0 if idet else 0.0
	kukla.flip_h = vpravo
	kukla.offset = -Vector2(KUKLA_SHIRINA - KUKLA_NOGI.x if vpravo else KUKLA_NOGI.x, KUKLA_NOGI.y)
	var drozh := sin(vremya * 47.0) * 2.0 * (2 - stupen) * 0.5 + sin(vremya * 31.0) * vzdrog * 5.0
	kukla.position = Vector2(foton_x + drozh, foton_y - hop - bob)
	var letit := derzhit and svoboden
	kukla.rotation = (sin(faza) * 0.05 if idet else 0.0) + naklon + (sin(vremya * 4.0) * 0.12 if letit else 0.0)
	kukla.scale = Vector2(1.0 + 0.06 * szhat, 1.0 - 0.15 * szhat)
	kukla.modulate = cvet


func _zvuk() -> void:
	var lin := func(v: float) -> float: return linear_to_db(maxf(v, 0.0005))
	z_pustota.volume_db = lin.call(0.85) - 3.0
	z_dozhd.volume_db = lin.call(1.0)
	var kholod := 1.0 - svet_k
	z_gul.volume_db = lin.call((0.2 + 0.8 * svet_k) * (1.0 + 0.3 * sin(vremya * TAU * 5.5) * kholod)) - 2.0
	z_shoroh.volume_db = lin.call(clampf(skorost_konca / 600.0, 0.0, 1.0) * tkan_a) + 2.0


# ── рисование ────────────────────────────────────────────────────────────────

func _svet(s: CanvasItem, c: Vector2, r: float, cv: Color) -> void:
	s.draw_texture_rect(tex_svet, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, cv)


func _risovat_tkan(s: CanvasItem) -> void:
	if tkan_a <= 0.01:
		return
	var svet_napr := Vector2(-0.4, -0.9).normalized()
	var dlina_u := 0.0
	for i in N - 1:
		var p0 := tochki[i]
		var p1 := tochki[i + 1]
		var d := (p1 - p0)
		if d.length() < 0.01:
			continue
		var nrm := Vector2(-d.y, d.x).normalized()
		var shir := 2.3 if svoboden else 1.0           # оторвался — в руке весь плед, а не угол
		var w0 := lerpf(84.0, 54.0, float(i) / float(N - 1)) * 0.5 * shir
		var w1 := lerpf(84.0, 54.0, float(i + 1) / float(N - 1)) * 0.5 * shir
		var ten := 0.7 + 0.3 * absf(nrm.dot(svet_napr))
		if navedeno or derzhu:
			ten += 0.08
		var c := Color(ten, ten, ten, tkan_a)
		var u0 := dlina_u / 240.0
		dlina_u += d.length()
		var u1 := dlina_u / 240.0
		var quad := PackedVector2Array([p0 + nrm * w0, p1 + nrm * w1, p1 - nrm * w1, p0 - nrm * w0])
		var uv := PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)])
		s.draw_polygon(quad, PackedColorArray([c, c, c, c]), uv, tex_tkan)
	# мокрый край угла — тёмная кайма, за неё и берёшь
	var kon := tochki[N - 1]
	s.draw_circle(kon, 9.0, Color(0.25, 0.1, 0.1, 0.55 * tkan_a), true, -1.0, true)


func _risovat_svet(s: CanvasItem) -> void:
	var g := golova()
	_svet(s, g, 50.0 + 90.0 * svet_k, Color(1.0, 0.86, 0.62, 0.5 * svet_k))
	_svet(s, g, 26.0 + 18.0 * svet_k, Color(1.0, 0.95, 0.85, 0.65 * svet_k))
	var k := 58.0 if navedeno else (34.0 if derzhu else 44.0)
	_svet(s, _ogonek_vid(), k, Color(1.0, 0.86, 0.58, 0.55 if navedeno else 0.42))
	if derzhit and not zacepilsya:
		var bk := clampf(1.0 - tochki[N - 1].distance_to(ZONA_SPINKA.get_center()) / 600.0, 0.0, 1.0)
		_svet(s, Vector2(300.0, 70.0), 130.0 + 60.0 * bk, Color(1.0, 0.72, 0.4, 0.12 + 0.3 * bk))
	if zacep_t >= 0.0 and zacep_t < 2.0:
		_svet(s, Vector2(300.0, 140.0), 260.0 * zacep_t, Color(1.0, 0.7, 0.35, 0.35 * (2.0 - zacep_t)))
	for i in iskry:
		var v: float = i[1]
		_svet(s, i[0], 10.0 + v * 30.0, Color(0.8, 0.9, 1.0, 0.8 * (1.0 - v / 0.35)))


func _ogonek_vid() -> Vector2:
	# держишь тяжёлое — огонёк не уходит от угла дальше чем на ладонь: рука «вязнет»
	if derzhu:
		return konec_cel + (mysh - konec_cel).limit_length(46.0)
	return ogonek


func _risovat_dozhd(s: CanvasItem) -> void:
	var kos := Vector2(-380.0 * sila_vetra() / 1150.0, 1.0)
	for k in kapli:
		var x: float = k[0]
		var y: float = k[1]
		s.draw_line(Vector2(x, y) - kos * float(k[3]), Vector2(x, y), Color(0.86, 0.9, 1.0, 0.62), 1.7, true)


func _risovat_verh(s: CanvasItem) -> void:
	var g := golova()
	if derzhit and not zacepilsya:
		var plecho := kukla.position + (Vector2(4.0, -128.0) * kukla.scale).rotated(kukla.rotation)
		var ruka := Color(0.46, 0.11, 0.11) * cvet
		s.draw_line(plecho, tochki[N - 1], ruka, 7.0, true)
		s.draw_circle(tochki[N - 1], 5.0, ruka, true, -1.0, true)
	s.draw_circle(g, R_GOLOVY * (0.7 + 0.3 * svet_k) * kukla.scale.y,
			Color(0.98, 0.95, 0.88, 0.45 + 0.55 * svet_k), true, -1.0, true)
	var ov := _ogonek_vid()
	s.draw_circle(ov, 4.0 if derzhu else 5.0, Color(1.0, 0.96, 0.86, 0.95), true, -1.0, true)
	if derzhu and napryag > 0.1:
		s.draw_line(ov, konec_cel, Color(1.0, 0.9, 0.7, 0.25 * napryag), 1.2, true)
	if puzyr_t >= 0.0:
		var pa := clampf(puzyr_t / 0.3, 0.0, 1.0) * clampf((3.2 - puzyr_t) / 0.5, 0.0, 1.0)
		var c := g + Vector2(110.0, -150.0)
		for i in 3:
			var t := float(i + 1) / 4.0
			s.draw_circle(g.lerp(c, t * 0.7) + Vector2(0, -10), 4.0 + 3.0 * i, Color(0.9, 0.9, 0.95, 0.75 * pa), true,
					-1.0, true)
		s.draw_circle(c, 108.0, Color(0.93, 0.93, 0.96, 0.85 * pa), true, -1.0, true)
		s.draw_texture_rect(tex_puzyr, Rect2(c - Vector2(105, 105), Vector2(210, 210)), false, Color(1, 1, 1, pa))
