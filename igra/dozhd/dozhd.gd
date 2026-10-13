extends Node2D
## «Остров, где шёл дождь» — живая сцена v2 (11.10.2026). Режим А (DECISIONS 11.10): играешь через Фотона.
## Светлячок-курсор — рука игрока и огонёк из сказки: навёл — Фотон смотрит, щёлкнул — Фотон идёт и делает сам.
## Задача (dizajn/scena-04-dozhd.md): согреться. Под голым стулом сухо, но в порыв дождь задувает сбоку;
## плед мокрый и тяжёлый — одному не поднять; держать край в порыв ветра — плед взлетает и цепляется за спинку;
## потянуть свисающий угол — шалаш; внутри тепло, реплика; огонёк подсел ближе и замер — смех.
## Касания: капля-звезда, лужа, ножка стула, звёздочка под сиденьем, сам Фотон (пузырь-мечта).
## Тепло — забота: снаружи уходит, в шалаше растёт; совсем замёрз — под дождь не выходит.
## Картинки — tools/raskadrovka.py + tools/scena_dozhd_sloi.py; кукла — tools/foton_kukla.py; звук — tools/zvuk_stemy.py.
## Первая версия (свет ведёт, Фотон идёт следом) — arhiv/dozhd_v1.gd.txt. R — сначала.

const W := 1440.0
const H := 832.0
const POL_Y := 724.0
const START_X := 1385.0
const POD_STULOM := 560.0
const KUKLA_NOGI := Vector2(25.2, 179.6)
const KUKLA_GOLOVA := Vector2(6.1, -152.8)
const KUKLA_SHIRINA := 62.0
const R_GOLOVY := 22.0
const R_SHCHIT := 66.0
const GOLOS_NOTY := [1.0, 1.122, 1.26, 1.335, 1.5]

# где что на картинке (координаты кадра 1440×832)
const STUL := Rect2(205.0, 300.0, 490.0, 450.0)
const PLED_KOM := Rect2(700.0, 360.0, 650.0, 360.0)
const UGOL := Rect2(515.0, 265.0, 250.0, 200.0)
const LUZHA := Rect2(800.0, 705.0, 230.0, 50.0)
const NOZHKA := Rect2(606.0, 420.0, 64.0, 300.0)
const ZVEZDOCHKA := Vector2(575.0, 392.0)
const VNUTRI := Vector2(440.0, 730.0)       # x-пределы, где Фотон внутри шалаша
const POD_SIDENEM := Vector2(262.0, 680.0)  # x-пределы под сиденьем

# поверхности, о которые разбиваются капли: по состоянию пледа — ломаные [x, y]
const SIDENE := [[250, 318], [688, 318]]
const KONTUR_KOM := [[700, 700], [790, 560], [860, 395], [1000, 365], [1150, 430], [1250, 560], [1345, 700]]
const KONTUR_SPINKA := [[60, 700], [150, 250], [165, 60], [300, 40], [520, 270], [760, 430]]
const KONTUR_SHALASH := [[90, 700], [110, 220], [170, 60], [330, 40], [520, 270], [700, 380], [820, 480], [850, 600],
		[1150, 690]]

enum Delo { NET, IDET, TYANET, UGOL, LUZHA, NOZHKA, LOVIT, OTKAZ, SIDIT, RADUETSYA }

var vremya := 0.0
var teplo := 0.9
var foton_x := START_X
var vpravo := false
var faza := 0.0
var vzdrog := 0.0
var naklon := 0.0
var hop := 0.0
var delo: int = Delo.NET
var posle: int = Delo.NET
var t_delo := 0.0
var cel_x := START_X
var pled := 0                              # 0 ком · 1 на спинке · 2 шалаш
var perehod := -1.0                        # время перелёта пледа
var ogonek := Vector2(900.0, 250.0)
var mysh := Vector2(900.0, 250.0)
var skorost := 0.0
var kapli: Array = []
var iskry: Array = []
var plotnost := 1.0
var zakryt := 0.0
var teplo_pod := 0.0
var veter_t := -1.0
var do_poryva := 5.0
var puzyr_t := -1.0
var luzha_t := -1.0
var bylo := {}                             # какие касания уже были
var rech := ""
var rech_t := -1.0
var pokazano_bukv := 0
var vnutri_t := 0.0
var glavnaya := false
var blizko := 0.0
var konec_t := -1.0
var poslednij_udar := -1.0
var poslednyaya_iskra := -1.0
var poslednij_shag_znak := 1.0

