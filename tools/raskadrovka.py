"""Раскадровка сказки: кадры-диорамы через FLUX.2 (Black Forest Labs).

Справочник по Flux — Art/podmenysh/FLUX.md: правка — что меняется и что остаётся, утвердительно; disable_pup,
чтобы модель не дописывала промпт от себя; width/height = размер кадра.
Каждый прогон пишет новый файл в dizajn/raskadrovka/variants/ и строку в log.jsonl (цена — поле cost, 1 = 1 цент).
Ключ — ~/.config/bfl/api.key (в репозиторий не попадает).

  python tools/raskadrovka.py stul-piksel stul-ris stul-ris-po-kadru   — кадры по именам из KADRY
"""
import base64
import io
import json
import os
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
V = os.path.join(KOREN, "dizajn", "raskadrovka", "variants")
API = "https://api.bfl.ai/v1/"
MODEL = "flux-2-max"
W, H = 1440, 832                      # 480×280 автора ×3, обрезано до кратного 16

STUL_AVTORA = os.path.join(KOREN, "Visual", "scene_chair_480x280_collage)colorver.png")

SCENA_STUL = (
    "A sparse rain of thin white star streaks falls straight down across the night scene, with plenty of "
    "dark empty sky between the streaks. The small red "
    "figure with a fuzzy glowing white head stands on the ground beneath the seat of the huge wooden chair, "
    "sheltered from the falling sparks; his own warm amber glow lights the underside of the seat and the "
    "inner sides of the chair legs, making a small cozy pocket of warm light under the chair, while "
    "everything outside stays cold and blue. Beside him hangs a tiny soft point of pale light — just a dot of "
    "light, no face, no body, not a creature, not a bulb."
)
RISUNOK = (
    "Hand-drawn illustration: pencil and watercolor on rough paper, visible hand-made texture, organic "
    "imperfect lines, muted desaturated palette with a single warm accent, a lot of empty space. Quiet, "
    "melancholic, grown-up, not cute, not glossy, no 3D, no text."
)

KADRY = {
    # кадр автора 2025 года — материал, не каркас (DECISIONS 06.10): берём его стиль, сцену ставим по сказке
    "stul-piksel": {
        "ref": STUL_AVTORA,
        "prompt": SCENA_STUL + " Keep the pixel-art style, the dithering, the limited palette, the chair, "
                  "the horizon and the camera exactly as in the image.",
    },
    "stul-ris": {
        "ref": None,
        "prompt": "Side view of a vast dark night void with a faint misty horizon. A huge ordinary wooden "
                  "kitchen chair stands alone in the emptiness, its seat high above like a roof. " + SCENA_STUL
                  + " " + RISUNOK,
    },
    "stul-ris-po-kadru": {
        "ref": STUL_AVTORA,
        "prompt": "Redraw this scene as a hand-drawn illustration. " + SCENA_STUL + " " + RISUNOK
                  + " Keep the composition, the chair and the camera as in the image.",
    },
}


