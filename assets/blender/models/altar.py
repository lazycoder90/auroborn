"""Altar tetas gaya stud, dari Data/Props.Altar: undakan, blok altar dengan stud, 3 pilar marmer bertopi emas,
mangkuk emas, permata Neon miring. RuneRing (silinder Neon tembus 50%) dilewati: studkit belum punya transparansi.
Koordinat Props (x kanan, y atas, z depan negatif) -> Blender (-x, z, y); satuan stud; pivot tengah dasar."""
from studkit.geom import bevel_box, rotate_x, rotate_z, translate

NAME = "altar"
KIND = "prop_medium"


def rb(x, y, z):
    """Pusat part dari offset Roblox ke Blender."""
    return (-x, z, y)


def build(scene):
    scene.add("step", bevel_box((8.4, 8.4, 0.6), 0.1, rb(0, 0.3, 0)), "island_rim")
    scene.add("altar", bevel_box((6, 6, 3), 0.2, rb(0, 1.5, 0)), "stone_altar", studs=True)
    for i, (x, z) in enumerate(((-2.4, -2.4), (2.4, -2.4), (0, 2.6))):
        scene.add(f"pillar_{i}", bevel_box((0.8, 0.8, 4.6), 0.08, rb(x, 5.3, z)), "marble")
        scene.add(f"cap_{i}", bevel_box((1.2, 1.2, 0.3), 0.06, rb(x, 7.75, z)), "gold")
    scene.add("bowl", bevel_box((3.2, 3.2, 0.6), 0.15, rb(0, 3.3, 0)), "gold")  # silinder di Props; blok bevel di sini
    gem = translate(rotate_z(rotate_x(bevel_box((1.8, 1.8, 1.8), 0.1), 45), 45), rb(0, 4.9, 0))  # Props rot {45,45,0}
    scene.add("gem", gem, "altar_gem")