var fony := {}
var kukla: Sprite2D
var sloj_teplo: Sloj
var sloj_svet: Sloj
var sloj_dozhd: Sloj
var sloj_verh: Sloj
var replika: Label
var nazvanie: Label
var tex_svet: GradientTexture2D
var tex_puzyr: Texture2D
var z_pustota: AudioStreamPlayer
var z_snaruzhi: AudioStreamPlayer
var z_vnutri: AudioStreamPlayer
var z_gul: AudioStreamPlayer
var z_terc: AudioStreamPlayer
var z_razovye := {}
var z_nomer := {}


class Sloj:
	extends Node2D
	var risovat: Callable

	func _draw() -> void:
		risovat.call(self)


# ── сборка ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	randomize()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	for imya in ["fon-kom", "fon-veter", "fon-spinka", "fon-shalash"]:
		var f := Sprite2D.new()
		f.texture = load("res://dozhd/%s.png" % imya)
		f.centered = false
		f.modulate.a = 1.0 if imya == "fon-kom" else 0.0
		add_child(f)
		fony[imya] = f
	tex_svet = _svet_tex()
	tex_puzyr = load("res://dozhd/puzyr.png")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sloj_teplo = _sloj(_risovat_teplo, add)
	kukla = Sprite2D.new()
	kukla.texture = load("res://dozhd/foton.png")
	kukla.centered = false
	add_child(kukla)
	sloj_svet = _sloj(_risovat_svet, add)
	sloj_dozhd = _sloj(_risovat_dozhd, null)
	sloj_verh = _sloj(_risovat_verh, null)
	var shrift := SystemFont.new()
	shrift.font_names = PackedStringArray(["Georgia", "Times New Roman"])
	shrift.font_italic = true
	replika = _nadpis(shrift, 30, Vector2.ZERO, 460.0)
	nazvanie = _nadpis(shrift, 26, Vector2(0.0, H - 70.0), W)
	nazvanie.text = "Остров, где шёл дождь\nR — сначала"
	nazvanie.modulate.a = 0.0
	z_pustota = _petlya("pustota")
	z_snaruzhi = _petlya("dozhd_snaruzhi")
	z_vnutri = _petlya("dozhd_vnutri")
	z_gul = _petlya("gul")
	z_terc = _petlya("gul_terc")
	for imya in ["shag", "udar", "iskra", "smeh", "golos", "veter", "hlop", "tuk", "chajnik"]:
		var pl: Array = []
		for _i in (6 if imya == "golos" else 3):
			var p := AudioStreamPlayer.new()
			p.stream = load("res://dozhd/zvuk/%s.wav" % imya)
			add_child(p)
			pl.append(p)
		z_razovye[imya] = pl
		z_nomer[imya] = 0
	_kukla()
	_zvuk()


func _sloj(f: Callable, mat: Material) -> Sloj:
	var s := Sloj.new()
	s.risovat = f
	if mat:
		s.material = mat
	add_child(s)
	return s


func _nadpis(shrift: Font, razmer: int, poz: Vector2, shirina: float) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", shrift)
	l.add_theme_font_size_override("font_size", razmer)
	l.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.06, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = poz
	l.size = Vector2(shirina, 80.0)
	add_child(l)
	return l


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
		if b.pressed and b.button_index == MOUSE_BUTTON_LEFT:
			shchelchok(b.position)
	elif e is InputEventKey:
		var k := e as InputEventKey
		if k.pressed and k.keycode == KEY_R:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().reload_current_scene()