# ── Серия по сказке (стиль решён автором 11.10: «Б — карандаш»). Образец стиля и героя — 04-dozhd.png.
STIL = os.path.join(KOREN, "dizajn", "raskadrovka", "04-dozhd.png")
KORABLIK = os.path.join(KOREN, "dizajn", "raskadrovka", "variants", "02-korablik--s23--r1--zemlya-tochka.png")
SERIYA = (
    "Same drawing technique as image 1: colored pencil on dark textured paper, soft grainy strokes, deep "
    "night blue-black, muted colors, one warm accent of light, a lot of empty dark space. Quiet, melancholic, "
    "grown-up, not cute, no text. If the hero appears, he is the same as in image 1: a very small figure in a "
    "red coat whose head is a plain round glowing white light with no face at all. If the companion appears, it is the same tiny soft dot "
    "of pale warm light — no face, no body. People are seen from behind or in profile. A new scene with its own "
    "composition, and the chair from image 1 is not in it: "
)
KADRY.update({
    "01-okno": {"refs": [STIL], "prompt": SERIYA +
        "inside a big dim bedroom at night, seen from behind, a small boy in a red knitted sweater sits on a "
        "windowsill with his knees up, looking out of a tall wooden-framed window at a sky full of stars. The "
        "window is the brightest thing in the picture. Behind him, through a half-open door, a thin strip of "
        "warm light from a busy household far away. The boy has no glow; he is an ordinary child."},
    "02-korablik": {"refs": [STIL], "prompt": SERIYA +
        "side view of a small old wooden ship, like a little boat with a tiny cabin and one round window, "
        "floating in empty black space full of stars — there is no water anywhere. It has no rudder and no "
        "sail. On its stern, at the left end of the boat, stands the tiny hero, leaning over the rail and "
        "looking back to the left, at a tiny pale-blue dot of Earth no bigger than a pea, far behind among "
        "the stars."},
    "05-fonar": {"refs": [STIL], "prompt": SERIYA +
        "a tiny round island no bigger than an apple floats in the dark starry void. On it stands one old street "
        "lamp with a wooden ladder leaning on it; an old man in a long coat, in profile, stands on the ladder and "
        "lights the lamp. The tiny hero stands at the foot of the ladder looking up; the companion dot floats "
        "near him. The lamp's warm glow is small against the vast dark. The sky around is clean: no lines, no "
        "streaks, no shooting stars, no wires."},
    "06-ledyanoj-dom": {"refs": [STIL], "prompt": SERIYA +
        "a small island in the dark void with a little house made entirely of pale blue translucent ice; "
        "through its walls you can see a stopped clock and a jug of frozen water, and on a branch by the house "
        "sits a small bird frozen in ice. The tiny hero sits on the ground with his back pressed to the ice "
        "wall, warming it; where his glow touches, the ice turns wet and clear. The companion dot is beside him."},
    "07-zerkalo": {"refs": [STIL], "prompt": SERIYA +
        "in the middle of the empty dark void stands a big plain rectangular mirror in a wooden frame, like a "
        "window frame, standing firmly, with a pitch-black shadow behind it. The tiny hero stands in front of "
        "it, seen from behind. The mirror does not show him: it shows a boy in a red knitted sweater sitting at "
        "a night window looking at stars, and beside that boy hangs a tiny dot of light."},
    "09-okno-vzroslyj": {"refs": [STIL], "prompt": SERIYA +
        "seen from behind, inside a small warm room at night, a grown man in a dark red sweater and a small "
        "child stand together at a wooden-framed window. The child points up at one small warm star among the "
        "others. One wooden chair, one lamp. Calm and tender."},
    "03-ogonyok": {"refs": [STIL, KORABLIK], "prompt": SERIYA.replace("image 1", "image 1") +
        "on the dark wooden deck of the same small ship as in image 2 — with the same little wooden cabin and "
        "its round window right behind him — the tiny hero sits on the floor hugging "
        "his knees. Beside him lies a round flat golden record, softly gleaming. Close to him in the air hangs "
        "the companion dot. Around: deep night and many stars, some red, some white, some blue."},
    "08-zvezda": {"refs": [STIL, KORABLIK], "prompt": SERIYA +
        "inside the cabin of the small ship from image 2, warm and quiet: a round window with stars, a shelf of "
        "books, an old rug by the door. The tiny hero sits by the window; a small bird sits next to him; the "
        "companion dot glows between them. Through the window, far behind, shines one small new warm star. "
        "The corners of the cabin fade into darkness."},
    # Фотон для живой сцены: одна фигура на ровном фоне — вырезается кодом и двигается как бумажная кукла
    "foton-kukla": {"refs": [STIL], "size": (832, 832), "prompt":
        "Draw only the hero from image 1, alone, full figure from head to feet, standing, seen in three-quarter "
        "view from behind and turned slightly to the left, arms down along the body. Same drawing technique: "
        "colored pencil, visible strokes. His red coat reaches below the knees, short dark red legs and small "
        "boots; his head is a plain round glowing white light with no face. He stands in the middle of a plain, "
        "perfectly flat, even dark slate-blue background (#2b303b) with no texture, no ground, no shadow, no "
        "chair, no rain, nothing else. The figure fills three quarters of the height of the picture."},
    # герой заново (12.10, автор: «я свет, я шарик, в этом нет характера»): тот же кадр, другой герой;
    # свет у обоих — вещь в руках, а не голова
    "geroj-a-malchik": {"refs": [STIL], "prompt":
        "Replace the small figure in the red coat with the glowing head by a small boy about eight years old, "
        "the same size and in the same place under the chair: a too-big long red wool coat, a grey knitted hat "
        "pulled low, old grey felt boots. He is seen in three-quarter view from behind, turned to the left, his "
        "face only a soft profile under the hat. With both hands he holds up an old small kerosene lamp with a "
        "glass chimney; its small flame is the warm light that lights the underside of the seat and the ground "
        "under the chair. He is ordinary, a little hunched from the cold. Keep the small dot of pale light "
        "floating near him. Keep the chair, the rain, the drawing technique, the paper texture, the dark sky, "
        "the misty horizon, the ground and the camera exactly as in the image."},
    "geroj-b-zayac": {"refs": [STIL], "prompt":
        "Replace the small figure in the red coat with the glowing head by an old worn-out sewn cloth toy in the "
        "shape of a hare, standing upright, the same size and in the same place under the chair. It is clearly a "
        "homemade rag doll, not an animal: flat faded red flannel body with no fur, no clothes, visible seams, "
        "two darker patches sewn on with big uneven stitches, a little stuffing poking out at one seam, long "
        "limp floppy ears that hang down, no mouth, one black button sewn on for an eye and a stitched black "
        "cross for the other. With both paws it holds an old small kerosene lamp with a glass chimney; "
        "its small flame is the warm light that lights the underside of the seat and the ground under the "
        "chair. Seen in three-quarter view, turned to the left. Keep the small dot of pale light floating near "
        "it. Keep the chair, the rain, the drawing technique, the paper texture, the dark sky, the misty "
        "horizon, the ground and the camera exactly as in the image."},
    # фон живой сцены (шаг 4 плана): тот же кадр, но пустой и холодный — дождь, свет и героя рисует игра
    "fon-dozhd": {"refs": [STIL], "prompt":
        "Remove the small figure in the red coat, his glowing head and all of his glow, the small dot of light, "
        "and every falling rain streak. The underside of the chair seat and the ground beneath the chair are dark "
        "and cold, with no warm light at all. Keep the chair, the drawing technique, the paper texture, the dark "
        "sky, the misty horizon, the ground and the camera exactly as in the image."},
})


