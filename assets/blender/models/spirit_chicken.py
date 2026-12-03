"""Spirit Chicken gaya blok (blocky-creature), proporsi dari Data/Beasts spirit_chicken.visual: badan dari beberapa
blok miring, kepala besar, kaki pendek, mata lebar (Neon), outline tinta pada blok utama. Satu model statis untuk
pameran/ikon; sendi untuk rig dibangun terpisah (docs/art/style.md "Sendi binatang")."""
from studkit.geom import bevel_box, rotate_x, rotate_y, translate

NAME = "spirit_chicken"
KIND = "creature"
LIFT = 1.9  # kaki Beasts berujung di y = -1.9: angkat agar dasar model di z = 0


def rb(x, y, z):
    return (-x, z, y + LIFT)


def tilted(size, bevel, center, rx=0.0, ry=0.0):
    m = bevel_box(size, bevel, (0, 0, 0))
    if rx:
        m = rotate_x(m, rx)
    if ry:
        m = rotate_y(m, ry)
    return translate(m, center)


def build(scene):
    scene.add("body", bevel_box((2.0, 2.3, 1.9), 0.18, rb(0, 0, 0)), "beast_body", outline=True)
    scene.add("breast", tilted((1.6, 1.3, 1.5), 0.14, rb(0, -0.15, -0.95), rx=12), "beast_body", outline=True)
    scene.add("rump", tilted((1.6, 1.3, 1.4), 0.14, rb(0, 0.1, 0.95), rx=-12), "beast_body", outline=True)
    scene.add("head", bevel_box((1.3, 1.3, 1.3), 0.15, rb(0, 1.2, -1.0)), "beast_body", outline=True)
    scene.add("comb", bevel_box((0.3, 0.8, 0.6), 0.05, rb(0, 1.95, -1.0)), "beast_accent")
    scene.add("beak", bevel_box((0.4, 0.6, 0.3), 0.05, rb(0, 1.1, -1.8)), "beast_accent")
    scene.add("wattle", bevel_box((0.35, 0.35, 0.5), 0.05, rb(0, 0.7, -1.5)), "beast_accent")
    for side, sx in (("l", -1), ("r", 1)):
        scene.add(f"eye_{side}", bevel_box((0.25, 0.25, 0.25), 0.04, rb(sx * 0.4, 1.35, -1.5)), "beast_eye")
        scene.add(f"wing_{side}", tilted((0.3, 1.4, 1.0), 0.06, rb(sx * 1.15, 0.1, 0.0), ry=sx * -8),
                  "beast_body", outline=True)
        scene.add(f"wing_tip_{side}", tilted((0.25, 0.9, 0.6), 0.05, rb(sx * 1.2, -0.3, 0.55), ry=sx * -8, rx=20),
                  "beast_dark")
        scene.add(f"leg_{side}", bevel_box((0.3, 0.3, 1.1), 0.05, rb(sx * 0.45, -1.35, 0.0)), "beast_accent",
                  outline=True)
        scene.add(f"foot_{side}", bevel_box((0.5, 0.7, 0.2), 0.04, rb(sx * 0.45, -1.8, -0.2)), "beast_accent")
    # Beasts: rot x -35 (puncak condong ke depan/-z); Rx Roblox = Rx(-theta) Blender di bawah peta (-x, z, y)
    scene.add("tail", tilted((0.6, 0.6, 0.8), 0.06, rb(0, 0.6, 1.2), rx=35), "beast_dark", outline=True)
    scene.add("tail_feather", tilted((0.35, 0.5, 0.7), 0.05, rb(0, 1.0, 1.55), rx=50), "beast_dark")