func po_fotonu(p: Vector2) -> bool:
	var g := golova()
	return p.distance_to(g) < 40.0 or (absf(p.x - foton_x) < 30.0 and p.y > g.y and p.y < POL_Y + 5.0)


func shchelchok(p: Vector2) -> void:
	if perehod >= 0.0 or delo == Delo.UGOL:
		return
	if delo == Delo.TYANET and not PLED_KOM.has_point(p):
		delo = Delo.NET                          # отпустил край — щёлкнули в другое место
	elif delo == Delo.TYANET:
		return
	if po_fotonu(p):
		if v_shalashe() and teplo > 0.7:
			_skazat("Мм…")
			delo = Delo.RADUETSYA
			t_delo = 0.0
		else:
			puzyr_t = 0.0
		return
	if pled == 2 and v_shalashe() and teplo_pod > 0.5 and p.distance_to(ZVEZDOCHKA) < 34.0:
		_skazat("Это я нарисовал?..")
		bylo["zvezdochka"] = true
		return
	if pled == 0 and PLED_KOM.has_point(p):
		_idti(780.0, Delo.TYANET)
	elif pled == 1 and UGOL.has_point(p):
		_idti(POD_STULOM + 40.0, Delo.UGOL)
	elif LUZHA.has_point(p):
		_idti(845.0, Delo.LUZHA)
	elif NOZHKA.has_point(p):
		_idti(706.0, Delo.NOZHKA)
	elif STUL.has_point(p):
		_idti(POD_STULOM, Delo.NET)
	elif p.y < POL_Y - 80.0 and absf(p.x - foton_x) < 220.0 and not pod_sidenem():
		delo = Delo.LOVIT
		t_delo = 0.0
	else:
		_idti(clampf(p.x, 110.0, 1390.0), Delo.NET)


func _idti(x: float, chto: int) -> void:
	var naruzhu := x < POD_SIDENEM.x or x > POD_SIDENEM.y
	if teplo < 0.3 and pod_sidenem() and naruzhu:
		delo = Delo.OTKAZ                        # совсем замёрз — под дождь не пойдёт
		t_delo = 0.0
		_bormotat(2, 0.85)
		return
	cel_x = x
	posle = chto
	delo = Delo.IDET
	t_delo = 0.0


# ── мир ─────────────────────────────────────────────────────────────────────

func pod_sidenem() -> bool:
	return foton_x > POD_SIDENEM.x and foton_x < POD_SIDENEM.y


func v_shalashe() -> bool:
	return pled == 2 and perehod < 0.0 and foton_x > VNUTRI.x and foton_x < VNUTRI.y


func sila_vetra() -> float:
	if veter_t < 0.0:
		return 0.0
	return clampf(minf(veter_t / 1.2, (3.2 - veter_t) / 0.6), 0.0, 1.0)


func pik_vetra() -> bool:
	return veter_t > 0.9 and veter_t < 2.9


func golova() -> Vector2:
	var gl := KUKLA_GOLOVA * kukla.scale
	if vpravo:
		gl.x = -gl.x
	return kukla.position + gl.rotated(kukla.rotation)


func _drozh() -> float:
	var kholod := clampf(1.0 - teplo, 0.0, 1.0) * (1.0 - zakryt)
	return sin(vremya * 47.0) * 2.2 * kholod * kholod + sin(vremya * 31.0) * vzdrog * 6.0


