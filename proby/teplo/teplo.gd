extends Node2D
## Проба «отдать тепло» (2026-10-09). Одна механика, черновик — проверяем ощущение глагола.
## Мышь — спутник (игрок). Фотон тянется за ним. Зажать кнопку рядом с замёрзшим огоньком —
## тепло по капле перетекает к нему. Фотон остыл — засыпает, согретые возвращают ему тепло. R — сначала.

const CHAS := 1.0 / 60.0

# --- числа механики (крутить здесь) ---
const SKOROST_FOTONA := 1.4      # как охотно Фотон тянется к спутнику (доля пути в секунду)
const DOSYAG := 170.0            # с какого расстояния Фотон достаёт до огонька
const KAPLYA := 0.02             # сколько тепла уносит одна капля
const MEZHDU_KAPLYAMI := 0.11    # с
const POLYOT_KAPLI := 0.7        # с — сколько капля летит
const USILENIE := 2.5            # капля греет попутчика сильнее, чем остужает Фотона: отданное не пропадает
const OZHIL := 0.6               # с этого тепла попутчик оживает
const SON := 0.02                # ниже — Фотон засыпает
const PROBUZHDENIE := 0.35       # столько тепла вернут — и Фотон проснётся
const TLEET := 0.12              # если вернуть некому — Фотон сам дотлевает до этого и просыпается

const TYOPLYJ := Color(1.0, 0.72, 0.38)
const HOLODNYJ := Color(0.45, 0.58, 0.85)   # замёрзший попутчик
const OSTYVSHIJ := Color(0.62, 0.32, 0.42)  # остывший Фотон — тлеющий уголёк, а не льдинка

var teplo := 1.0                 # запас тепла Фотона, 0..1
var foton := Vector2(640, 360)
var spit := false
var sputnik := Vector2(640, 360)
var zhmyot := false
var poputchiki: Array = []       # {poz, dom, teplo, faza, nomer, polon}
var kapli: Array = []            # {ot, k (номер попутчика; -1 = Фотон), t, mnogo, cvet}
var do_kapli := 0.0
var vremya := 0.0
var zvyozdy: Array = []
var svet: Texture2D


func _ready() -> void:
	# мягкое пятно света: радиальный градиент, рисуем его с разным размером и цветом
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 0.45))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	svet = t
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	zanovo()


func zanovo() -> void:
	teplo = 1.0
	foton = Vector2(640, 360)
	sputnik = foton
	spit = false
	kapli.clear()
	poputchiki.clear()
	var mesta := [Vector2(250, 190), Vector2(1030, 170), Vector2(300, 570), Vector2(980, 560)]
	for i in mesta.size():
		poputchiki.append({poz = mesta[i], dom = mesta[i], teplo = 0.08, faza = i * 1.7, nomer = i, polon = false})
	var r := RandomNumberGenerator.new()
	r.seed = 7
	zvyozdy.clear()
	for i in 90:
		zvyozdy.append([Vector2(r.randf() * 1280, r.randf() * 720), r.randf()])


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_R:
		zanovo()


func _process(delta: float) -> void:
	shag(delta, get_global_mouse_position(), Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))


## Один шаг мира. Отдельно от ввода — чтобы снимок мог «играть» сам.
func shag(dt: float, mysh: Vector2, knopka: bool) -> void:
	vremya += dt
	sputnik = sputnik.lerp(mysh, 1.0 - exp(-dt * 18.0))
	zhmyot = knopka

	if not spit:
		# забота: Фотон медленно тянется за спутником, но не наползает на него
		var cel := sputnik
		var k := 1.0 - exp(-dt * SKOROST_FOTONA * (0.5 + teplo * 0.5))
		if foton.distance_to(cel) > 18.0:
			foton = foton.lerp(cel, k)

	# переливание: кнопка зажата, рядом замёрзший (не до конца согретый) огонёк
	var komu := -1
	if knopka and not spit:
		var luchshe := DOSYAG
		for p in poputchiki:
			var d: float = foton.distance_to(p.poz)
			if d < luchshe and not p.polon:
				luchshe = d
				komu = p.nomer
	do_kapli -= dt
	if komu >= 0 and teplo > 0.0 and do_kapli <= 0.0:
		var porciya: float = min(KAPLYA, teplo)
		teplo -= porciya
		kapli.append({ot = foton, k = komu, t = 0.0, mnogo = porciya * USILENIE, cvet = cvet_fotona()})
		do_kapli = MEZHDU_KAPLYAMI

	# остыл — засыпает (не умирает)
	if not spit and teplo <= SON:
		spit = true
	if spit:
		zabota_o_spyashchem(dt)

	# попутчики
	for p in poputchiki:
		p.faza += dt
		var cel: Vector2 = p.dom
		if p.teplo >= OZHIL:
			# оживший тихо держится рядом с Фотоном, каждый на своём месте вокруг
			var ugol: float = p.nomer * TAU / 4.0 + vremya * 0.15
			cel = foton + Vector2.from_angle(ugol) * (55.0 if spit else 95.0)
			cel += Vector2(sin(p.faza * 1.3), cos(p.faza * 0.9)) * 8.0
			p.poz = p.poz.lerp(cel, 1.0 - exp(-dt * 0.9))
		else:
			# замёрзший почти недвижим; чуть тёплый — едва колышется
			p.poz = p.dom + Vector2(0, sin(p.faza * 0.8) * 3.0 * p.teplo)

	# капли летят по дуге и отдают тепло по прилёту
	for i in range(kapli.size() - 1, -1, -1):
		var c: Dictionary = kapli[i]
		c.t += dt / POLYOT_KAPLI
		if c.t >= 1.0:
			if c.k < 0:
				teplo = min(1.0, teplo + c.mnogo)
			else:
				var p: Dictionary = poputchiki[c.k]
				p.teplo = min(1.0, p.teplo + c.mnogo)
				p.polon = p.polon or p.teplo >= 1.0  # согрет до конца — больше не берёт
			kapli.remove_at(i)
	queue_redraw()


