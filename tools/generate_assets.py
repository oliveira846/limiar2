#!/usr/bin/env python3
"""
Deterministic pixel-art & SFX asset generator for Limiar 2 (640x360).
Art direction: Eastward warm/cold lighting + Signalis clinical dread + Enigma do Medo isometric horror.
"""

import math
import pathlib
import random
import struct
import wave
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"

# Eastward + Signalis + Enigma do Medo palette
PAL = {
    "void": (8, 12, 18, 255),
    "ink": (15, 22, 31, 255),
    "tile_base": (62, 76, 80, 255),
    "tile_light": (78, 94, 96, 255),
    "tile_dark": (45, 57, 62, 255),
    "tile_grout": (26, 34, 40, 255),
    "tile_stain": (52, 46, 44, 255),
    "puddle_deep": (22, 36, 48, 235),
    "puddle_mid": (38, 62, 76, 220),
    "puddle_spec": (122, 168, 178, 220),
    "blood_dark": (72, 22, 24, 240),
    "blood_mid": (108, 32, 34, 230),
    "blood_edge": (48, 18, 20, 190),
    "wall_top": (20, 27, 36, 255),
    "wall_top_hi": (36, 48, 60, 255),
    "plaster_l": (106, 108, 96, 255),
    "plaster_l_hi": (124, 124, 110, 255),
    "plaster_l_sh": (84, 86, 78, 255),
    "plaster_r": (74, 78, 72, 255),
    "plaster_r_sh": (58, 62, 60, 255),
    "wood_l": (96, 72, 52, 255),
    "wood_r": (68, 50, 38, 255),
    "wainscot_l": (44, 70, 76, 255),
    "wainscot_l_hi": (58, 88, 94, 255),
    "wainscot_r": (30, 50, 56, 255),
    "wainscot_r_sh": (22, 36, 42, 255),
    "grime": (28, 30, 28, 170),
    "amber": (242, 182, 109, 255),
    "amber_hi": (255, 224, 158, 255),
    "amber_dark": (176, 112, 56, 255),
    "crimson": (184, 54, 54, 255),
    "crimson_hi": (232, 92, 84, 255),
    "crimson_dark": (102, 28, 30, 255),
    "phosphor": (111, 212, 184, 255),
    "phosphor_hi": (178, 244, 224, 255),
    "phosphor_dark": (46, 108, 96, 255),
    "steel_hi": (144, 156, 162, 255),
    "steel": (98, 110, 118, 255),
    "steel_dark": (54, 64, 72, 255),
    "coat": (52, 68, 72, 255),
    "coat_hi": (76, 98, 100, 255),
    "coat_sh": (30, 42, 46, 255),
    "ochre": (208, 146, 74, 255),
    "ochre_sh": (146, 94, 44, 255),
    "skin": (222, 176, 146, 255),
    "skin_sh": (178, 132, 106, 255),
    "hair": (48, 30, 28, 255),
    "hair_hi": (78, 50, 44, 255),
    "pants": (34, 40, 50, 255),
    "boot": (26, 22, 24, 255),
    "sheet": (166, 170, 162, 255),
    "sheet_sh": (118, 124, 120, 255),
    "shadow": (6, 10, 16, 150),
}


def ensure_dirs():
    for sub in ("tiles", "sprites", "ui", "lights", "audio", "shaders"):
        (ASSETS / sub).mkdir(parents=True, exist_ok=True)


def in_iso_diamond(x: int, y: int, w: int = 48, h: int = 24) -> bool:
    cx = w / 2.0 - 0.5
    cy = h / 2.0 - 0.5
    return abs(x - cx) / (w / 2.0) + abs(y - cy) / (h / 2.0) <= 1.0


def make_base_floor(seed: int) -> Image.Image:
    rng = random.Random(seed)
    img = Image.new("RGBA", (48, 24), (0, 0, 0, 0))
    px = img.load()
    for y in range(24):
        for x in range(48):
            if not in_iso_diamond(x, y):
                continue
            # Sub-tile isometric grout lines (2x2 mini-tiles per isometric tile)
            u = ((x - 23.5) / 24.0 + (y - 11.5) / 12.0) * 0.5
            v = ((y - 11.5) / 12.0 - (x - 23.5) / 24.0) * 0.5
            edge_dist = min(abs(abs(u) - 0.5), abs(abs(v) - 0.5))
            mid_dist = min(abs(u), abs(v))
            if edge_dist < 0.045:
                col = PAL["tile_grout"]
            elif mid_dist < 0.035:
                col = PAL["tile_dark"]
            else:
                checker = ((u > 0) != (v > 0))
                base = PAL["tile_light"] if checker else PAL["tile_base"]
                n = rng.randint(-5, 5)
                # Subtle bevel brighter toward top-left
                bevel = 4 if (y < 11 and x < 26) else (-4 if y > 13 else 0)
                col = (
                    max(12, min(255, base[0] + n + bevel)),
                    max(12, min(255, base[1] + n + bevel)),
                    max(12, min(255, base[2] + n + bevel)),
                    255,
                )
            px[x, y] = col
    return img