func _process(dt: float) -> void:
	vremya += dt
	t_delo += dt
	vzdrog = maxf(0.0, vzdrog - dt * 2.5)
	var staryj := ogonek
	ogonek = ogonek.lerp(mysh, 1.0 - exp(-dt * 9.0))
	skorost = lerpf(skorost, ogonek.distance_to(staryj) / maxf(dt, 0.001), 1.0 - exp(-dt * 8.0))
	_veter(dt)
	_dela(dt)
	_teplo(dt)
	_dozhd(dt)
	_rech(dt)
	_perehod(dt)
	_kukla()
	_zvuk()
	if puzyr_t >= 0.0:
		puzyr_t = -1.0 if puzyr_t > 3.2 else puzyr_t + dt
	if vremya > 2.5 and not bylo.has("mechta_1"):
		bylo["mechta_1"] = true
		puzyr_t = 0.0
	if pled == 1 and perehod < 0.0 and not bylo.has("mechta_2"):
		bylo["mechta_2"] = true
		puzyr_t = 0.0
	if luzha_t >= 0.0:
		luzha_t = -1.0 if luzha_t > 2.4 else luzha_t + dt
	var ost: Array = []
	for s in iskry:
		s[1] = float(s[1]) + dt
		if s[1] < 0.35:
			ost.append(s)
	iskry = ost
	for s in [sloj_teplo, sloj_svet, sloj_dozhd, sloj_verh]:
		s.queue_redraw()


func _veter(dt: float) -> void:
	if veter_t < 0.0:
		do_poryva -= dt
		if do_poryva <= 0.0:
			veter_t = 0.0
			_razovyj("veter", -3.0)
	else:
		veter_t += dt
		if veter_t > 3.2:
			veter_t = -1.0
			do_poryva = randf_range(7.0, 11.0)
	if pled == 0 and perehod < 0.0:
		var f: Sprite2D = fony["fon-veter"]
		f.modulate.a = move_toward(f.modulate.a, 1.0 if pik_vetra() else 0.0, dt * 2.5)


func _dela(dt: float) -> void:
	naklon = move_toward(naklon, 0.0, dt * 0.6)
	hop = move_toward(hop, 0.0, dt * 60.0)
	match delo:
		Delo.IDET:
			var nado := cel_x - foton_x
			if absf(nado) < 3.0:
				foton_x = cel_x
				faza = 0.0
				delo = posle
				t_delo = 0.0
				_nachat(delo)
			else:
				vpravo = nado > 0.0
				foton_x += signf(nado) * minf(absf(nado), (55.0 + 40.0 * teplo) * dt)
				faza += dt * (7.0 + 3.0 * teplo)
				var znak := signf(sin(faza))
				if znak != poslednij_shag_znak:
					poslednij_shag_znak = znak
					_razovyj("shag", -15.0)
		Delo.TYANET:
			vpravo = true
			naklon = -0.12 + 0.05 * sin(t_delo * 9.0)
			if veter_t < 0.0 and do_poryva > 2.5:
				do_poryva = 2.5                  # держит край — ветер отвечает
			if t_delo > 1.2 and not bylo.has("pyhtel"):
				bylo["pyhtel"] = true
				_bormotat(3, 0.8)                # тяжёлый, одному не поднять
			if pik_vetra() and t_delo > 0.4:
				_pled_vzletaet()
			elif t_delo > 9.0 or teplo < 0.2:
				_bormotat(2, 0.75)
				delo = Delo.SIDIT
				t_delo = 0.0
		Delo.UGOL:
			if t_delo < 0.9:
				hop = absf(sin(t_delo * 7.0)) * 26.0
			elif perehod < 0.0 and pled == 1:
				_razovyj("hlop", -6.0)
				perehod = 0.0
		Delo.LUZHA:
			naklon = 0.1 if vpravo else -0.1
			if t_delo > 2.2:
				delo = Delo.NET
		Delo.NOZHKA:
			vpravo = false
			naklon = -0.08 if fmod(t_delo, 0.35) < 0.12 and t_delo < 0.7 else 0.0
			if t_delo > 2.4:
				delo = Delo.NET
		Delo.LOVIT:
			naklon = 0.06
			if t_delo > 0.35 and t_delo - dt <= 0.35:
				vzdrog = 1.0
				teplo = maxf(0.12, teplo - 0.02)
				iskry.append([golova() + Vector2(14, -26), 0.0, false])
				_razovyj("udar", -10.0)
			if t_delo > 1.2:
				delo = Delo.NET
		Delo.OTKAZ:
			naklon = sin(t_delo * 18.0) * 0.07
			if t_delo > 1.0:
				delo = Delo.NET
		Delo.SIDIT:
			if t_delo > 1.5:
				delo = Delo.NET
		Delo.RADUETSYA:
			hop = absf(sin(t_delo * 8.0)) * 6.0 if t_delo < 0.8 else 0.0
			if t_delo > 1.0:
				delo = Delo.NET
	# смотрит туда, где огонёк касается чего-то; в порыв — на плед, который поднимает ветер
	if delo == Delo.NET:
		var cel := _pod_kursorom()
		if cel != Vector2.ZERO:
			naklon = move_toward(naklon, 0.04 * signf(cel.x - foton_x), dt * 0.3)
		elif pled == 0 and pik_vetra():
			naklon = move_toward(naklon, 0.05, dt * 0.3)