## Фотон спит: согретые подлетают и по капле возвращают тепло, оставаясь живыми.
func zabota_o_spyashchem(dt: float) -> void:
	var v_puti := 0.0
	for c in kapli:
		if c.k < 0:
			v_puti += c.mnogo
	if teplo + v_puti < PROBUZHDENIE and do_kapli <= 0.0:
		var dal := false
		for p in poputchiki:
			if p.teplo > OZHIL + 0.05 + KAPLYA * USILENIE and p.poz.distance_to(foton) < 120.0:
				p.teplo -= KAPLYA * USILENIE  # курс тот же, что при отдаче: тепло не множится
				kapli.append({ot = p.poz, k = -1, t = 0.0, mnogo = KAPLYA, cvet = cvet_poputchika(p.teplo)})
				dal = true
		if dal:
			do_kapli = MEZHDU_KAPLYAMI * 1.6
	# сам по себе Фотон чуть тлеет — жив всегда
	if teplo < TLEET:
		teplo += dt * 0.006
	if teplo >= PROBUZHDENIE or (teplo >= TLEET and v_puti == 0.0 and not est_komu_dat()):
		spit = false


func est_komu_dat() -> bool:
	for p in poputchiki:
		if p.teplo > OZHIL + 0.05 + KAPLYA * USILENIE:
			return true
	return false


func cvet_fotona() -> Color:
	return OSTYVSHIJ.lerp(TYOPLYJ, clamp(teplo * 1.3, 0.0, 1.0))


func cvet_poputchika(t: float) -> Color:
	return HOLODNYJ.lerp(TYOPLYJ.lerp(Color(1, 0.9, 0.7), 0.3), clamp(t, 0.0, 1.0))


func pyatno(poz: Vector2, radius: float, cvet: Color) -> void:
	draw_texture_rect(svet, Rect2(poz - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, cvet)


func _draw() -> void:
	# фон — холодная пустота с редкими мерцающими звёздами
	for z in zvyozdy:
		var a: float = 0.08 + 0.12 * z[1] * (0.6 + 0.4 * sin(vremya * 0.7 + z[1] * 20.0))
		draw_rect(Rect2(z[0], Vector2(2, 2)), Color(0.55, 0.65, 0.9, a))

	# попутчики
	for p in poputchiki:
		var t: float = p.teplo
		var c := cvet_poputchika(t)
		var mercanie := 1.0
		if t >= OZHIL:
			mercanie = 0.85 + 0.15 * sin(p.faza * 5.0) * sin(p.faza * 1.7)
		pyatno(p.poz, 22.0 + 70.0 * t, Color(c, (0.12 + 0.35 * t) * mercanie))
		pyatno(p.poz, 9.0 + 6.0 * t, Color(c, (0.35 + 0.65 * t) * mercanie))

	# Фотон: ореол = запас тепла
	var cf := cvet_fotona()
	var dyhanie := 1.0
	if spit:
		dyhanie = 0.75 + 0.25 * sin(vremya * 1.3)
	pyatno(foton, 26.0 + 170.0 * teplo, Color(cf, (0.10 + 0.30 * teplo) * dyhanie))
	pyatno(foton, 30.0 + 40.0 * teplo, Color(cf, (0.20 + 0.40 * teplo) * dyhanie))
	pyatno(foton, 14.0, Color(cf.lerp(Color.WHITE, 0.4 * teplo), (0.45 + 0.55 * teplo) * dyhanie))

	# капли — летят дугой от отдающего к принимающему
	for c in kapli:
		var kuda: Vector2 = foton if c.k < 0 else poputchiki[c.k].poz
		var ot: Vector2 = c.ot
		var sred := (ot + kuda) * 0.5 + (kuda - ot).orthogonal().normalized() * 40.0
		var tt: float = c.t
		var poz := ot.lerp(sred, tt).lerp(sred.lerp(kuda, tt), tt)
		pyatno(poz, 14.0, Color(c.cvet, 0.55))
		pyatno(poz, 4.0, Color(c.cvet.lerp(Color.WHITE, 0.5), 0.9))

	# спутник — курсор игрока: маленький мягкий огонёк; зажат — чуть ярче
	var cs := Color(0.85, 0.9, 1.0)
	pyatno(sputnik, 20.0 if zhmyot else 15.0, Color(cs, 0.35 if zhmyot else 0.22))
	pyatno(sputnik, 4.0, Color(cs, 0.8))