def key():
    with open(os.path.expanduser("~/.config/bfl/api.key"), encoding="utf-8") as f:
        return f.read().strip()


def b64(im):
    buf = io.BytesIO()
    im.save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


def ref_image(path):
    """Пиксельный кадр 480×280 → ×3 без сглаживания → обрезка до W×H по центру; большие — как есть."""
    im = Image.open(path).convert("RGB")
    if im.width < 1000:
        im = im.resize((im.width * 3, im.height * 3), Image.NEAREST)
        top = (im.height - H) // 2
        im = im.crop((0, top, W, top + H))
    return im


def post(body, k):
    req = urllib.request.Request(API + MODEL, data=json.dumps(body).encode(), headers={
        "x-key": k, "Content-Type": "application/json", "accept": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        job = json.load(r)
    t0 = time.time()
    while time.time() - t0 < 300:
        time.sleep(1.0)
        req = urllib.request.Request(job["polling_url"], headers={"x-key": k, "accept": "application/json"})
        with urllib.request.urlopen(req, timeout=60) as r:
            res = json.load(r)
        st = res.get("status")
        if st == "Ready":
            with urllib.request.urlopen(res["result"]["sample"], timeout=120) as r:
                return Image.open(io.BytesIO(r.read())).convert("RGB"), job.get("cost")
        if st in ("Request Moderated", "Content Moderated", "Error", "Failed"):
            raise RuntimeError(f"{st}: {json.dumps(res.get('details'), ensure_ascii=False)[:300]}")
    raise TimeoutError("нет ответа за 5 минут")


def kadr(name, k, seed=11):
    spec = KADRY[name]
    w, h = spec.get("size", (W, H))
    body = {"prompt": spec["prompt"], "width": w, "height": h, "seed": seed, "output_format": "png",
            "safety_tolerance": 2, "disable_pup": True}
    refs = spec.get("refs") or ([spec["ref"]] if spec.get("ref") else [])
    for i, r in enumerate(refs):
        body["input_image" if i == 0 else f"input_image_{i + 1}"] = b64(ref_image(r))
    try:
        img, cost = post(body, k)
    except Exception as e:                       # noqa: BLE001
        return f"{name}: ОШИБКА {e}"
    n = 1
    while os.path.exists(os.path.join(V, f"{name}--s{seed}--r{n}.png")):
        n += 1
    dst = os.path.join(V, f"{name}--s{seed}--r{n}.png")
    img.save(dst)
    entry = {"file": os.path.basename(dst), "model": MODEL, "refs": [os.path.basename(r) for r in refs],
             "prompt": spec["prompt"], "seed": seed, "cost_credits": cost,
             "at": time.strftime("%Y-%m-%d %H:%M:%S")}
    with open(os.path.join(V, "log.jsonl"), "a", encoding="utf-8") as f:
        f.write(json.dumps(entry, ensure_ascii=False) + "\n")
    return f"{name}: {dst} cost={cost}"


def main():
    os.makedirs(V, exist_ok=True)
    k = key()
    names = sys.argv[1:]
    with ThreadPoolExecutor(len(names)) as pool:
        for line in pool.map(lambda n: kadr(n, k), names):
            print(line)


if __name__ == "__main__":
    main()