func _pod_kursorom() -> Vector2:
	for r in [STUL, LUZHA, NOZHKA]:
		if (r as Rect2).has_point(ogonek):
			return (r as Rect2).get_center()
	if pled == 0 and PLED_KOM.has_point(ogonek):
		return PLED_KOM.get_center()
	if pled == 1 and UGOL.has_point(ogonek):
		return UGOL.get_center()
	return Vector2.ZERO


func _nachat(chto: int) -> void:
	match chto:
		Delo.TYANET:
			teplo = maxf(0.12, teplo - 0.02)
			_razovyj("hlop", -16.0, 0.8)
		Delo.LUZHA:
			luzha_t = 0.0
			_razovyj("iskra", -12.0 if not bylo.has("luzha") else -20.0, 0.55)
			bylo["luzha"] = true
		Delo.NOZHKA:
			_razovyj("tuk", -6.0)
			get_tree().create_timer(0.35).timeout.connect(func() -> void: _razovyj("tuk", -8.0, 1.06))
			if not bylo.has("nozhka"):
				get_tree().create_timer(1.0).timeout.connect(func() -> void: _razovyj("chajnik", -10.0))
			bylo["nozhka"] = true


func _pled_vzletaet() -> void:
	_razovyj("hlop", -3.0)
	hop = 40.0
	perehod = 0.0
	delo = Delo.NET
	bylo["veter_pomog"] = true


func _perehod(dt: float) -> void:
	if perehod < 0.0:
		return
	perehod += dt
	if pled == 0:
		var vz := clampf((perehod - 0.6) / 0.8, 0.0, 1.0)
		fony["fon-veter"].modulate.a = clampf(perehod / 0.3, 0.0, 1.0) * (1.0 - vz)
		fony["fon-kom"].modulate.a = 1.0 - vz
		fony["fon-spinka"].modulate.a = vz
		if perehod > 1.5:
			pled = 1
			perehod = -1.0
	elif pled == 1:
		var vz := clampf(perehod / 1.2, 0.0, 1.0)
		fony["fon-spinka"].modulate.a = 1.0 - vz
		fony["fon-shalash"].modulate.a = vz
		if perehod > 1.3:
			pled = 2
			perehod = -1.0
			delo = Delo.NET