def generate_tiles():
    # 1. Clean weathered hospital floor
    floor = make_base_floor(101)
    floor.save(ASSETS / "tiles" / "floor_tile.png")

    # 2. Cracked tile
    cracked = make_base_floor(202)
    d = ImageDraw.Draw(cracked)
    crack_pts = [(16, 11), (21, 12), (24, 10), (29, 13), (33, 12)]
    d.line(crack_pts, fill=PAL["void"], width=1)
    d.line([(21, 12), (20, 16), (23, 18)], fill=PAL["tile_grout"], width=1)
    d.point([(22, 11), (28, 12)], fill=PAL["tile_light"])
    cracked.save(ASSETS / "tiles" / "floor_cracked.png")

    # 3. Water puddle tile
    puddle = make_base_floor(303)
    px = puddle.load()
    for y in range(6, 19):
        for x in range(12, 36):
            if not in_iso_diamond(x, y):
                continue
            dx = (x - 24) / 10.5
            dy = (y - 12.5) / 4.8
            dist = dx * dx + dy * dy + 0.12 * math.sin(x * 0.7) * math.cos(y * 0.9)
            if dist < 0.78:
                px[x, y] = PAL["puddle_deep"] if dist < 0.45 else PAL["puddle_mid"]
            elif dist < 0.92 and y < 12:
                px[x, y] = PAL["puddle_spec"]
    puddle.save(ASSETS / "tiles" / "floor_puddle.png")

    # 4. Dried crimson rust stain tile
    blood = make_base_floor(404)
    px = blood.load()
    for y in range(6, 19):
        for x in range(13, 35):
            if not in_iso_diamond(x, y):
                continue
            dx = (x - 22) / 8.0
            dy = (y - 12) / 3.8
            dist = dx * dx + dy * dy + 0.22 * math.sin(x * 0.9 + y * 0.6)
            if dist < 0.5:
                px[x, y] = PAL["blood_dark"]
            elif dist < 0.85:
                px[x, y] = PAL["blood_mid"]
            elif dist < 1.05:
                px[x, y] = PAL["blood_edge"]
    blood.save(ASSETS / "tiles" / "floor_blood.png")

    # 5. Industrial metal grate
    grate = make_base_floor(505)
    px = grate.load()
    for y in range(5, 19):
        for x in range(12, 36):
            if not in_iso_diamond(x, y):
                continue
            u = ((x - 23.5) / 24.0 + (y - 11.5) / 12.0) * 0.5
            v = ((y - 11.5) / 12.0 - (x - 23.5) / 24.0) * 0.5
            if abs(u) < 0.34 and abs(v) < 0.34:
                if (x + y) % 3 == 0:
                    px[x, y] = PAL["void"]
                else:
                    px[x, y] = PAL["steel_dark"] if (x % 2 == 0) else PAL["steel"]
    grate.save(ASSETS / "tiles" / "floor_grate.png")

    # Helper for isometric wall block (48x68, base diamond bottom sits at y=44..67)
    def build_wall(variant: str = "plain") -> Image.Image:
        rng = random.Random(600 + len(variant) * 37)
        img = Image.new("RGBA", (48, 68), (0, 0, 0, 0))
        px = img.load()
        wall_h = 44

        # Top cap diamond at y=0..23
        for y in range(24):
            for x in range(48):
                if in_iso_diamond(x, y):
                    edge = (
                        not in_iso_diamond(x, y - 1)
                        or not in_iso_diamond(x - 1, y)
                        or not in_iso_diamond(x + 1, y)
                    )
                    if y < 12 and edge:
                        px[x, y] = PAL["wall_top_hi"]
                    elif not in_iso_diamond(x, y + 1):
                        px[x, y] = PAL["steel_dark"]
                    else:
                        n = rng.randint(-2, 2)
                        px[x, y] = (
                            PAL["wall_top"][0] + n,
                            PAL["wall_top"][1] + n,
                            PAL["wall_top"][2] + n,
                            255,
                        )

        # Left face (x = 0..23) and Right face (x = 24..47)
        for x in range(48):
            if x < 24:
                top_y = int(round(12 + x * 0.5))
                is_left = True
            else:
                top_y = int(round(23.5 - (x - 24) * 0.5))
                is_left = False

            for dy in range(wall_h):
                y = top_y + dy
                if y >= 68:
                    continue
                n = rng.randint(-4, 4)
                # Wainscoting architectural layers
                if dy <= 1:
                    base = PAL["plaster_l_hi"] if is_left else PAL["plaster_r"]
                elif dy < 22:
                    base = PAL["plaster_l"] if is_left else PAL["plaster_r"]
                    if (x + dy * 2) % 17 == 0 and dy > 14:
                        base = PAL["plaster_l_sh"] if is_left else PAL["plaster_r_sh"]
                elif dy < 25:
                    base = PAL["wood_l"] if is_left else PAL["wood_r"]
                elif dy < 41:
                    # Clinical tile wainscoting with vertical seams
                    seam = (x % 6 == 0) or (dy % 6 == 0)
                    if is_left:
                        base = PAL["wainscot_r"] if seam else (PAL["wainscot_l_hi"] if dy == 26 else PAL["wainscot_l"])
                    else:
                        base = PAL["wainscot_r_sh"] if seam else PAL["wainscot_r"]
                else:
                    # Baseboard dark trim
                    base = PAL["ink"]

                # Corner crease shading
                if x in (0, 47):
                    base = PAL["ink"]
                elif x in (23, 24):
                    base = tuple(max(8, c - 14) for c in base[:3]) + (255,)

                px[x, y] = (
                    max(6, min(255, base[0] + n)),
                    max(6, min(255, base[1] + n)),
                    max(6, min(255, base[2] + n)),
                    255,
                )

        d = ImageDraw.Draw(img)
        if variant == "lamp":
            # Industrial caged sconce mounted on left-facing wall
            for lx in range(9, 16):
                ly_base = int(round(12 + lx * 0.5)) + 9
                for ly in range(ly_base, ly_base + 8):
                    if 10 <= lx <= 14 and ly_base + 1 <= ly <= ly_base + 6:
                        px[lx, ly] = PAL["amber_hi"] if (lx == 12 and ly <= ly_base + 4) else PAL["amber"]
                    else:
                        px[lx, ly] = PAL["steel_dark"]
        elif variant in ("door_locked", "door_open"):
            # Heavy Setor B blast door recessed on right-facing wall (x=27..44)
            is_open = variant == "door_open"
            for x in range(28, 44):
                top_y = int(round(23.5 - (x - 24) * 0.5))
                for dy in range(7, 43):
                    y = top_y + dy
                    border = x in (28, 29, 42, 43) or dy in (7, 8)
                    if border:
                        px[x, y] = PAL["steel"] if (dy % 4 != 0) else PAL["steel_dark"]
                    elif is_open:
                        # Open dark stairwell with subtle depth bars
                        px[x, y] = PAL["void"] if dy < 38 else PAL["ink"]
                    else:
                        # Closed steel bulkhead with hazard stripe
                        if 33 <= dy <= 36 and ((x + dy) // 2) % 2 == 0:
                            px[x, y] = PAL["amber_dark"]
                        elif 12 <= dy <= 17 and 32 <= x <= 39:
                            # Reinforced slit window
                            px[x, y] = PAL["void"] if (13 <= dy <= 16 and 33 <= x <= 38) else PAL["steel_hi"]
                        else:
                            px[x, y] = PAL["steel_dark"] if (x % 5 == 0) else (44, 54, 62, 255)
            # Status keypad LED beside door
            led_col = PAL["phosphor_hi"] if is_open else PAL["crimson_hi"]
            for lx in (25, 26):
                ly = int(round(23.5 - (lx - 24) * 0.5)) + 20
                px[lx, ly] = led_col
                px[lx, ly + 1] = PAL["phosphor"] if is_open else PAL["crimson"]

        return img

    build_wall("plain").save(ASSETS / "tiles" / "wall_block.png")
    build_wall("lamp").save(ASSETS / "tiles" / "wall_lamp.png")
    build_wall("door_locked").save(ASSETS / "tiles" / "wall_door_locked.png")
    build_wall("door_open").save(ASSETS / "tiles" / "wall_door_open.png")


def generate_props():
    # 1. Hospital Gurney (48x40)
    img = Image.new("RGBA", (48, 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([6, 22, 42, 37], fill=PAL["shadow"])
    # Metal legs
    for lx, ly in [(12, 24), (24, 30), (36, 24), (24, 18)]:
        d.line([(lx, ly), (lx, ly + 6)], fill=PAL["steel_dark"], width=2)
        d.point([(lx, ly + 7)], fill=PAL["ink"])
    # Mattress diamond (isometric)
    pts_top = [(24, 10), (42, 19), (24, 28), (6, 19)]
    d.polygon(pts_top, fill=PAL["sheet"], outline=PAL["ink"])
    d.polygon([(6, 19), (24, 28), (24, 31), (6, 22)], fill=PAL["sheet_sh"], outline=PAL["ink"])
    d.polygon([(42, 19), (24, 28), (24, 31), (42, 22)], fill=PAL["steel"], outline=PAL["ink"])
    # Pillow & faint stain
    d.polygon([(24, 12), (31, 15), (25, 19), (18, 16)], fill=(204, 206, 196, 255), outline=PAL["sheet_sh"])
    d.ellipse([18, 19, 25, 23], fill=(116, 76, 72, 160))
    img.save(ASSETS / "sprites" / "prop_gurney.png")

    # 2. Reception Desk with File #001 (56x44)
    img = Image.new("RGBA", (56, 44), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([6, 24, 50, 41], fill=PAL["shadow"])
    # Desk body (isometric box)
    top = [(28, 10), (49, 20), (28, 31), (7, 20)]
    left = [(7, 20), (28, 31), (28, 39), (7, 28)]
    right = [(49, 20), (28, 31), (28, 39), (49, 28)]
    d.polygon(left, fill=PAL["wood_l"], outline=PAL["ink"])
    d.polygon(right, fill=PAL["wood_r"], outline=PAL["ink"])
    d.polygon(top, fill=(116, 92, 68, 255), outline=PAL["ink"])
    # Scattered manila folder (File #001) + paper
    d.polygon([(22, 17), (31, 15), (34, 20), (25, 22)], fill=PAL["amber"], outline=PAL["amber_dark"])
    d.polygon([(24, 18), (29, 17), (31, 20), (26, 21)], fill=(230, 224, 204, 255))
    # Small desk lamp on corner
    d.rectangle([37, 13, 41, 17], fill=PAL["steel_dark"], outline=PAL["ink"])
    d.rectangle([38, 14, 40, 16], fill=PAL["amber_hi"])
    img.save(ASSETS / "sprites" / "prop_desk.png")

    # 3. Reel-to-Reel Magnetic Tape Cart (40x42) - iconic Limiar lore object!
    img = Image.new("RGBA", (40, 42), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([6, 26, 34, 39], fill=PAL["shadow"])
    # Cart legs & lower shelf
    for lx in (11, 28):
        d.line([(lx, 21), (lx, 34)], fill=PAL["steel_dark"], width=2)
    d.polygon([(20, 23), (32, 29), (20, 35), (8, 29)], fill=PAL["steel_dark"], outline=PAL["ink"])
    # Top shelf
    d.polygon([(20, 15), (32, 21), (20, 27), (8, 21)], fill=PAL["steel"], outline=PAL["ink"])
    # Reel-to-reel deck chassis
    d.rectangle([11, 6, 29, 21], fill=(38, 46, 52, 255), outline=PAL["ink"])
    d.rectangle([12, 7, 28, 12], fill=(56, 66, 74, 255))
    # Twin magnetic reels!
    d.ellipse([13, 8, 19, 14], fill=PAL["steel_hi"], outline=PAL["ink"])
    d.ellipse([21, 8, 27, 14], fill=PAL["steel_hi"], outline=PAL["ink"])
    d.point([(16, 11), (24, 11)], fill=PAL["ink"])
    # Glowing phosphor-cyan VU meter & REC LED
    d.rectangle([14, 16, 23, 18], fill=PAL["phosphor_dark"])
    d.rectangle([15, 16, 20, 18], fill=PAL["phosphor_hi"])
    d.rectangle([25, 16, 27, 18], fill=PAL["crimson_hi"])
    img.save(ASSETS / "sprites" / "prop_tape_cart.png")

    # 4. Medical Cabinet (40x50)
    img = Image.new("RGBA", (40, 50), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([6, 35, 34, 47], fill=PAL["shadow"])
    # Isometric upright cabinet
    top = [(20, 6), (33, 12), (20, 18), (7, 12)]
    left = [(7, 12), (20, 18), (20, 42), (7, 36)]
    right = [(33, 12), (20, 18), (20, 42), (33, 36)]
    d.polygon(left, fill=PAL["wainscot_l"], outline=PAL["ink"])
    d.polygon(right, fill=PAL["wainscot_r"], outline=PAL["ink"])
    d.polygon(top, fill=PAL["steel"], outline=PAL["ink"])
    # Glass door pane + faded red cross
    d.polygon([(9, 15), (18, 20), (18, 30), (9, 25)], fill=(28, 48, 56, 255), outline=PAL["ink"])
    d.line([(13, 20), (13, 25)], fill=PAL["crimson"], width=1)
    d.line([(11, 22), (16, 23)], fill=PAL["crimson"], width=1)
    img.save(ASSETS / "sprites" / "prop_cabinet.png")

    # 5. Archive box / debris (36x28)
    img = Image.new("RGBA", (36, 28), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([6, 15, 30, 26], fill=PAL["shadow"])
    d.polygon([(18, 6), (29, 11), (18, 17), (7, 11)], fill=(136, 112, 82, 255), outline=PAL["ink"])
    d.polygon([(7, 11), (18, 17), (18, 24), (7, 18)], fill=(104, 84, 62, 255), outline=PAL["ink"])
    d.polygon([(29, 11), (18, 17), (18, 24), (29, 18)], fill=(78, 62, 46, 255), outline=PAL["ink"])
    d.line([(13, 9), (23, 14)], fill=PAL["ink"], width=1)
    img.save(ASSETS / "sprites" / "prop_debris.png")

    # 6. Pickups
    # Ammo box (20x16)
    ammo = Image.new("RGBA", (20, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(ammo)
    d.ellipse([2, 9, 18, 15], fill=PAL["shadow"])
    d.rectangle([4, 4, 15, 12], fill=(78, 92, 66, 255), outline=PAL["ink"])
    d.rectangle([5, 5, 14, 7], fill=PAL["amber"])
    d.rectangle([6, 8, 13, 10], fill=(48, 58, 42, 255))
    ammo.save(ASSETS / "sprites" / "pickup_ammo.png")

    # Medkit (20x18)
    med = Image.new("RGBA", (20, 18), (0, 0, 0, 0))
    d = ImageDraw.Draw(med)
    d.ellipse([2, 11, 18, 17], fill=PAL["shadow"])
    d.rectangle([4, 4, 15, 14], fill=(196, 200, 192, 255), outline=PAL["ink"])
    d.rectangle([8, 6, 11, 12], fill=PAL["crimson_hi"])
    d.rectangle([6, 8, 13, 10], fill=PAL["crimson_hi"])
    med.save(ASSETS / "sprites" / "pickup_medkit.png")

    # Keycard (18x16)
    key = Image.new("RGBA", (18, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(key)
    d.ellipse([2, 9, 16, 15], fill=PAL["shadow"])
    d.rectangle([4, 5, 14, 12], fill=PAL["phosphor_hi"], outline=PAL["ink"])
    d.rectangle([5, 6, 13, 8], fill=PAL["phosphor_dark"])
    d.rectangle([6, 9, 10, 11], fill=PAL["amber_hi"])
    key.save(ASSETS / "sprites" / "pickup_keycard.png")


def draw_miriam_frame(facing: int, state: int) -> Image.Image:
    """
    facing: 0=SE (front-right), 1=SW (front-left), 2=NW (back-left), 3=NE (back-right)
    state: 0=Idle, 1=WalkA, 2=WalkB, 3=Aim
    Canvas: 32x40, feet anchored around (16, 36).
    """
    img = Image.new("RGBA", (32, 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Soft isometric ground contact shadow
    d.ellipse([9, 32, 23, 38], fill=PAL["shadow"])

    bob = -1 if state in (1, 2) else 0
    step = 2 if state == 1 else (-2 if state == 2 else 0)
    is_front = facing in (0, 1)
    face_right = facing in (0, 3)
    dir_x = 1 if face_right else -1

    # Striding legs / boots
    l_x = 12 + (-1 if step > 0 else (1 if step < 0 else 0))
    r_x = 17 + (1 if step > 0 else (-1 if step < 0 else 0))
    l_y = 33 + (1 if step > 0 else 0)
    r_y = 33 + (1 if step < 0 else 0)
    d.rectangle([l_x, 27 + bob, l_x + 2, l_y], fill=PAL["pants"], outline=PAL["ink"])
    d.rectangle([r_x, 27 + bob, r_x + 2, r_y], fill=PAL["pants"], outline=PAL["ink"])
    d.rectangle([l_x - 1, l_y, l_x + 3, l_y + 2], fill=PAL["boot"])
    d.rectangle([r_x - 1, r_y, r_x + 3, r_y + 2], fill=PAL["boot"])

    # Eastward-style flared dark teal-olive survival trench coat
    coat_poly = [
        (11, 16 + bob),
        (20, 16 + bob),
        (23, 29 + bob),
        (19, 30 + bob),
        (12, 30 + bob),
        (8, 29 + bob),
    ]
    d.polygon(coat_poly, fill=PAL["coat"], outline=PAL["ink"])
    # Coat fold shading + crisp directional rim
    if face_right:
        d.polygon([(11, 17 + bob), (15, 17 + bob), (14, 29 + bob), (9, 28 + bob)], fill=PAL["coat_sh"])
        d.polygon([(17, 17 + bob), (20, 17 + bob), (22, 28 + bob), (18, 29 + bob)], fill=PAL["coat_hi"])
        d.line([(16, 19 + bob), (16, 29 + bob)], fill=PAL["ink"])
    else:
        d.polygon([(16, 17 + bob), (20, 17 + bob), (22, 28 + bob), (17, 29 + bob)], fill=PAL["coat_sh"])
        d.polygon([(11, 17 + bob), (14, 17 + bob), (13, 29 + bob), (9, 28 + bob)], fill=PAL["coat_hi"])
        d.line([(15, 19 + bob), (15, 29 + bob)], fill=PAL["ink"])

    # Warm ochre scarf/collar + audio-recorder field satchel (Eastward warm accent!)
    d.polygon([(11, 15 + bob), (20, 15 + bob), (21, 19 + bob), (10, 19 + bob)], fill=PAL["ochre"], outline=PAL["ink"])
    d.line([(12, 16 + bob), (19, 16 + bob)], fill=PAL["amber_hi"])
    if face_right:
        d.line([(12, 19 + bob), (19, 26 + bob)], fill=PAL["ochre_sh"], width=2)
        d.rectangle([8, 23 + bob, 12, 28 + bob], fill=PAL["ochre_sh"], outline=PAL["ink"])
        d.point([(10, 25 + bob)], fill=PAL["amber"])
    else:
        d.line([(19, 19 + bob), (12, 26 + bob)], fill=PAL["ochre_sh"], width=2)
        d.rectangle([19, 23 + bob, 23, 28 + bob], fill=PAL["ochre_sh"], outline=PAL["ink"])
        d.point([(21, 25 + bob)], fill=PAL["amber"])

    # Rounded head + layered shoulder-length chestnut bob hair
    d.ellipse([10, 5 + bob, 21, 16 + bob], fill=PAL["hair"], outline=PAL["ink"])
    # Back hair volume flaring slightly near jawline
    d.rectangle([10, 11 + bob, 12, 16 + bob], fill=PAL["hair"], outline=PAL["ink"])
    d.rectangle([19, 11 + bob, 21, 16 + bob], fill=PAL["hair"], outline=PAL["ink"])
    d.arc([12, 6 + bob, 19, 11 + bob], 200, 340, fill=PAL["hair_hi"])

    if is_front:
        # Tapered oval pixel face (no square block!)
        fx = 13 if face_right else 12
        d.polygon(
            [
                (fx + 1, 9 + bob),
                (fx + 5, 9 + bob),
                (fx + 6, 12 + bob),
                (fx + 5, 15 + bob),
                (fx + 2, 15 + bob),
                (fx, 12 + bob),
            ],
            fill=PAL["skin"],
        )
        # Soft chin shadow
        d.line([(fx + 2, 15 + bob), (fx + 5, 15 + bob)], fill=PAL["skin_sh"])
        # Expressive dark pixel eyes + bangs framing forehead
        ex1 = fx + 1 if face_right else fx + 1
        ex2 = fx + 4 if face_right else fx + 4
        d.point([(ex1, 12 + bob), (ex2, 12 + bob)], fill=PAL["void"])
        # Swept bangs over top of face
        if face_right:
            d.polygon([(11, 7 + bob), (17, 7 + bob), (15, 10 + bob), (11, 11 + bob)], fill=PAL["hair"])
        else:
            d.polygon([(14, 7 + bob), (20, 7 + bob), (20, 11 + bob), (16, 10 + bob)], fill=PAL["hair"])
    else:
        # Back of bob haircut with warm rim highlight
        d.ellipse([11, 6 + bob, 20, 15 + bob], fill=PAL["hair"])
        d.line([(12, 8 + bob), (18, 8 + bob)], fill=PAL["hair_hi"])
        d.line([(12, 14 + bob), (19, 14 + bob)], fill=PAL["ink"])

    # Arms / Flashlight / Aiming Voss-9 Pistol
    if state == 3:
        ax = 16 + dir_x * 4
        ay = 19 + bob + (1 if is_front else -1)
        d.line([(16, 19 + bob), (ax + dir_x * 4, ay)], fill=PAL["coat_hi"], width=3)
        d.point([(ax + dir_x * 3, ay)], fill=PAL["skin"])
        px0 = min(ax + dir_x * 3, ax + dir_x * 8)
        px1 = max(ax + dir_x * 3, ax + dir_x * 8)
        d.rectangle([px0, ay - 2, px1, ay], fill=PAL["steel_hi"], outline=PAL["ink"])
        d.point([(ax + dir_x * 8, ay - 1)], fill=PAL["phosphor_hi"])
        d.point([(ax + dir_x * 5, ay + 1)], fill=PAL["amber_hi"])
    else:
        arm_off = 1 if state == 1 else (-1 if state == 2 else 0)
        hx = 21 if face_right else 10
        d.rectangle([hx - 1, 18 + bob + arm_off, hx + 1, 24 + bob + arm_off], fill=PAL["coat_hi"], outline=PAL["ink"])
        d.point([(hx, 25 + bob + arm_off)], fill=PAL["skin"])
        d.rectangle([hx + dir_x - (0 if face_right else 1), 24 + bob + arm_off, hx + dir_x + (1 if face_right else 0), 25 + bob + arm_off], fill=PAL["amber_hi"])

    return img


def draw_eco_frame(facing: int, state: int) -> Image.Image:
    """
    'Eco da Ala Leste' — eerie hunched survival horror silhouette entity with faint pale rim.
    Canvas: 32x44.
    """
    img = Image.new("RGBA", (32, 44), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    d.ellipse([7, 36, 25, 42], fill=(4, 8, 12, 195))
    jitter = 1 if state == 1 else (-1 if state == 2 else 0)
    lunge = 2 if state == 2 else 0
    face_right = facing in (0, 3)
    dx = 1 if face_right else -1

    # Spindly unsettling limbs
    d.line([(13, 28), (10 + jitter, 39)], fill=(32, 40, 46, 255), width=2)
    d.line([(19, 28), (22 - jitter, 39)], fill=(24, 30, 36, 255), width=2)

    # Tattered clinical shroud torso (hunched forward, sickly pale rim for readability in darkness)
    d.polygon(
        [
            (9 + dx, 14),
            (22 + dx, 13),
            (25, 31),
            (20, 29),
            (16, 33),
            (11, 29),
            (7, 31),
        ],
        fill=(32, 42, 48, 255),
        outline=PAL["void"],
    )
    # Pale sickly edge highlights & ragged hospital strips
    d.line([(11 + dx, 15), (20 + dx, 14)], fill=(86, 102, 106, 255))
    d.line([(13 + dx, 17), (11, 28)], fill=(64, 78, 84, 255))
    d.line([(18 + dx, 17), (21, 28)], fill=(54, 68, 74, 255))

    # Elongated reaching claws
    arm_y = 20 - lunge
    d.line([(15 + dx * 3, 18), (16 + dx * (9 + lunge), arm_y + 6)], fill=(68, 82, 86, 255), width=2)
    d.line([(15 - dx * 2, 19), (15 + dx * (6 + lunge), arm_y + 9)], fill=(42, 52, 58, 255), width=2)

    # Tilted head with eerie static/crimson fissure
    hx = 15 + dx * 2
    d.ellipse([hx - 4, 6 + abs(jitter), hx + 4, 15 + abs(jitter)], fill=(34, 44, 50, 255), outline=PAL["void"])
    d.arc([hx - 4, 6 + abs(jitter), hx + 4, 14 + abs(jitter)], 200, 340, fill=(92, 110, 112, 255))
    if facing in (0, 1):
        d.line([(hx - 2 + dx, 10 + abs(jitter)), (hx + 2 + dx, 10 + abs(jitter))], fill=PAL["crimson_hi"], width=1)
        d.point([(hx + dx, 11 + abs(jitter))], fill=PAL["phosphor_hi"])
    else:
        d.point([(hx - dx, 9 + abs(jitter))], fill=(76, 92, 96, 255))

    return img


def generate_characters():
    # Miriam 4 cols (states) x 4 rows (facings) = 128x160
    miriam_sheet = Image.new("RGBA", (32 * 4, 40 * 4), (0, 0, 0, 0))
    for row in range(4):
        for col in range(4):
            frame = draw_miriam_frame(row, col)
            miriam_sheet.paste(frame, (col * 32, row * 40))
    miriam_sheet.save(ASSETS / "sprites" / "miriam_sheet.png")

    # Eco 3 cols (states) x 4 rows (facings) = 96x176
    eco_sheet = Image.new("RGBA", (32 * 3, 44 * 4), (0, 0, 0, 0))
    for row in range(4):
        for col in range(3):
            frame = draw_eco_frame(row, col)
            eco_sheet.paste(frame, (col * 32, row * 44))
    eco_sheet.save(ASSETS / "sprites" / "eco_sheet.png")


def generate_ui_icons():
    # 1. Pistola 9mm "Voss-9" (2x1 -> 64x32)
    pistol = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(pistol)
    # Slide
    d.rectangle([10, 7, 54, 15], fill=PAL["steel"], outline=PAL["ink"])
    d.rectangle([12, 8, 52, 10], fill=PAL["steel_hi"])
    for sx in range(15, 25, 2):
        d.line([(sx, 9), (sx, 14)], fill=PAL["steel_dark"])
    # Sights & muzzle
    d.rectangle([52, 6, 54, 7], fill=PAL["phosphor_hi"])
    d.rectangle([11, 6, 13, 7], fill=PAL["steel_hi"])
    # Lower frame & trigger guard
    d.rectangle([14, 15, 48, 19], fill=PAL["steel_dark"], outline=PAL["ink"])
    d.rectangle([24, 19, 34, 24], outline=PAL["steel"])
    d.line([(29, 19), (28, 22)], fill=PAL["amber"])
    # Ergonomic grip
    d.polygon([(14, 18), (24, 18), (21, 29), (11, 29)], fill=PAL["wood_l"], outline=PAL["ink"])
    d.polygon([(14, 20), (21, 20), (19, 27), (13, 27)], fill=PAL["wood_r"])
    pistol.save(ASSETS / "ui" / "icon_pistol_2x1.png")

    # 2. Munição 9mm (1x1 -> 32x32)
    ammo = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(ammo)
    d.rectangle([5, 6, 26, 26], fill=(64, 78, 58, 255), outline=PAL["ink"])
    d.rectangle([6, 7, 25, 13], fill=PAL["amber_dark"])
    d.rectangle([7, 8, 24, 10], fill=PAL["amber"])
    # 3 visible brass cartridges along bottom-right
    for bx in (9, 14, 19):
        d.rectangle([bx, 16, bx + 3, 23], fill=PAL["amber_hi"], outline=PAL["ink"])
        d.rectangle([bx + 1, 14, bx + 2, 16], fill=PAL["amber_dark"])
    ammo.save(ASSETS / "ui" / "icon_ammo_1x1.png")

    # 3. Kit Médico (1x2 -> 32x64)
    med = Image.new("RGBA", (32, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(med)
    # Handle
    d.rectangle([10, 5, 22, 11], outline=PAL["steel_hi"], width=2)
    # Vertical clinical case
    d.rectangle([5, 11, 26, 58], fill=(192, 196, 188, 255), outline=PAL["ink"])
    d.rectangle([6, 12, 25, 16], fill=(224, 226, 218, 255))
    d.rectangle([6, 53, 25, 57], fill=PAL["steel"])
    # Latches
    d.rectangle([4, 20, 6, 25], fill=PAL["steel_dark"])
    d.rectangle([25, 20, 27, 25], fill=PAL["steel_dark"])
    d.rectangle([4, 42, 6, 47], fill=PAL["steel_dark"])
    d.rectangle([25, 42, 27, 47], fill=PAL["steel_dark"])
    # Crimson medical cross
    d.rectangle([13, 25, 18, 43], fill=PAL["crimson_hi"], outline=PAL["crimson_dark"])
    d.rectangle([9, 31, 22, 37], fill=PAL["crimson_hi"], outline=PAL["crimson_dark"])
    d.rectangle([14, 26, 17, 42], fill=PAL["crimson_hi"])
    med.save(ASSETS / "ui" / "icon_medkit_1x2.png")

    # 4. Lanterna Tática (2x1 -> 64x32)
    flash = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(flash)
    # Cylindrical body
    d.rectangle([8, 11, 44, 21], fill=PAL["steel_dark"], outline=PAL["ink"])
    d.rectangle([10, 12, 42, 14], fill=PAL["steel"])
    for gx in range(14, 34, 3):
        d.line([(gx, 14), (gx, 19)], fill=PAL["ink"])
    # Switch button
    d.rectangle([36, 9, 41, 11], fill=PAL["crimson"])
    # Flared reflector bezel & warm lens
    d.polygon([(44, 10), (54, 7), (54, 25), (44, 22)], fill=PAL["steel"], outline=PAL["ink"])
    d.rectangle([53, 8, 57, 24], fill=PAL["amber_hi"], outline=PAL["amber_dark"])
    flash.save(ASSETS / "ui" / "icon_flashlight_2x1.png")

    # 5. Fita Magnética #01 — Voz de Elisa (1x1 -> 32x32)
    tape = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(tape)
    d.rectangle([4, 7, 27, 25], fill=(32, 38, 44, 255), outline=PAL["ink"])
    d.rectangle([6, 9, 25, 14], fill=PAL["phosphor"])
    d.rectangle([7, 10, 20, 12], fill=PAL["phosphor_hi"])
    # Tape window & twin spools
    d.rectangle([7, 15, 24, 21], fill=PAL["void"], outline=PAL["steel_dark"])
    d.ellipse([9, 16, 13, 20], fill=PAL["steel_hi"])
    d.ellipse([18, 16, 22, 20], fill=PAL["steel_hi"])
    d.rectangle([9, 23, 22, 25], fill=PAL["steel_dark"])
    tape.save(ASSETS / "ui" / "icon_tape_1x1.png")

    # 6. Cartão Setor B (1x1 -> 32x32)
    card = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    d.rectangle([4, 7, 27, 24], fill=(198, 214, 212, 255), outline=PAL["ink"])
    d.rectangle([5, 8, 26, 12], fill=PAL["phosphor_dark"])
    d.rectangle([7, 14, 13, 21], fill=PAL["amber"], outline=PAL["amber_dark"])
    for ly in (15, 17, 19, 21):
        d.line([(16, ly), (24, ly)], fill=PAL["ink"])
    card.save(ASSETS / "ui" / "icon_keycard_1x1.png")

    # 7. App / Favicon Icon (64x64)
    icon = Image.new("RGBA", (64, 64), PAL["void"])
    d = ImageDraw.Draw(icon)
    d.rectangle([2, 2, 61, 61], outline=PAL["phosphor_dark"], width=2)
    # Atmospheric tape waveform + flashlight diamond emblem
    d.polygon([(32, 10), (54, 32), (32, 54), (10, 32)], fill=(18, 30, 40, 255), outline=PAL["phosphor"])
    d.line([(14, 32), (24, 32), (28, 20), (33, 44), (37, 26), (41, 32), (50, 32)], fill=PAL["amber_hi"], width=2)
    icon.save(ASSETS / "ui" / "icon_app.png")


def generate_lights():
    # 1. Soft radial light (256x256)
    size = 256
    rad = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = rad.load()
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            dist = math.hypot(x - c, y - c) / c
            if dist < 1.0:
                v = (1.0 - dist) ** 2.1
                a = int(max(0, min(255, v * 255)))
                px[x, y] = (255, 255, 255, a)
    rad.save(ASSETS / "lights" / "light_radial.png")

    # 2. Directional flashlight cone pointing +X, origin centered at (32, 128) in 320x256
    w, h = 320, 256
    cone = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = cone.load()
    ox, oy = 32.0, h / 2.0
    max_len = w - ox - 8.0
    half_angle = math.radians(24.0)
    for y in range(h):
        for x in range(w):
            dx = x - ox
            dy = y - oy
            dist = math.hypot(dx, dy)
            if dx < -10 or dist > max_len:
                continue
            # Small soft lamp origin halo around player's hand
            halo = max(0.0, 1.0 - dist / 46.0) ** 2.2 * 0.45
            beam = 0.0
            if dx > 0:
                ang = abs(math.atan2(dy, dx))
                if ang < half_angle:
                    ang_fall = math.cos((ang / half_angle) * (math.pi * 0.5)) ** 1.65
                    # Bright inner core + softer outer beam
                    core = math.cos(min(1.0, ang / (half_angle * 0.52)) * (math.pi * 0.5)) ** 2.0
                    dist_fall = (1.0 - dist / max_len) ** 1.45
                    beam = (ang_fall * 0.65 + core * 0.45) * dist_fall
            val = min(1.0, max(halo, beam))
            if val > 0.002:
                a = int(val * 255)
                px[x, y] = (255, 255, 255, a)
    cone.save(ASSETS / "lights" / "light_cone.png")


def write_wav(path: pathlib.Path, samples: list[float], rate: int = 22050):
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        frames = bytearray()
        for s in samples:
            clamped = max(-0.98, min(0.98, s))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(bytes(frames))


def generate_audio():
    rate = 22050
    rng = random.Random(1998)

    def env_exp(t: float, decay: float) -> float:
        return math.exp(-t * decay)

    # Footsteps (damp boot on hospital tile)
    for idx, pitch in enumerate((115.0, 98.0), start=1):
        dur = 0.09
        n = int(rate * dur)
        buf = []
        for i in range(n):
            t = i / rate
            thud = math.sin(2 * math.pi * pitch * t) * env_exp(t, 45.0)
            grit = (rng.uniform(-1, 1) * 0.35) * env_exp(t, 65.0)
            buf.append((thud * 0.55 + grit) * 0.45)
        write_wav(ASSETS / "audio" / f"step_{idx}.wav", buf, rate)

    # Cadenced aim lock subtle crisp click
    dur = 0.075
    buf = []
    for i in range(int(rate * dur)):
        t = i / rate
        s = (
            math.sin(2 * math.pi * 1320.0 * t) * 0.35
            + math.sin(2 * math.pi * 1980.0 * t) * 0.22
        ) * env_exp(t, 52.0)
        buf.append(s * 0.5)
    write_wav(ASSETS / "audio" / "aim_lock.wav", buf, rate)

    # 9mm Gunshot (standard & critical cadenced)
    for name, boost, tail in (("gunshot.wav", 1.0, 14.0), ("gunshot_crit.wav", 1.15, 11.0)):
        dur = 0.34
        buf = []
        lp = 0.0
        for i in range(int(rate * dur)):
            t = i / rate
            noise = rng.uniform(-1.0, 1.0)
            lp = lp * 0.72 + noise * 0.28
            crack = noise * env_exp(t, 55.0) * 0.9
            body = math.sin(2 * math.pi * (140.0 * env_exp(t, 18.0) + 42.0) * t) * env_exp(t, 22.0) * 0.8
            reverb = lp * env_exp(t, tail) * 0.42
            buf.append((crack + body + reverb) * 0.62 * boost)
        write_wav(ASSETS / "audio" / name, buf, rate)

    # Dry fire click
    buf = []
    for i in range(int(rate * 0.06)):
        t = i / rate
        s = (rng.uniform(-1, 1) * 0.4 + math.sin(2 * math.pi * 2100 * t) * 0.5) * env_exp(t, 85.0)
        buf.append(s * 0.45)
    write_wav(ASSETS / "audio" / "dry_fire.wav", buf, rate)

    # Reload (mag click + slide rack)
    dur = 0.45
    buf = []
    for i in range(int(rate * dur)):
        t = i / rate
        s = 0.0
        if t < 0.08:
            s += (rng.uniform(-1, 1) * 0.4 + math.sin(2 * math.pi * 920 * t) * 0.4) * env_exp(t, 60.0)
        if 0.22 <= t <= 0.36:
            dt = t - 0.22
            s += (rng.uniform(-1, 1) * 0.35 + math.sin(2 * math.pi * (680 + dt * 2400) * dt) * 0.45) * env_exp(dt, 28.0)
        buf.append(s * 0.5)
    write_wav(ASSETS / "audio" / "reload.wav", buf, rate)

    # UI clicks (Signalis tactile clicks)
    ui_specs = {
        "ui_move.wav": (740.0, 75.0, 0.04, 0.28),
        "ui_rotate.wav": (980.0, 58.0, 0.06, 0.35),
        "ui_confirm.wav": (620.0, 38.0, 0.09, 0.38),
        "ui_error.wav": (190.0, 26.0, 0.14, 0.45),
    }
    for fname, freq, dec, dur, vol in ((k, *v) for k, v in ui_specs.items()):
        buf = []
        for i in range(int(rate * dur)):
            t = i / rate
            s = (math.sin(2 * math.pi * freq * t) + 0.3 * math.sin(2 * math.pi * freq * 1.5 * t)) * env_exp(t, dec)
            buf.append(s * vol)
        write_wav(ASSETS / "audio" / fname, buf, rate)

    # Tape static hum cue
    dur = 0.55
    buf = []
    lp = 0.0
    for i in range(int(rate * dur)):
        t = i / rate
        env = min(1.0, t / 0.06) * env_exp(max(0.0, t - 0.15), 5.0)
        lp = lp * 0.85 + rng.uniform(-1, 1) * 0.15
        hum = math.sin(2 * math.pi * 60.0 * t) * 0.25 + math.sin(2 * math.pi * 180.0 * t) * 0.12
        crackle = (rng.uniform(-1, 1) * 0.55) if rng.random() < 0.04 else 0.0
        buf.append((lp * 0.45 + hum + crackle) * env * 0.55)
    write_wav(ASSETS / "audio" / "tape_static.wav", buf, rate)

    # Enemy hit / alert / player hurt / door unlock
    dur = 0.24
    buf = [
        (math.sin(2 * math.pi * (165 - 320 * (i / rate)) * (i / rate)) * 0.6 + rng.uniform(-1, 1) * 0.4)
        * env_exp(i / rate, 18.0) * 0.55
        for i in range(int(rate * dur))
    ]
    write_wav(ASSETS / "audio" / "eco_hit.wav", buf, rate)

    dur = 0.48
    buf = [
        (math.sin(2 * math.pi * (92 + 18 * math.sin(28 * i / rate)) * (i / rate)) * 0.55 + rng.uniform(-1, 1) * 0.22)
        * min(1.0, (i / rate) / 0.05) * env_exp(i / rate, 4.5) * 0.55
        for i in range(int(rate * dur))
    ]
    write_wav(ASSETS / "audio" / "eco_alert.wav", buf, rate)

    dur = 0.30
    buf = [
        (math.sin(2 * math.pi * 78.0 * (i / rate)) * 0.75 + rng.uniform(-1, 1) * 0.35)
        * env_exp(i / rate, 12.0) * 0.62
        for i in range(int(rate * dur))
    ]
    write_wav(ASSETS / "audio" / "player_hurt.wav", buf, rate)

    dur = 0.42
    buf = []
    for i in range(int(rate * dur)):
        t = i / rate
        f = 520.0 if t < 0.16 else 780.0
        s = math.sin(2 * math.pi * f * t) * env_exp(t % 0.16 if t < 0.16 else t - 0.16, 14.0)
        buf.append(s * 0.45)
    write_wav(ASSETS / "audio" / "door_unlock.wav", buf, rate)


def main():
    ensure_dirs()
    generate_tiles()
    generate_props()
    generate_characters()
    generate_ui_icons()
    generate_lights()
    generate_audio()
    print("Generated all Limiar 2 pixel-art, lighting, and SFX assets successfully.")


if __name__ == "__main__":
    main()