func _teplo(dt: float) -> void:
	if v_shalashe():
		teplo = minf(1.0, teplo + 0.12 * dt)
		vnutri_t += dt
		zakryt = move_toward(zakryt, 1.0, dt / 1.5)
		teplo_pod = move_toward(teplo_pod, 1.0, dt / 2.5)
	elif pod_sidenem() and delo != Delo.IDET:
		if teplo < 0.6:
			teplo = minf(0.6, teplo + 0.03 * dt)   # сухо — понемногу отогревается, иначе замёрзший застрял бы
		vnutri_t = 0.0
		zakryt = move_toward(zakryt, 0.0, dt / 1.5)
		teplo_pod = move_toward(teplo_pod, 0.0, dt / 2.0)
	else:
		teplo = maxf(0.12, teplo - 0.004 * dt)
		vnutri_t = 0.0
		zakryt = move_toward(zakryt, 0.0, dt / 1.5)
		teplo_pod = move_toward(teplo_pod, 0.0, dt / 2.0)
	if v_shalashe() and vnutri_t > 3.0 and not glavnaya:
		glavnaya = true
		_skazat("Бескрайний космос, и я…\nпод стулом.")
	if glavnaya and konec_t < 0.0 and rech_t < 0.0 and v_shalashe():
		if ogonek.distance_to(golova()) < 75.0 and skorost < 80.0:
			blizko += dt
		else:
			blizko = maxf(0.0, blizko - dt * 0.5)
		if blizko > 1.3:
			konec_t = 0.0
			_razovyj("smeh", -5.0)
			delo = Delo.RADUETSYA
			t_delo = 0.0
	if konec_t >= 0.0:
		konec_t += dt
		plotnost = move_toward(plotnost, 0.3, dt * 0.12)
		if konec_t > 2.5:
			nazvanie.modulate.a = move_toward(nazvanie.modulate.a, 0.85, dt * 0.4)


func _verh_y(x: float) -> float:
	# где падающая капля встретит сиденье или плед; INF — долетит до земли
	var luchshee := INF
	var konturs: Array = [SIDENE]
	if pled == 0:
		konturs.append(KONTUR_KOM)
	elif pled == 1:
		konturs.append(KONTUR_SPINKA)
	else:
		konturs.append(KONTUR_SHALASH)
	for k in konturs:
		for i in range((k as Array).size() - 1):
			var a: Array = k[i]
			var b: Array = k[i + 1]
			var xa := float(a[0])
			var xb := float(b[0])
			if x >= minf(xa, xb) and x <= maxf(xa, xb) and xb != xa:
				luchshee = minf(luchshee, lerpf(float(a[1]), float(b[1]), (x - xa) / (xb - xa)))
	return luchshee


func _dozhd(dt: float) -> void:
	var nado := 230.0 * plotnost * dt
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
		var p := Vector2(x, y)
		if p.distance_to(ogonek) < R_SHCHIT:
			iskry.append([p, 0.0, true])
			if vremya - poslednyaya_iskra > 0.12:
				poslednyaya_iskra = vremya
				_razovyj("iskra", -24.0)
			continue
		var verh := _verh_y(x)
		if y >= verh and y < verh + 60.0:
			continue
		var v_foton := p.distance_to(g) < R_GOLOVY + 4.0 or (absf(x - foton_x) < 24.0 and y > g.y + 20.0 and y < POL_Y - 10.0)
		if v_foton and not v_shalashe():
			teplo = maxf(0.12, teplo - 0.0035)
			vzdrog = maxf(vzdrog, 0.35)
			iskry.append([p, 0.0, false])
			if vremya - poslednij_udar > 0.2:
				poslednij_udar = vremya
				_razovyj("udar", -17.0)
			continue
		if y >= float(k[4]):
			continue
		ostalis.append(k)
	kapli = ostalis


func _skazat(t: String) -> void:
	rech = t
	rech_t = 0.0
	pokazano_bukv = 0
	replika.modulate.a = 1.0


func _bormotat(n: int, vysota: float) -> void:
	# «пыхтит», «холодно» — голос без слов, вниз
	for i in n:
		get_tree().create_timer(0.13 * i).timeout.connect(
				func() -> void: _razovyj("golos", -4.0, vysota * (1.0 - 0.08 * i)))


func _rech(dt: float) -> void:
	if rech_t < 0.0:
		replika.modulate.a = move_toward(replika.modulate.a, 0.0, dt * 0.8)
		return
	rech_t += dt
	var pauza := rech.find("\n")
	var bukv := int(rech_t * 16.0)
	if pauza >= 0 and bukv > pauza:
		bukv = pauza + maxi(0, int((rech_t - (pauza + 1) / 16.0 - 0.9) * 16.0))   # пауза перед второй строкой
	bukv = mini(bukv, rech.length())
	var pokaz := rech.substr(0, bukv)
	if pokaz.length() > pokazano_bukv:
		var b := pokaz[pokaz.length() - 1]
		if not b in [" ", "\n", "…", ".", ","]:
			var nota: float = GOLOS_NOTY[b.unicode_at(0) % GOLOS_NOTY.size()]
			_razovyj("golos", -3.0, nota * randf_range(0.98, 1.02))
		pokazano_bukv = pokaz.length()
	replika.text = pokaz
	replika.position = golova() + Vector2(-230.0, -120.0)
	if bukv >= rech.length() and rech_t > rech.length() / 16.0 + 3.5:
		rech_t = -1.0


func _kukla() -> void:
	# бумажная кукла: качается на ходу, сжимается от холода, тянет, подпрыгивает
	var szhat := clampf((0.34 - teplo) / 0.2, 0.0, 1.0) * (1.0 - zakryt)
	if delo == Delo.SIDIT:
		szhat = maxf(szhat, 0.8)
	var idet := delo == Delo.IDET
	var bob := absf(sin(faza)) * 4.0 if idet else 0.0
	kukla.flip_h = vpravo
	kukla.offset = -Vector2(KUKLA_SHIRINA - KUKLA_NOGI.x if vpravo else KUKLA_NOGI.x, KUKLA_NOGI.y)
	kukla.position = Vector2(foton_x + _drozh(), POL_Y - hop - bob)
	var kach := sin(faza) * 0.05 if idet else sin(vremya * 31.0) * vzdrog * 0.04
	kukla.rotation = kach + naklon
	kukla.scale = Vector2(1.0 + 0.06 * szhat, 1.0 - 0.12 * szhat)


func _zvuk() -> void:
	var lin := func(v: float) -> float: return linear_to_db(maxf(v, 0.0005))
	z_pustota.volume_db = lin.call(0.85 - 0.5 * zakryt) - 3.0
	z_snaruzhi.volume_db = lin.call((1.0 - 0.92 * zakryt) * plotnost)
	z_vnutri.volume_db = lin.call(zakryt * plotnost)
	var kholod := clampf(1.0 - teplo, 0.0, 1.0) * (1.0 - zakryt)
	var gul := (0.25 + 0.75 * teplo) * (1.0 + 0.3 * sin(vremya * TAU * 5.5) * kholod)
	z_gul.volume_db = lin.call(gul) - 2.0
	z_terc.volume_db = lin.call(zakryt * clampf((teplo - 0.6) / 0.4, 0.0, 1.0))


# ── рисование ────────────────────────────────────────────────────────────────

func _svet(s: CanvasItem, c: Vector2, r: float, cvet: Color) -> void:
	s.draw_texture_rect(tex_svet, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, cvet)


func _risovat_teplo(s: CanvasItem) -> void:
	# свет Фотона в шалаше: упирается в шерсть и дерево
	var a := teplo_pod * (0.55 + 0.45 * teplo)
	if a > 0.01:
		_svet(s, Vector2(590.0, 560.0), 300.0, Color(1.0, 0.55, 0.22, 0.42 * a))
		s.draw_set_transform(Vector2(585.0, 405.0), 0.0, Vector2(1.2, 0.3))
		_svet(s, Vector2.ZERO, 110.0, Color(1.0, 0.62, 0.28, 0.35 * a))
		s.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_svet(s, Vector2(foton_x, POL_Y + 4.0), 150.0, Color(1.0, 0.6, 0.25, 0.45 * a))
	# лужа: на миг тёплое окно
	if luzha_t >= 0.0:
		var la := sin(clampf(luzha_t / 2.4, 0.0, 1.0) * PI) * 0.9
		s.draw_set_transform(Vector2(910.0, 732.0), 0.0, Vector2(1.0, 0.35))
		_svet(s, Vector2.ZERO, 44.0, Color(1.0, 0.7, 0.35, 0.55 * la))
		s.draw_rect(Rect2(-16, -22, 32, 44), Color(1.0, 0.75, 0.4, 0.5 * la), true)
		s.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _risovat_svet(s: CanvasItem) -> void:
	var g := golova()
	var radost := 0.0
	if delo == Delo.RADUETSYA:
		radost = 0.35 * (0.5 + 0.5 * sin(t_delo * 14.0))
	var sila := 0.35 + 0.65 * teplo + radost
	_svet(s, g, 70.0 + 70.0 * sila, Color(1.0, 0.86, 0.62, 0.5 * sila))
	_svet(s, g, 34.0 + 10.0 * sila, Color(1.0, 0.95, 0.85, 0.6 * sila))
	var nad := _pod_kursorom() != Vector2.ZERO or po_fotonu(ogonek)
	_svet(s, ogonek, 58.0 if nad else 44.0, Color(1.0, 0.86, 0.58, 0.55 if nad else 0.42))
	for i in iskry:
		var v: float = i[1]
		var cv := Color(1.0, 0.8, 0.5, 0.7 * (1.0 - v / 0.35)) if i[2] else Color(0.8, 0.9, 1.0, 0.8 * (1.0 - v / 0.35))
		_svet(s, i[0], 10.0 + v * 30.0, cv)


func _risovat_dozhd(s: CanvasItem) -> void:
	var vx := -380.0 * sila_vetra()
	var kos := Vector2(vx / 1150.0, 1.0)
	for k in kapli:
		var x: float = k[0]
		var y: float = k[1]
		s.draw_line(Vector2(x, y) - kos * float(k[3]), Vector2(x, y), Color(0.86, 0.9, 1.0, 0.62), 1.7, true)


func _risovat_verh(s: CanvasItem) -> void:
	var g := golova()
	var r := R_GOLOVY * (0.85 + 0.15 * teplo) * kukla.scale.y
	s.draw_circle(g, r, Color(0.98, 0.95, 0.88, 0.6 + 0.4 * teplo), true, -1.0, true)
	s.draw_circle(ogonek, 5.0, Color(1.0, 0.96, 0.86, 0.95), true, -1.0, true)
	# звёздочка, нацарапанная на изнанке сиденья — видна только в тёплом свете
	if pled == 2 and teplo_pod > 0.2:
		var c := Color(0.95, 0.85, 0.6, 0.75 * teplo_pod)
		for i in 5:
			var a1 := -PI / 2.0 + i * TAU * 2.0 / 5.0
			var a2 := -PI / 2.0 + (i + 1) * TAU * 2.0 / 5.0
			s.draw_line(ZVEZDOCHKA + Vector2(cos(a1), sin(a1)) * 11.0, ZVEZDOCHKA + Vector2(cos(a2), sin(a2)) * 11.0,
					c, 1.4, true)
	# пузырь-мечта над головой
	if puzyr_t >= 0.0:
		var pa := clampf(puzyr_t / 0.3, 0.0, 1.0) * clampf((3.2 - puzyr_t) / 0.5, 0.0, 1.0)
		var napr := -1.0 if foton_x > W - 260.0 else 1.0
		var c := g + Vector2(110.0 * napr, -150.0)
		for i in 3:
			var t := float(i + 1) / 4.0
			s.draw_circle(g.lerp(c, t * 0.7) + Vector2(0, -10), 4.0 + 3.0 * i, Color(0.9, 0.9, 0.95, 0.75 * pa), true,
					-1.0, true)
		s.draw_circle(c, 108.0, Color(0.93, 0.93, 0.96, 0.85 * pa), true, -1.0, true)
		s.draw_texture_rect(tex_puzyr, Rect2(c - Vector2(105, 105), Vector2(210, 210)), false, Color(1, 1, 1, pa))
