"""Asset generator for 'Ashen Vigil'.

Usage:  python tools/gen_assets.py <polyhaven_download_dir>
        python tools/gen_assets.py music|bow|bloater|king ...   (only those parts)

* Converts CC0 Poly Haven diffuse maps into small, palette-reduced retro textures.
* Procedurally draws all sprites (enemies, weapons, pickups, effects) - original designs.
* Synthesises the sound effects.
"""
import math
import os
import random
import sys
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

from monsters import Pen, dir_sheet

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TEX = os.path.join(ROOT, "assets", "textures")
SPR = os.path.join(ROOT, "assets", "sprites")
SND = os.path.join(ROOT, "assets", "sounds")
for p in (TEX, SPR, SND):
    os.makedirs(p, exist_ok=True)

S = 4  # supersampling factor for sprite drawing
OUTLINE = (18, 10, 8, 255)


# ----------------------------------------------------------------------------------------------
# Textures
# ----------------------------------------------------------------------------------------------
def retro_texture(src, dst, size=128, colors=40, bright=0.85, contrast=1.15, sat=0.85):
    im = Image.open(src).convert("RGB")
    im = im.resize((size, size), Image.Resampling.LANCZOS)
    im = ImageEnhance.Brightness(im).enhance(bright)
    im = ImageEnhance.Contrast(im).enhance(contrast)
    im = ImageEnhance.Color(im).enhance(sat)
    im = im.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    im.save(os.path.join(TEX, dst))


def gen_textures(dl):
    jobs = {
        "castle_brick_07.jpg": ("wall_castle.png", {}),
        "medieval_blocks_02.jpg": ("wall_blocks.png", {}),
        "mossy_stone_wall.jpg": ("wall_mossy.png", {"bright": 0.8}),
        "stone_tile_wall.jpg": ("wall_tile.png", {"bright": 0.8}),
        "rock_wall_08.jpg": ("wall_rock.png", {}),
        "mossy_cobblestone.jpg": ("floor_cobble.png", {"bright": 0.8}),
        "monastery_stone_floor.jpg": ("floor_stone.png", {"bright": 0.85}),
        "dark_wooden_planks.jpg": ("floor_wood.png", {"bright": 1.1}),
        "wooden_gate.jpg": ("door_wood.png", {}),
    }
    for src, (dst, kw) in jobs.items():
        retro_texture(os.path.join(dl, src), dst, **kw)
    # ceiling = darkened planks
    wood = Image.open(os.path.join(TEX, "floor_wood.png"))
    ImageEnhance.Brightness(wood.rotate(90)).enhance(0.6).save(os.path.join(TEX, "ceil_wood.png"))
    stone = Image.open(os.path.join(TEX, "floor_stone.png"))
    ImageEnhance.Brightness(stone).enhance(0.55).save(os.path.join(TEX, "ceil_stone.png"))

    rng = np.random.default_rng(7)

    # water: layered sine noise, tileable
    n = 128
    y, x = np.mgrid[0:n, 0:n] / n * 2 * math.pi
    v = (np.sin(x * 3 + np.sin(y * 2) * 1.5) + np.sin(y * 4 + np.sin(x * 3)) + np.sin((x + y) * 5) * 0.5)
    v = (v - v.min()) / (v.max() - v.min())
    v = np.floor(v * 6) / 6
    r = 20 + v * 25
    g = 45 + v * 50
    b = 50 + v * 55
    Image.fromarray(np.dstack([r, g, b]).astype(np.uint8)).save(os.path.join(TEX, "water.png"))

    # portcullis bars with alpha
    im = Image.new("RGBA", (64, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for bx in range(4, 64, 15):
        d.rectangle([bx, 0, bx + 4, 127], fill=(60, 55, 52, 255))
        d.line([bx + 1, 0, bx + 1, 127], fill=(110, 100, 92, 255))
        d.polygon([(bx - 1, 120), (bx + 5, 120), (bx + 2, 127)], fill=(70, 64, 60, 255))
    for by in (12, 52, 92):
        d.rectangle([0, by, 63, by + 4], fill=(55, 50, 48, 255))
        d.line([0, by + 1, 63, by + 1], fill=(100, 92, 85, 255))
        for bx in range(4, 64, 15):
            d.rectangle([bx, by - 1, bx + 4, by + 5], fill=(80, 72, 66, 255))
    im.save(os.path.join(TEX, "portcullis.png"))

    # iron door
    im = Image.new("RGB", (128, 128), (52, 50, 54))
    a = np.array(im).astype(float)
    a += rng.normal(0, 6, a.shape)
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for py in range(0, 128, 32):
        d.rectangle([0, py, 127, py + 3], fill=(30, 28, 30))
        d.line([0, py + 4, 127, py + 4], fill=(80, 78, 84))
    for px in (6, 121):
        for py in range(10, 128, 16):
            d.ellipse([px - 3, py - 3, px + 3, py + 3], fill=(95, 90, 96))
            d.point((px - 1, py - 1), fill=(150, 145, 150))
    d.rectangle([56, 56, 72, 76], fill=(90, 70, 30))  # lock plate
    d.rectangle([62, 62, 66, 70], fill=(15, 10, 5))
    im.save(os.path.join(TEX, "door_iron.png"))

    # sky panorama (2:1), stormy dusk with a pale moon
    W, H = 1024, 512
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    t = yy / H
    base = np.dstack([18 + 60 * t, 14 + 30 * t, 30 + 20 * t])
    # clouds: sum of octaves of periodic noise
    clouds = np.zeros((H, W))
    for octave in range(5):
        f = 2 ** octave
        gx, gy = 4 * f, 2 * f + 1
        grid = rng.random((gy + 1, gx))
        grid = np.concatenate([grid, grid[:, :1]], axis=1)
        im_g = Image.fromarray((grid * 255).astype(np.uint8)).resize((W, H), Image.Resampling.BICUBIC)
        clouds += np.array(im_g) / 255.0 / f
    clouds = (clouds - clouds.min()) / (clouds.max() - clouds.min())
    band = np.clip(1 - np.abs(t - 0.38) * 2.2, 0, 1)
    c = np.clip((clouds - 0.45) * 2.5, 0, 1) * band
    c = np.floor(c * 5) / 5
    col = base * (1 - c[..., None]) + np.dstack([70 + 40 * t, 50 + 20 * t, 70 + 10 * t]) * c[..., None]
    # moon
    mx, my, mr = 300, 150, 26
    dist = np.sqrt((xx - mx) ** 2 + (yy - my) ** 2)
    glow = np.clip(1 - dist / 120, 0, 1) ** 2 * 0.5
    col += glow[..., None] * np.array([90, 80, 70])
    moon = dist < mr
    col[moon] = np.array([215, 205, 180]) - (xx[moon] - mx + 10).clip(0)[..., None] * 1.5
    # horizon glow (red, like distant fires)
    hg = np.clip(1 - np.abs(t - 0.5) * 6, 0, 1) ** 2
    col += hg[..., None] * np.array([70, 20, 5])
    col[yy > H * 0.5] *= 0.5
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(os.path.join(TEX, "sky.png"))


# ----------------------------------------------------------------------------------------------
# Sprite drawing helpers
# ----------------------------------------------------------------------------------------------
def finish(img, w, h, outline=True, shade=True, seed=0, glow_keep=None):
    """Downsample a supersampled RGBA canvas into crisp pixel art."""
    small = img.convert("RGBa").resize((w, h), Image.Resampling.LANCZOS).convert("RGBA")
    a = np.array(small).astype(float)
    alpha = a[..., 3] > 110
    rgb = a[..., :3]
    if shade:
        rng = np.random.default_rng(seed)
        ys = np.linspace(1.12, 0.78, h)[:, None]
        noise = rng.normal(1.0, 0.05, (h, w))
        bright = rgb.max(axis=2) > 225  # keep glowing bits glowing
        f = ys * noise
        rgb = np.where(bright[..., None], rgb, rgb * f[..., None])
    rgb = np.clip(rgb, 0, 255)
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., :3] = rgb.astype(np.uint8)
    out[..., 3] = np.where(alpha, 255, 0)
    if outline:
        m = alpha
        nb = np.zeros_like(m)
        nb[1:, :] |= m[:-1, :]
        nb[:-1, :] |= m[1:, :]
        nb[:, 1:] |= m[:, :-1]
        nb[:, :-1] |= m[:, 1:]
        edge = nb & ~m
        out[edge] = OUTLINE
    return Image.fromarray(out)


def tint(im, rgb, amount):
    a = np.array(im).astype(float)
    a[..., :3] = a[..., :3] * (1 - amount) + np.array(rgb) * amount
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def sheet(frames, name):
    w = sum(f.width for f in frames)
    h = max(f.height for f in frames)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    x = 0
    for f in frames:
        out.paste(f, (x, h - f.height))
        x += f.width
    out.save(os.path.join(SPR, name))


def rotated(pen, angle, pivot):
    pen.img = pen.img.rotate(angle, resample=Image.Resampling.BICUBIC, center=(pivot[0] * S, pivot[1] * S))
    return pen


# ----------------------------------------------------------------------------------------------
# Grave Ghoul  (64x64)
# ----------------------------------------------------------------------------------------------
SKIN = (112, 128, 96, 255)
SKIN_D = (72, 86, 62, 255)
SKIN_L = (150, 165, 120, 255)
CLOTH = (82, 56, 36, 255)
BONE = (220, 210, 170, 255)
EYE_Y = (255, 236, 90, 255)


# ----------------------------------------------------------------------------------------------
# Cinder Wisp (64x64) - hooded floating spirit with a burning tail
# ----------------------------------------------------------------------------------------------
CLOAK = (58, 44, 70, 255)
CLOAK_D = (34, 24, 44, 255)
CLOAK_L = (86, 68, 100, 255)
FIRE = [(255, 245, 170, 255), (255, 190, 60, 255), (235, 110, 30, 255), (170, 45, 20, 255)]


# ----------------------------------------------------------------------------------------------
# Rust Warden (72x88) - undead armoured sentinel with a great axe and a shield
# ----------------------------------------------------------------------------------------------
RUST = (138, 78, 44, 255)
RUST_D = (88, 48, 28, 255)
RUST_L = (180, 112, 66, 255)
IRON = (96, 96, 104, 255)
IRON_L = (150, 150, 160, 255)
TABARD = (90, 24, 30, 255)
WOOD = (110, 74, 40, 255)


# ----------------------------------------------------------------------------------------------
# First person weapons (canvas 160x100)
# ----------------------------------------------------------------------------------------------
GAUNT = (120, 116, 124, 255)
GAUNT_D = (70, 66, 74, 255)
GAUNT_L = (180, 176, 186, 255)
LEATHER = (92, 60, 36, 255)


def fist(p, x, y, sc=1.0):
    p.ell(x, y, 11 * sc, 9 * sc, GAUNT_D)
    p.ell(x - 1 * sc, y - 1 * sc, 10 * sc, 8 * sc, GAUNT)
    for k in range(4):
        p.ell(x - 8 * sc + k * 5 * sc, y - 6 * sc, 3 * sc, 2.5 * sc, GAUNT_L)
    p.ell(x - 3 * sc, y + 2 * sc, 4 * sc, 2 * sc, GAUNT_L)


def mace_frame(hand, head, sc=1.0, blur=None):
    p = Pen(160, 100)
    if blur:
        for i, (bx, by) in enumerate(blur):
            c = (255, 255, 255, 40 + i * 25)
            p.ell(bx, by, 10 * sc, 10 * sc, c)
    # forearm from off-screen bottom
    p.limb([(hand[0] + 30, 115), (hand[0] + 6, hand[1] + 10)], 16 * sc, LEATHER)
    p.limb([(hand[0] + 24, 112), (hand[0] + 4, hand[1] + 8)], 12 * sc, GAUNT_D)
    # handle
    p.limb([(hand[0] + (hand[0] - head[0]) * 0.12, hand[1] + (hand[1] - head[1]) * 0.12), head], 4.5 * sc, (90, 58, 30, 255))
    # head with flanges
    hx, hy = head
    for ang in range(0, 360, 45):
        r = math.radians(ang)
        p.poly([(hx + math.cos(r + 0.3) * 9 * sc, hy + math.sin(r + 0.3) * 9 * sc),
                (hx + math.cos(r - 0.3) * 9 * sc, hy + math.sin(r - 0.3) * 9 * sc),
                (hx + math.cos(r) * 17 * sc, hy + math.sin(r) * 17 * sc)], (150, 146, 140, 255))
    p.ell(hx, hy, 11 * sc, 11 * sc, IRON)
    p.ell(hx - 3 * sc, hy - 3 * sc, 5 * sc, 5 * sc, IRON_L)
    fist(p, hand[0], hand[1], sc)
    return finish(p.img, 160, 100, shade=False, seed=30)


def gen_weapons():
    frames = [
        mace_frame((118, 88), (100, 42)),
        mace_frame((134, 70), (150, 22), 1.05),
        mace_frame((96, 82), (70, 46), 1.25, blur=[(140, 20), (118, 26), (95, 36)]),
        mace_frame((70, 96), (30, 80), 1.15, blur=[(70, 46), (50, 60)]),
    ]
    sheet(frames, "w_mace.png")

    def staff(hand, top, glow):
        p = Pen(160, 100)
        p.limb([(hand[0] + 10, 120), top], 6, (96, 62, 34, 255))
        p.limb([(hand[0] + 8, 120), top], 2, (130, 88, 48, 255))
        # claw holding crystal
        tx, ty = top
        for k in (-1, 1):
            p.limb([(tx, ty + 6), (tx + k * 7, ty - 2), (tx + k * 3, ty - 10)], 2.2, (60, 40, 24, 255))
        if glow:
            p.ell(tx, ty - 4, 18 * glow, 18 * glow, (255, 140, 40, 255))
            p.ell(tx, ty - 4, 12 * glow, 12 * glow, (255, 200, 90, 255))
        p.poly([(tx, ty - 14), (tx + 5, ty - 4), (tx, ty + 4), (tx - 5, ty - 4)], (255, 110, 40, 255))
        p.poly([(tx, ty - 11), (tx + 2.5, ty - 4), (tx, ty), (tx - 2.5, ty - 4)], (255, 240, 170, 255))
        p.limb([(hand[0] + 30, 115), (hand[0] + 4, hand[1] + 10)], 16, LEATHER)
        fist(p, hand[0], hand[1])
        return finish(p.img, 160, 100, shade=False, seed=31)

    sheet([staff((108, 86), (92, 30), 0), staff((100, 80), (84, 18), 1.0), staff((104, 84), (88, 24), 0.5)], "w_staff.png")


# ----------------------------------------------------------------------------------------------
# Items, decorations, effects
# ----------------------------------------------------------------------------------------------
def gen_items():
    # health flask 24x24
    p = Pen(24, 24)
    p.ell(12, 15, 7, 7, (150, 20, 25, 255))
    p.ell(10, 13, 3, 3, (230, 80, 80, 255))
    p.rect(10, 4, 14, 9, (170, 190, 200, 255))
    p.rect(9, 2, 15, 4, (110, 70, 40, 255))
    finish(p.img, 24, 24, seed=40).save(os.path.join(SPR, "health.png"))
    # mana crystal 24x24
    p = Pen(24, 24)
    p.poly([(12, 1), (19, 9), (12, 23), (5, 9)], (40, 90, 220, 255))
    p.poly([(12, 3), (15, 9), (12, 18), (9, 9)], (120, 190, 255, 255))
    p.poly([(12, 5), (13, 9), (12, 11), (11, 9)], (240, 250, 255, 255))
    finish(p.img, 24, 24, seed=41, shade=False).save(os.path.join(SPR, "mana.png"))
    # iron key 24x24
    p = Pen(24, 24)
    p.ell(7, 7, 5, 5, (150, 150, 160, 255))
    p.ell(7, 7, 2.5, 2.5, (0, 0, 0, 0))
    p.limb([(10, 10), (20, 20)], 2.5, (150, 150, 160, 255))
    p.limb([(16, 16), (13, 19)], 2, (150, 150, 160, 255))
    p.limb([(19, 19), (16, 22)], 2, (150, 150, 160, 255))
    finish(p.img, 24, 24, seed=42, shade=False).save(os.path.join(SPR, "key.png"))
    # staff pickup 16x48
    p = Pen(16, 48)
    p.limb([(8, 46), (8, 10)], 2.5, (110, 72, 40, 255))
    p.limb([(8, 12), (4, 6), (6, 2)], 1.2, (60, 40, 24, 255))
    p.limb([(8, 12), (12, 6), (10, 2)], 1.2, (60, 40, 24, 255))
    p.poly([(8, 1), (10, 6), (8, 10), (6, 6)], (255, 130, 40, 255))
    p.poly([(8, 3), (9, 6), (8, 8), (7, 6)], (255, 240, 170, 255))
    finish(p.img, 16, 48, seed=43).save(os.path.join(SPR, "staff_pickup.png"))

    # torch on a post 16x48, 3 flicker frames
    frames = []
    for f in range(3):
        p = Pen(16, 48)
        p.rect(6.5, 18, 9.5, 47, (70, 48, 30, 255))
        p.rect(4, 15, 12, 19, (60, 58, 62, 255))
        flames(p, 8, 15, 9, 12 + f * 2, seed=60 + f, n=3, up=True)
        frames.append(finish(p.img, 16, 48, seed=44 + f, shade=False))
    sheet(frames, "torch.png")

    # lever 24x32: up / down
    def lever(up):
        p = Pen(24, 32)
        p.rect(4, 22, 20, 31, (80, 80, 86, 255))
        p.rect(5, 23, 19, 25, (120, 120, 130, 255))
        end = (12 - 8, 6) if up else (12 + 8, 6)
        p.limb([(12, 23), end], 2.2, (60, 58, 62, 255))
        p.ell(end[0], end[1], 3, 3, (170, 40, 30, 255) if up else (40, 170, 60, 255))
        return finish(p.img, 24, 32, seed=48)

    sheet([lever(True), lever(False)], "lever.png")

    # exit portal 48x64, 4 swirl frames
    frames = []
    for f in range(4):
        p = Pen(48, 64)
        p.ell(24, 32, 22, 30, (60, 50, 70, 255))  # stone arch
        p.ell(24, 33, 18, 26, (20, 10, 40, 255))
        for k in range(14):
            ang = f * 0.4 + k * 0.9
            r = 3 + k * 1.15
            x, y = 24 + math.cos(ang) * r * 0.65, 33 + math.sin(ang) * r
            col = [(120, 80, 255, 255), (180, 140, 255, 255), (90, 200, 255, 255)][k % 3]
            p.ell(x, y, 2.5, 2.5, col)
        p.ell(24, 33, 4, 5, (235, 225, 255, 255))
        frames.append(finish(p.img, 48, 64, seed=50 + f, shade=False))
    sheet(frames, "portal.png")

    # fireball (player) 2 frames 16x16; wisp bolt 2 frames 16x16
    def orb(seed, cols):
        p = Pen(16, 16)
        rng = random.Random(seed)
        for i, c in enumerate(cols):
            r = 7 - i * 2
            p.ell(8 + rng.uniform(-0.6, 0.6), 8 + rng.uniform(-0.6, 0.6), r, r, c)
        return finish(p.img, 16, 16, outline=False, shade=False)

    sheet([orb(1, FIRE[2::-1][::-1][::-1] if False else [FIRE[2], FIRE[1], FIRE[0]]), orb(2, [FIRE[3], FIRE[1], FIRE[0]])], "fireball.png")
    sheet([orb(3, [(120, 30, 160, 255), (200, 90, 255, 255), (250, 220, 255, 255)]),
           orb(4, [(90, 20, 130, 255), (180, 70, 240, 255), (240, 200, 255, 255)])], "wispbolt.png")

    # explosion puff 3 frames 32x32
    frames = []
    for f in range(3):
        p = Pen(32, 32)
        rng = random.Random(70 + f)
        for i in range(10):
            r = (4 + f * 4) * rng.uniform(0.6, 1.0)
            x, y = 16 + rng.uniform(-6, 6) * (f + 1) / 2, 16 + rng.uniform(-6, 6) * (f + 1) / 2
            p.ell(x, y, r * 0.5, r * 0.5, FIRE[min(3, f + rng.randint(0, 1))] if f < 2 else (90, 80, 80, 200))
        frames.append(finish(p.img, 32, 32, outline=False, shade=False))
    sheet(frames, "explosion.png")

    # blood / hit spark 2 frames 16x16
    frames = []
    for f in range(2):
        p = Pen(16, 16)
        rng = random.Random(80 + f)
        for i in range(6):
            p.ell(8 + rng.uniform(-4, 4) * (f + 1), 8 + rng.uniform(-4, 4) * (f + 1), 1.5, 1.5, (150, 20, 15, 255))
        frames.append(finish(p.img, 16, 16, outline=False, shade=False))
    sheet(frames, "blood.png")

    # decorations: bones pile 32x16, hanging chain 8x48, iron brazier 24x32
    p = Pen(32, 16)
    p.ell(16, 13, 13, 2.5, (60, 50, 40, 255))
    p.limb([(5, 12), (17, 9)], 2, BONE)
    p.limb([(12, 13), (27, 11)], 2, BONE)
    p.ell(22, 9, 4, 3.5, BONE)
    p.ell(21, 9, 1, 1, (20, 15, 10, 255))
    p.ell(24, 9, 1, 1, (20, 15, 10, 255))
    finish(p.img, 32, 16, seed=90).save(os.path.join(SPR, "bones.png"))

    frames = []
    for f in range(3):
        p = Pen(24, 32)
        p.poly([(3, 12), (21, 12), (17, 20), (7, 20)], (70, 66, 72, 255))
        p.rect(11, 20, 13, 31, (60, 56, 62, 255))
        p.poly([(5, 31), (19, 31), (12, 27)], (60, 56, 62, 255))
        flames(p, 12, 12, 16, 10 + f * 2, seed=91 + f, n=4, up=True)
        frames.append(finish(p.img, 24, 32, seed=92, shade=False))
    sheet(frames, "brazier.png")


# ----------------------------------------------------------------------------------------------
# Sounds
# ----------------------------------------------------------------------------------------------
SR = 22050
rng_s = np.random.default_rng(3)


def save_wav(name, x):
    x = np.asarray(x, dtype=float)
    x = x / (np.abs(x).max() + 1e-9) * 0.85
    with wave.open(os.path.join(SND, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def tt(d):
    return np.arange(int(SR * d)) / SR


def lowpass(x, a):
    y = np.zeros_like(x)
    a = np.broadcast_to(np.asarray(a, dtype=float), x.shape)
    acc = 0.0
    for i, v in enumerate(x):
        acc += a[i] * (v - acc)
        y[i] = acc
    return y


def env(t, attack, decay):
    return np.minimum(t / max(attack, 1e-4), 1) * np.exp(-t / decay)


def growl(d, f0, f1, rough=0.6):
    t = tt(d)
    f = np.linspace(f0, f1, len(t)) * (1 + 0.08 * np.sin(2 * np.pi * 9 * t))
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    x = saw * (1 - rough) + rng_s.normal(0, 1, len(t)) * rough
    x = lowpass(x, 0.15) * (0.6 + 0.4 * np.sin(2 * np.pi * 23 * t)) * env(t, 0.05, d / 2.5)
    return x


def gen_sounds():
    t = tt(0.28)
    save_wav("swing.wav", lowpass(rng_s.normal(0, 1, len(t)), np.linspace(0.05, 0.4, len(t))) * np.sin(np.pi * t / t[-1]))
    t = tt(0.25)
    save_wav("hit.wav", np.sin(2 * np.pi * 70 * t * np.exp(-t * 8)) * env(t, 0.002, 0.08) + lowpass(rng_s.normal(0, 1, len(t)), 0.3) * env(t, 0.001, 0.04))
    t = tt(0.2)
    save_wav("hitwall.wav", (np.sin(2 * np.pi * 900 * t) * 0.3 + np.sin(2 * np.pi * 1430 * t) * 0.2 + rng_s.normal(0, 0.4, len(t))) * env(t, 0.001, 0.03))
    t = tt(0.45)
    save_wav("cast.wav", lowpass(rng_s.normal(0, 1, len(t)), 0.25) * env(t, 0.02, 0.18) + np.sin(2 * np.pi * np.cumsum(np.linspace(200, 600, len(t))) / SR) * env(t, 0.01, 0.12) * 0.5)
    t = tt(0.7)
    save_wav("explode.wav", lowpass(rng_s.normal(0, 1, len(t)), 0.08) * env(t, 0.003, 0.18) + np.sin(2 * np.pi * 50 * t) * env(t, 0.001, 0.12))
    save_wav("ghoul_sight.wav", growl(0.8, 110, 80))
    save_wav("ghoul_pain.wav", growl(0.3, 160, 120, 0.5))
    save_wav("ghoul_death.wav", growl(1.0, 120, 50, 0.5))
    t = tt(0.9)
    save_wav("wisp_sight.wav", np.sin(2 * np.pi * np.cumsum(np.linspace(300, 800, len(t)) + 30 * np.sin(2 * np.pi * 7 * t)) / SR) * env(t, 0.2, 0.4) + lowpass(rng_s.normal(0, 1, len(t)), 0.1) * env(t, 0.1, 0.3))
    t = tt(0.8)
    save_wav("wisp_death.wav", lowpass(rng_s.normal(0, 1, len(t)), np.linspace(0.6, 0.05, len(t))) * env(t, 0.01, 0.3))
    t = tt(1.1)
    clank = sum(np.sin(2 * np.pi * f * t) * env(t, 0.001, 0.12 + i * 0.05) for i, f in enumerate([340, 512, 760, 1123]))
    save_wav("warden_sight.wav", clank * 0.5 + growl(1.1, 70, 55, 0.4))
    save_wav("warden_death.wav", clank * 0.8 + lowpass(rng_s.normal(0, 1, len(t)), 0.1) * env(t, 0.01, 0.4))
    t = tt(0.3)
    save_wav("player_pain.wav", growl(0.3, 180, 130, 0.25))
    t = tt(1.0)
    save_wav("door.wav", lowpass(rng_s.normal(0, 1, len(t)), 0.05) * (0.7 + 0.3 * np.sin(2 * np.pi * 14 * t)) * np.minimum(1, (1 - t) * 4) + np.sin(2 * np.pi * 45 * t) * 0.3)
    t = tt(0.5)
    save_wav("pickup.wav", (np.sin(2 * np.pi * 880 * t) * (t < 0.12) + np.sin(2 * np.pi * 1320 * t) * (t >= 0.1)) * env(t, 0.003, 0.15))
    t = tt(0.9)
    save_wav("key.wav", sum(np.sin(2 * np.pi * f * t) * (t > i * 0.1) * env(np.maximum(t - i * 0.1, 0), 0.003, 0.3) for i, f in enumerate([660, 880, 1100, 1320])))
    t = tt(0.4)
    save_wav("lever.wav", np.sin(2 * np.pi * 120 * t) * env(t, 0.001, 0.06) + rng_s.normal(0, 0.5, len(t)) * env(t, 0.001, 0.02) + np.sin(2 * np.pi * 600 * t) * env(np.maximum(t - 0.15, 0), 0.001, 0.05) * (t > 0.15))
    t = tt(2.0)
    save_wav("portal.wav", sum(np.sin(2 * np.pi * f * t * (1 + t * 0.1)) * env(t, 0.3, 1.0) for f in [220, 277, 330, 440]))
    t = tt(0.6)
    save_wav("player_death.wav", growl(0.9, 160, 60, 0.3))
    # ambient wind loop (seamless by crossfading the tail into the head)
    d = 8.0
    t = tt(d + 1.0)
    w = lowpass(rng_s.normal(0, 1, len(t)), 0.02) * (0.6 + 0.4 * np.sin(2 * np.pi * t / d * 2) * np.sin(2 * np.pi * t / d * 3 + 1))
    n, fade = int(SR * d), int(SR * 1.0)
    loop = w[:n].copy()
    k = np.linspace(0, 1, fade)
    loop[:fade] = w[:fade] * k + w[n:n + fade] * (1 - k)
    save_wav("ambient.wav", loop)


# ----------------------------------------------------------------------------------------------
# Bone Archer (64x72) - hooded skeleton with a longbow
# ----------------------------------------------------------------------------------------------
HOOD = (58, 78, 48, 255)
HOOD_D = (34, 48, 28, 255)
HOOD_L = (84, 108, 66, 255)
BONE_D = (160, 150, 112, 255)
EYE_G = (140, 255, 200, 255)


# ----------------------------------------------------------------------------------------------
# Ashspinner (48x32) - ember-backed cave spider
# ----------------------------------------------------------------------------------------------
CHITIN = (52, 30, 34, 255)
CHITIN_L = (92, 52, 52, 255)
EMBER = (255, 140, 40, 255)


# ----------------------------------------------------------------------------------------------
# Gloom Brute (96x104) - hulking tusked brute with a stone-studded club
# ----------------------------------------------------------------------------------------------
HIDE = (98, 108, 126, 255)
HIDE_D = (62, 68, 86, 255)
HIDE_L = (134, 144, 160, 255)
FUR = (70, 50, 36, 255)


def gen_extras():
    # arrow seen head-on: iron tip with fletching cross
    p = Pen(16, 16)
    for a in range(0, 360, 90):
        r = math.radians(a + 45)
        p.limb([(8, 8), (8 + math.cos(r) * 6, 8 + math.sin(r) * 6)], 1.4, (200, 60, 40, 255))
    p.ell(8, 8, 3, 3, (90, 64, 40, 255))
    p.ell(8, 8, 1.8, 1.8, (200, 200, 210, 255))
    a1 = finish(p.img, 16, 16, shade=False)
    sheet([a1, a1.rotate(45)], "arrow.png")
    # thrown rock
    frames = []
    for f in range(2):
        p = Pen(16, 16)
        rng = random.Random(130 + f)
        pts = [(8 + math.cos(t) * rng.uniform(5, 7), 8 + math.sin(t) * rng.uniform(5, 7)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]]
        p.poly(pts, (110, 104, 98, 255))
        p.ell(6, 6, 2.5, 2, (150, 144, 136, 255))
        frames.append(finish(p.img, 16, 16, seed=131 + f))
    sheet(frames, "rock.png")
    # dust puff
    frames = []
    for f in range(3):
        p = Pen(32, 32)
        rng = random.Random(140 + f)
        for i in range(9):
            r = (3 + f * 3) * rng.uniform(0.6, 1.0)
            p.ell(16 + rng.uniform(-5, 5) * (f + 1) / 2, 16 + rng.uniform(-5, 5) * (f + 1) / 2, r * 0.5, r * 0.5,
                  (130 - f * 15, 120 - f * 15, 110 - f * 15, 255))
        frames.append(finish(p.img, 32, 32, outline=False, shade=False))
    sheet(frames, "dust.png")
    # soul orb pickup, 2 frames
    frames = []
    for f in range(2):
        p = Pen(24, 24)
        p.ell(12, 12, 10, 10, (30, 120, 110, 255))
        p.ell(12, 12, 8, 8, (60, 200, 170, 255))
        for k in range(5):
            ang = f * 0.6 + k * 1.25
            p.ell(12 + math.cos(ang) * 5, 12 + math.sin(ang) * 5, 1.6, 1.6, (200, 255, 240, 255))
        p.ell(12, 12, 3, 3, (240, 255, 250, 255))
        frames.append(finish(p.img, 24, 24, shade=False))
    sheet(frames, "soulorb.png")


def gen_sounds2():
    t = tt(0.35)
    save_wav("bow.wav", (np.sin(2 * np.pi * 190 * t) + 0.5 * np.sin(2 * np.pi * 380 * t)) * env(t, 0.002, 0.07)
             + lowpass(rng_s.normal(0, 1, len(t)), 0.3) * env(t, 0.001, 0.05))
    t = tt(0.5)
    clicks = np.zeros(len(t))
    for k in range(14):
        i = int(len(t) * k / 14 * rng_s.uniform(0.9, 1.0))
        clicks[i:i + 120] += rng_s.normal(0, 1, len(clicks[i:i + 120])) * np.exp(-np.arange(len(clicks[i:i + 120])) / 25)
    save_wav("spider_sight.wav", clicks + np.sin(2 * np.pi * 2200 * t) * env(t, 0.05, 0.15) * 0.2)
    t = tt(0.6)
    save_wav("spider_death.wav", lowpass(rng_s.normal(0, 1, len(t)), np.linspace(0.5, 0.05, len(t))) * env(t, 0.005, 0.2)
             + np.pad(clicks, (0, len(t)))[:len(t)] * 0.5)
    save_wav("brute_sight.wav", growl(1.6, 70, 45, 0.45))
    save_wav("brute_pain.wav", growl(0.5, 95, 70, 0.4))
    save_wav("brute_death.wav", growl(2.0, 80, 30, 0.5))
    t = tt(0.5)
    save_wav("rock.wav", np.sin(2 * np.pi * 55 * t * np.exp(-t * 4)) * env(t, 0.002, 0.15)
             + lowpass(rng_s.normal(0, 1, len(t)), 0.15) * env(t, 0.001, 0.12))
    t = tt(1.3)
    save_wav("secret.wav", sum(np.sin(2 * np.pi * f * t) * (t > i * 0.12) * env(np.maximum(t - i * 0.12, 0), 0.003, 0.5)
                               for i, f in enumerate([523, 659, 784, 1047, 1319])))


# ----------------------------------------------------------------------------------------------
# Monsters - 3D-posed so every monster renders in 8 view directions (see tools/monsters.py)
# ----------------------------------------------------------------------------------------------
def _sheet8(name, W, H, poses, deaths, seed):
    dir_sheet(os.path.join(SPR, name), W, H, poses, deaths, seed, finish, tint)


def rotated_img(img, angle):
    return img.rotate(angle, resample=Image.Resampling.BICUBIC, expand=False)


def _walk_leg(step, side, amp):
    zf = amp * step * (-side)
    return zf, (2.0 if zf > 0 else 0.0)


# --- Grave Ghoul (64x64) ---------------------------------------------------------------------
def ghoul_pose(arms="walk", step=0, mouth=0.0, eyes=True):
    p = Pen(64, 64)
    for side in (-1, 1):
        zf, lift = _walk_leg(step, side, 5)
        p.limb([(32 + side * 4, 44, 0), (32 + side * 6, 52 - lift, zf * 0.6 + 1.5), (32 + side * 7, 61 - lift, zf)], 4.5, SKIN_D)
        p.ell(32 + side * 8, 62 - lift, 3, 1.8, SKIN_D, z=zf + 1.5, rz=4)

    def arm(side):
        if arms == "walk":
            za = 4 * step * side
            return [(32 + side * 10, 29, 0), (32 + side * 15, 39, za * 0.6 + 1), (32 + side * 17, 50, za + 2)]
        if arms == "raise":
            return [(32 + side * 10, 29, 0), (32 + side * 18, 22, 4), (32 + side * 21, 11, 6)]
        return [(32 + side * 10, 29, 0), (32 + side * 12, 36, 7), (32 + side * 5, 40, 12)]

    p.ell(32, 35, 11, 12, SKIN, z=0, rz=8)
    p.ell(32, 31, 9, 6, SKIN_L, z=3, rz=6)
    for i in range(3):
        y = 31 + i * 4
        for side in (-1, 1):
            p.limb([(32 + side * 7, y, 5), (32 + side * 2, y + 2, 7.5)], 1.2, SKIN_D)
    cloth = [(21, 41), (43, 41), (41, 47), (37, 52), (34, 47), (30, 53), (27, 47), (23, 48)]
    p.poly(cloth, CLOTH, z=-5, d=8)
    p.poly(cloth, CLOTH, z=5, d=8)
    for side in (-1, 1):
        a = arm(side)
        p.limb(a, 4.2, SKIN)
        hx, hy, hz = a[-1]
        p.ell(hx, hy, 3.2, 3.2, SKIN_D, z=hz, rz=3.2)
        for k in range(3):
            if arms == "raise":
                ang = math.radians(-90 + (k - 1) * 30)
                tip = (hx + math.cos(ang) * 6, hy + math.sin(ang) * 6, hz + 1)
            else:
                tip = (hx + (k - 1) * 2.2 - side * 1.5, hy + 5, hz + 3)
            p.limb([(hx, hy, hz), tip], 1.3, BONE)
        p.ell(32 + side * 10, 29, 4, 3.5, SKIN, z=0.5, rz=4)
    p.ell(32, 22, 7.5, 7.5, SKIN, z=2, rz=7)
    p.ell(32, 19, 6, 4, SKIN_L, z=3, rz=5.5)
    for side in (-1, 1):
        p.ell(32 + side * 3.4, 21.5, 2.2, 1.6, (20, 15, 10, 255), z=8.4, rz=0.8)
        if eyes:
            p.ell(32 + side * 3.4, 21.5, 1.3, 1.1, EYE_Y, z=8.8, rz=0.6)
    mh = 1.2 + mouth * 3
    p.ell(32, 26.5, 3.5, mh, (40, 10, 10, 255), z=8.2, rz=1.2)
    for tx in (30, 32, 34):
        p.poly([(tx - 0.8, 26.5 - mh), (tx + 0.8, 26.5 - mh), (tx, 26.5 - mh + 1.8)], BONE, z=8.6, flat=True)
    return p


def gen_ghoul():
    deaths = [finish(rotated(ghoul_pose("raise", 0, mouth=1, eyes=False), -25, (32, 62)).img, 64, 64, seed=6)]
    d2 = Pen(64, 64)
    body = ghoul_pose("strike", 0, mouth=0.5, eyes=False).img.resize((64 * S, 40 * S))
    d2.img.alpha_composite(rotated_img(body, 70), (0, 22 * S))
    deaths.append(finish(d2.img, 64, 64, seed=7))
    d3 = Pen(64, 64)
    d3.ell(32, 60, 26, 4, (70, 10, 8, 255))
    d3.ell(30, 58, 16, 4.5, SKIN_D)
    d3.ell(25, 56, 8, 4, SKIN)
    d3.ell(44, 58, 6, 4.5, SKIN)
    d3.limb([(14, 60), (6, 61)], 3, SKIN)
    for k in range(3):
        d3.limb([(6, 61), (2 + k * 2, 59)], 1, BONE)
    d3.ell(40, 56, 3, 1.5, CLOTH)
    deaths.append(finish(d3.img, 64, 64, seed=8))
    _sheet8("ghoul.png", 64, 64, [
        (lambda: ghoul_pose("walk", 1), None),
        (lambda: ghoul_pose("walk", -1), None),
        (lambda: ghoul_pose("raise", 0, mouth=1), None),
        (lambda: ghoul_pose("strike", 0, mouth=0.6), None),
        (lambda: ghoul_pose("walk", 0, mouth=1, eyes=False), ((200, 60, 50), 0.35)),
    ], deaths, seed=1)


# --- Cinder Wisp (64x64) ---------------------------------------------------------------------
def flames(p, cx, cy, wid, hei, seed, n=7, up=False, z=0.0):
    rng = random.Random(seed)
    for layer, col in enumerate(reversed(FIRE)):
        s = 1 - layer * 0.22
        for i in range(n):
            x = cx + (i - (n - 1) / 2) * wid / n * s + rng.uniform(-1.5, 1.5)
            hh = hei * s * rng.uniform(0.6, 1.0)
            ww = wid / n * 1.3 * s
            if up:
                pts = [(x - ww, cy), (x + ww, cy), (x + rng.uniform(-2, 2), cy - hh)]
            else:
                pts = [(x - ww, cy), (x + ww, cy), (x + rng.uniform(-3, 3), cy + hh)]
            p.poly(pts, col, z=z, anchor=cx)  # whole fire keeps facing the viewer


def wisp_pose(frame, attack=0.0, eyes=1.0):
    p = Pen(64, 64)
    flames(p, 32, 40, 18, 20, seed=frame, n=5, z=-1)
    p.poly([(18, 30), (46, 30), (42, 44), (36, 50), (32, 46), (28, 51), (22, 44)], CLOAK, z=0, d=11)
    p.poly([(24, 32), (40, 32), (37, 44), (32, 42), (27, 44)], CLOAK_D, z=5, d=4)
    sway = 1.5 if frame % 2 else -1.5
    for side in (-1, 1):
        if attack > 0:
            a = [(32 + side * 12, 30, 0), (32 + side * 18, 24, 5), (32 + side * 15, 16, 9)]
        else:
            a = [(32 + side * 12, 30, 0), (32 + side * 20, 34 - side * sway, 2), (32 + side * 23, 40 - side * sway, 4)]
        p.limb(a[:2], 4.5, CLOAK)
        p.limb(a[1:], 1.6, BONE)
        hx, hy, hz = a[-1]
        for k in (-1, 0, 1):
            p.limb([(hx, hy, hz), (hx + k * 2, hy - 3 if attack else hy + 3, hz + 1)], 0.9, BONE)
    p.ell(32, 21, 12, 13, CLOAK, z=0, rz=11)
    p.poly([(32, 4), (26, 12), (38, 12)], CLOAK, z=-3)
    p.ell(32, 18, 9, 6, CLOAK_L, z=4, rz=7)
    p.ell(32, 23, 7.5, 8, (8, 4, 10, 255), z=6, rz=4)
    e = (255, 160 + int(80 * eyes), 40, 255)
    for side in (-1, 1):
        p.ell(32 + side * 3, 22, 1.8 + attack * 0.6, 1.3 + attack * 0.6, e, z=9.5, rz=0.6)
    if attack:
        for r, col in ((6, FIRE[2]), (4, FIRE[1]), (2, FIRE[0])):
            p.ell(32, 13, r * attack, r * attack, col, z=12)
    return p


def gen_wisp():
    d1 = Pen(64, 64)
    d1.paste(wisp_pose(5, eyes=0))
    flames(d1, 32, 40, 40, 34, seed=55, n=8, up=True)
    deaths = [finish(d1.img, 64, 64, seed=15, shade=False)]
    d2 = Pen(64, 64)
    flames(d2, 32, 60, 30, 26, seed=56, n=6, up=True)
    d2.poly([(20, 60), (44, 60), (36, 52), (28, 52)], CLOAK_D)
    deaths.append(finish(d2.img, 64, 64, seed=16, shade=False))
    d3 = Pen(64, 64)
    d3.ell(32, 60, 14, 3.5, (40, 36, 38, 255))
    d3.poly([(22, 60), (42, 60), (34, 54), (29, 55)], CLOAK_D)
    d3.ell(30, 58, 2, 1, (200, 80, 30, 255))
    d3.ell(37, 59, 1.5, 1, (230, 120, 40, 255))
    deaths.append(finish(d3.img, 64, 64, seed=17))
    _sheet8("wisp.png", 64, 64, [
        (lambda: wisp_pose(0), None),
        (lambda: wisp_pose(1), None),
        (lambda: wisp_pose(2, attack=0.6), None),
        (lambda: wisp_pose(3, attack=1.0), None),
        (lambda: wisp_pose(4, eyes=0), ((255, 255, 255), 0.35)),
    ], deaths, seed=10)


# --- Rust Warden (72x88) ---------------------------------------------------------------------
def axe(p, hand, angle, length=34, z=0.0):
    a = math.radians(angle)
    tip = (hand[0] + math.cos(a) * length * 0.75, hand[1] + math.sin(a) * length * 0.75)
    butt = (hand[0] - math.cos(a) * length * 0.25, hand[1] - math.sin(a) * length * 0.25)
    p.limb([butt, tip], 2.4, WOOD, z=z)
    nx, ny = -math.sin(a), math.cos(a)
    bx, by = tip[0] - math.cos(a) * 4, tip[1] - math.sin(a) * 4
    pts = [
        (bx, by),
        (bx + nx * 11 - math.cos(a) * 5, by + ny * 11 - math.sin(a) * 5),
        (bx + nx * 13 + math.cos(a) * 3, by + ny * 13 + math.sin(a) * 3),
        (bx + nx * 10 + math.cos(a) * 9, by + ny * 10 + math.sin(a) * 9),
        (tip[0] + math.cos(a) * 2, tip[1] + math.sin(a) * 2),
    ]
    p.poly(pts, IRON, z=z, d=1.5)
    p.poly(pts[1:4] + [(bx + nx * 9, by + ny * 9)], IRON_L, z=z + 0.1, d=1.2)
    p.ell(tip[0], tip[1], 2.2, 2.2, IRON, z=z + 0.2)


def warden_pose(step=0, axe_angle=-70, hand=(56, 50), eyes=True, lean=0):
    W, H = 72, 88
    p = Pen(W, H)
    cx = 36
    dark = (12, 6, 6, 255)
    for side in (-1, 1):
        zf, lift = _walk_leg(step, side, 5)
        hip = (cx + side * 7, 58, 0)
        knee = (cx + side * 9, 70 - lift, zf * 0.5 + 1)
        foot = (cx + side * 9, 84 - lift, zf)
        p.limb([hip, knee], 6, RUST_D)
        p.limb([knee, foot], 4, BONE)
        p.poly([(knee[0] - 4, knee[1] + 1), (knee[0] + 4, knee[1] + 1), (foot[0] + 3, foot[1] - 4), (foot[0] - 3, foot[1] - 4)],
               RUST, z=(knee[2] + foot[2]) / 2 + 1.5, d=3)
        p.ell(foot[0], foot[1], 4.5, 2.5, RUST_D, z=zf + 2, rz=5.5)
    p.poly([(cx - 12, 34), (cx + 12, 34), (cx + 11, 58), (cx - 11, 58)], RUST, z=0, d=9)
    tab = [(cx - 6, 44), (cx + 6, 44), (cx + 7, 70), (cx, 66), (cx - 7, 70)]
    p.poly(tab, TABARD, z=-0.8, d=2.5)
    p.poly(tab, TABARD, z=0.8, d=2.5)
    p.ell(cx, 56.5, 12, 2, (60, 40, 25, 255), z=0.9, rz=9.5)  # belt
    p.ell(cx, 40, 12, 9, RUST_L, z=1, rz=9)
    p.ell(cx, 40, 9, 6, RUST, z=4, rz=6)
    p.rect(cx - 2, 54.5, cx + 2, 58.5, (190, 160, 70, 255), z=9.8, flat=True)
    for side in (-1, 1):
        p.ell(cx + side * 14, 34, 7, 5, RUST_L, z=0.5, rz=6)
        p.ell(cx + side * 14, 35, 5, 3, RUST, z=2.5, rz=4)
    hz = 6
    p.limb([(cx + 15, 37, 0), (cx + 18, 46, 3), (hand[0], hand[1], hz)], 4, BONE)
    axe(p, hand, axe_angle, z=hz)
    p.ell(hand[0], hand[1], 3, 3, RUST_D, z=hz + 0.5)
    p.limb([(cx - 15, 37, 0), (cx - 19, 47, 4)], 4, BONE)
    sz = 7
    p.ell(cx - 20, 50, 11, 12, IRON, z=sz, rz=2)
    p.ell(cx - 20, 50, 9, 10, WOOD, z=sz + 0.4, rz=1.6)
    p.ell(cx - 20, 50, 3.5, 3.5, IRON_L, z=sz + 0.8, rz=1)
    for ang in range(0, 360, 60):
        r = math.radians(ang)
        p.ell(cx - 20 + math.cos(r) * 9.8, 50 + math.sin(r) * 10.8, 1, 1, IRON_L, z=sz + 0.6, rz=0.5)
    hx = cx + lean
    p.ell(hx, 24, 9, 10, RUST, z=0, rz=9)
    p.rect(hx - 9, 22, hx + 9, 31, RUST, z=0, d=9)
    p.ell(hx - 2, 20, 4, 5, RUST_L, z=5, rz=3)
    p.rect(hx - 7, 24, hx + 7, 26.5, dark, z=9.2, flat=True)
    p.rect(hx - 1, 24, hx + 1, 31, dark, z=9.3, flat=True)
    if eyes:
        for side in (-1, 1):
            p.ell(hx + side * 4, 25.2, 1.6, 0.9, (255, 70, 40, 255), z=9.5, rz=0.5)
    p.poly([(hx - 2, 14), (hx + 2, 14), (hx, 7)], IRON, z=0)
    return p


def gen_warden():
    W, H = 72, 88
    deaths = [finish(rotated(warden_pose(0, -20, (58, 52), eyes=False), 18, (36, 84)).img, W, H, seed=25)]
    d2 = Pen(W, H)
    body = warden_pose(0, -20, (58, 52), eyes=False).img.resize((W * S, int(H * 0.55) * S))
    d2.img.alpha_composite(body.rotate(-75, resample=Image.Resampling.BICUBIC), (0, int(H * 0.45) * S))
    deaths.append(finish(d2.img, W, H, seed=26))
    d3 = Pen(W, H)
    d3.ell(36, 84, 26, 3.5, (40, 30, 26, 255))
    d3.limb([(14, 82), (30, 80)], 3, BONE)
    d3.limb([(42, 83), (58, 79)], 3, BONE)
    d3.ell(36, 79, 12, 5, RUST)
    d3.ell(36, 78, 8, 3, RUST_L)
    d3.ell(20, 80, 9, 4, IRON)
    d3.ell(20, 80, 7, 3, WOOD)
    d3.ell(52, 78, 6, 5.5, RUST)
    d3.rect(47, 78, 57, 80, (12, 6, 6, 255))
    axe(d3, (40, 84), -8, 30)
    deaths.append(finish(d3.img, W, H, seed=27))
    _sheet8("warden.png", W, H, [
        (lambda: warden_pose(1, -75, (56, 52)), None),
        (lambda: warden_pose(-1, -65, (57, 50)), None),
        (lambda: warden_pose(0, -150, (58, 22)), None),
        (lambda: warden_pose(0, 110, (46, 56)), None),
        (lambda: warden_pose(0, -60, (56, 52), eyes=False, lean=3), ((255, 230, 200), 0.3)),
    ], deaths, seed=20)


# --- Bone Archer (64x72) ---------------------------------------------------------------------
def archer_pose(step=0, draw=0.0, eyes=True):
    p = Pen(64, 72)
    dark = (15, 10, 10, 255)
    for side in (-1, 1):
        zf, lift = _walk_leg(step, side, 4)
        p.limb([(32 + side * 4, 50, 0), (32 + side * 5, 60 - lift, zf * 0.6 + 1), (32 + side * 6, 70 - lift, zf)], 2.6, BONE)
        p.ell(32 + side * 7, 70.5 - lift, 2.2, 1.4, BONE_D, z=zf + 1.5, rz=3)
    p.poly([(20, 24), (44, 24), (47, 54), (42, 50), (38, 56), (32, 51), (26, 56), (22, 50), (17, 54)], HOOD_D, z=-4, d=8)
    p.limb([(32, 30, 2), (32, 50, 2)], 2.2, BONE_D)
    for i in range(4):
        y = 31 + i * 4
        p.limb([(25 + i * 0.6, y + 1.5, 3), (32, y, 6), (39 - i * 0.6, y + 1.5, 3)], 1.6, BONE)
    p.ell(32, 49, 6, 2.5, BONE_D, z=1, rz=4)
    p.poly([(25, 47), (39, 47), (37, 54), (27, 54)], HOOD, z=4, d=4)
    p.limb([(24, 28, 0), (18, 33, 4), (14, 36, 8)], 2.2, BONE)
    bow = [(13 - 4 * math.sin(t / 6 * math.pi), 18 + t * 3.6, 8) for t in range(7)]
    p.limb(bow, 2.0, (100, 66, 34, 255))
    sh = (20 + 14 * draw, 36, 8 - 5 * draw)
    p.limb([bow[0], sh, bow[-1]], 0.6, (220, 210, 190, 255))
    if draw > 0:
        p.limb([(12, 36, 8.5), sh], 1.1, (120, 84, 44, 255))
        p.poly([(9, 36), (13, 34.5), (13, 37.5)], (180, 180, 190, 255), z=8.5, flat=True)
        p.poly([(sh[0], 36), (sh[0] + 3, 34), (sh[0] + 3, 38)], (200, 60, 40, 255), z=sh[2], flat=True)
    p.limb([(40, 28, 0), (44 - 6 * draw, 34, 3), sh], 2.2, BONE)
    p.ell(32, 21, 9, 10, HOOD, z=0, rz=9)
    p.poly([(32, 8), (24, 16), (40, 16)], HOOD, z=-3)
    p.ell(32, 18, 7, 5, HOOD_L, z=3.5, rz=6)
    p.ell(32, 23, 6, 6.5, BONE, z=4, rz=4.5)
    for side in (-1, 1):
        p.ell(32 + side * 2.5, 22, 1.8, 1.8, dark, z=8.2, rz=0.8)
        if eyes:
            p.ell(32 + side * 2.5, 22, 0.9, 0.9, EYE_G, z=8.6, rz=0.5)
    p.poly([(31, 25), (33, 25), (32, 26.5)], dark, z=8.4, flat=True)
    for tx in (29.5, 31, 32.5, 34):
        p.rect(tx, 27, tx + 0.8, 28.4, BONE_D, z=8.1, flat=True)
    return p


def gen_archer():
    W, H = 64, 72
    deaths = [finish(rotated(archer_pose(0, 0, eyes=False), -30, (32, 70)).img, W, H, seed=105)]
    d2 = Pen(W, H)
    body = archer_pose(0, 0, eyes=False).img.resize((W * S, int(H * 0.5) * S))
    d2.img.alpha_composite(body.rotate(80, resample=Image.Resampling.BICUBIC), (0, int(H * 0.5) * S))
    deaths.append(finish(d2.img, W, H, seed=106))
    d3 = Pen(W, H)
    d3.ell(32, 69, 22, 3, HOOD_D)
    for a, b in [((14, 68), (28, 66)), ((26, 69), (44, 67)), ((38, 66), (52, 69)), ((20, 66), (30, 69))]:
        d3.limb([a, b], 2, BONE)
    d3.ell(42, 64, 5, 4.5, BONE)
    d3.ell(40.5, 64, 1.3, 1.3, (15, 10, 10, 255))
    d3.ell(43.5, 64, 1.3, 1.3, (15, 10, 10, 255))
    d3.limb([(8, 70), (20, 61), (34, 58)], 1.6, (100, 66, 34, 255))
    deaths.append(finish(d3.img, W, H, seed=107))
    _sheet8("archer.png", W, H, [
        (lambda: archer_pose(1), None),
        (lambda: archer_pose(-1), None),
        (lambda: archer_pose(0, 1.0), None),
        (lambda: archer_pose(0, 0.0), None),
        (lambda: archer_pose(0, 0, eyes=False), ((255, 255, 255), 0.35)),
    ], deaths, seed=100)


# --- Ashspinner (48x32) ----------------------------------------------------------------------
def spider_pose(phase=0, lift=0.0, fangs=0.0, eyes=True, flip=False):
    p = Pen(48, 32)
    by = 18 - lift * 6
    for side in (-1, 1):
        for i, a_deg in enumerate((35, 70, 110, 145)):
            a = math.radians(a_deg)
            sw = (1 if (i + phase) % 2 else -1) * 2.0
            sx, cz = math.sin(a), math.cos(a)
            hip = (24 + side * 3 * sx, by + 1, 3 * cz)
            knee = (24 + side * 12 * sx, by - 7 - lift * 4, 12 * cz + sw * 0.5)
            foot = (24 + side * 19 * sx, (31 - lift * 3) if not flip else by - 12, 19 * cz + sw)
            p.limb([hip, knee, foot], 1.6, CHITIN)
    p.ell(24, by - 4, 10, 8, CHITIN, z=-5, rz=10)
    p.ell(22, by - 7, 5, 3.5, CHITIN_L, z=-5, rz=5)
    for ex, ey in [(24, by - 6), (21, by - 2), (27, by - 2), (24, by + 1)]:
        p.ell(ex, ey, 1.4, 1.2, EMBER, z=-5, rz=1.4)
    p.ell(24, by + 4, 6, 4.5, CHITIN_L, z=5, rz=5)
    if eyes:
        for ex, ey in [(21.5, by + 3), (26.5, by + 3), (23, by + 2), (25, by + 2), (22.5, by + 4.5), (25.5, by + 4.5)]:
            p.ell(ex, ey, 0.9, 0.9, (255, 40, 30, 255), z=9.7, rz=0.5)
    for side in (-1, 1):
        p.limb([(24 + side * 2, by + 7, 9), (24 + side * (2 + fangs * 3), by + 10, 10)], 1.2, BONE)
    return p


def gen_spider():
    W, H = 48, 32
    d1 = Pen(W, H)
    d1.img.alpha_composite(spider_pose(0, eyes=False).img.rotate(180, resample=Image.Resampling.BICUBIC), (0, 4 * S))
    deaths = [finish(d1.img, W, H, seed=115)]
    d2 = Pen(W, H)
    d2.ell(24, 28, 14, 3, (90, 50, 20, 255))
    d2.img.alpha_composite(spider_pose(0, eyes=False, flip=True).img.rotate(180).resize((W * S, 20 * S)), (0, 12 * S))
    deaths.append(finish(d2.img, W, H, seed=116))
    d3 = Pen(W, H)
    d3.ell(24, 29, 16, 2.5, (70, 40, 20, 255))
    d3.ell(24, 27, 8, 3.5, CHITIN)
    for side in (-1, 1):
        for i in range(3):
            d3.limb([(24 + side * 5, 27), (24 + side * (9 + i * 2), 22 + i), (24 + side * (6 + i * 3), 20 + i)], 1.2, CHITIN_L)
    d3.ell(24, 26, 1.3, 1, (160, 70, 20, 255))
    deaths.append(finish(d3.img, W, H, seed=117))
    _sheet8("spider.png", W, H, [
        (lambda: spider_pose(0), None),
        (lambda: spider_pose(1), None),
        (lambda: spider_pose(0, lift=1.0, fangs=1.0), None),
        (lambda: spider_pose(1, lift=0.3, fangs=0.0), None),
        (lambda: spider_pose(0, eyes=False), ((255, 220, 200), 0.4)),
    ], deaths, seed=110)


# --- Gloom Brute (96x104) --------------------------------------------------------------------
def club(p, hand, angle, length=44, z=0.0):
    a = math.radians(angle)
    tip = (hand[0] + math.cos(a) * length * 0.8, hand[1] + math.sin(a) * length * 0.8)
    butt = (hand[0] - math.cos(a) * length * 0.2, hand[1] - math.sin(a) * length * 0.2)
    p.limb([butt, tip], 4, (96, 64, 36, 255), z=z)
    mid = (hand[0] + math.cos(a) * length * 0.55, hand[1] + math.sin(a) * length * 0.55)
    p.limb([mid, tip], 9, (110, 76, 42, 255), z=z + 0.1)
    for k in range(5):
        t = 0.6 + k * 0.08
        x, y = hand[0] + math.cos(a) * length * t, hand[1] + math.sin(a) * length * t
        side = 1 if k % 2 else -1
        p.ell(x - math.sin(a) * 4.5 * side, y + math.cos(a) * 4.5 * side, 2.4, 2.4, (150, 146, 140, 255), z=z + 0.2)


def brute_pose(step=0, club_hand=(80, 66), club_angle=-80, eyes=True, roar=0.0):
    W, H = 96, 104
    p = Pen(W, H)
    cx = 48
    iron = (80, 80, 88, 255)
    for side in (-1, 1):
        zf, lift = _walk_leg(step, side, 6)
        lift *= 1.5
        p.limb([(cx + side * 11, 72, 0), (cx + side * 14, 86 - lift, zf * 0.5 + 2), (cx + side * 14, 99 - lift, zf)], 11, HIDE_D)
        p.ell(cx + side * 14, 100 - lift, 7, 3.5, HIDE_D, z=zf + 3, rz=8)
    p.ell(cx, 52, 26, 24, HIDE, z=0, rz=18)
    for side in (-1, 1):
        p.ell(cx + side * 22, 34, 10, 8, HIDE_L, z=2, rz=9)
    p.ell(cx, 46, 20, 14, HIDE_L, z=5, rz=13)
    p.ell(cx, 64, 18, 10, HIDE, z=7, rz=12)
    p.limb([(cx - 14, 40, 13), (cx, 46, 17), (cx + 14, 40, 13)], 1.4, HIDE_D)
    lc = [(cx - 20, 70), (cx + 20, 70), (cx + 16, 84), (cx + 6, 80), (cx, 86), (cx - 6, 80), (cx - 16, 84)]
    p.poly(lc, FUR, z=-9, d=14)
    p.poly(lc, FUR, z=9, d=14)
    p.ell(cx, 70, 21, 2, (60, 40, 26, 255), z=9.5, rz=17)
    p.limb([(cx - 24, 38, 0), (cx - 32, 56, 4), (cx - 30, 74, 7)], 10, HIDE)
    p.ell(cx - 30, 77, 7, 6, HIDE_D, z=7.5, rz=6)
    p.rect(cx - 36, 64, cx - 24, 68, iron, z=6, d=6)
    p.limb([(cx - 30, 68, 8), (cx - 34, 78, 8), (cx - 30, 88, 8)], 1.2, (110, 110, 118, 255))
    hz = 8
    p.limb([(cx + 24, 38, 0), (cx + 33, 52, 4), (club_hand[0], club_hand[1], hz)], 10, HIDE)
    club(p, club_hand, club_angle, z=hz + 1)
    p.ell(club_hand[0], club_hand[1], 7, 6, HIDE_D, z=hz + 2, rz=6)
    p.rect(club_hand[0] - 6, club_hand[1] + 3, club_hand[0] + 6, club_hand[1] + 7, iron, z=hz + 1.5, d=6)
    p.ell(cx, 28, 11, 10, HIDE, z=8, rz=10)
    p.ell(cx, 24, 9, 5, HIDE_L, z=10, rz=8)
    p.rect(cx - 8, 25, cx + 8, 27, HIDE_D, z=17.5, flat=True)
    for side in (-1, 1):
        p.ell(cx + side * 4, 28, 2, 1.4, (20, 10, 5, 255), z=17.8, rz=1)
        if eyes:
            p.ell(cx + side * 4, 28, 1.2, 0.9, (255, 190, 60, 255), z=18.1, rz=0.6)
    p.ell(cx, 34, 5, 1.5 + roar * 3, (40, 12, 12, 255), z=17.6, rz=1.5)
    for side in (-1, 1):
        p.poly([(cx + side * 4, 35), (cx + side * 6, 35), (cx + side * 7, 29 - roar)], BONE, z=18, flat=True)
    return p


def gen_brute():
    W, H = 96, 104
    deaths = [finish(rotated(brute_pose(0, (82, 60), -20, eyes=False, roar=1.0), 15, (48, 100)).img, W, H, seed=125)]
    d2 = Pen(W, H)
    body = brute_pose(0, (82, 60), -20, eyes=False).img.resize((W * S, int(H * 0.55) * S))
    d2.img.alpha_composite(body.rotate(-80, resample=Image.Resampling.BICUBIC), (0, int(H * 0.45) * S))
    deaths.append(finish(d2.img, W, H, seed=126))
    d3 = Pen(W, H)
    d3.ell(48, 100, 40, 4, (70, 10, 8, 255))
    d3.ell(46, 95, 28, 8, HIDE)
    d3.ell(44, 92, 18, 5, HIDE_L)
    d3.ell(76, 96, 10, 7, HIDE)
    d3.limb([(20, 98), (10, 97)], 8, HIDE_D)
    d3.poly([(30, 100), (54, 100), (50, 92), (34, 92)], FUR)
    club(d3, (66, 100), -175, 40)
    deaths.append(finish(d3.img, W, H, seed=127))
    _sheet8("brute.png", W, H, [
        (lambda: brute_pose(1, (80, 66), -80), None),
        (lambda: brute_pose(-1, (81, 64), -70), None),
        (lambda: brute_pose(0, (78, 24), -120, roar=1.0), None),
        (lambda: brute_pose(0, (62, 68), 100, roar=0.6), None),
        (lambda: brute_pose(0, (80, 66), -60, eyes=False, roar=1.0), ((255, 200, 200), 0.35)),
    ], deaths, seed=120)


# ----------------------------------------------------------------------------------------------
# Thornbow - a repeating crossbow with a thorn-wood prod that throws three bolts at once
# ----------------------------------------------------------------------------------------------
THORNWOOD = (74, 52, 34, 255)
THORNWOOD_L = (116, 84, 52, 255)
THORN_G = (120, 255, 110, 255)


def _prod(p, cx, cy, half, bend, col=THORNWOOD, wid=4.0):
    """The bow limbs seen from behind: a shallow arc with thorns along it."""
    pts = [(cx + half * k, cy + bend * (k * k)) for k in np.linspace(-1, 1, 9)]
    p.limb(pts, wid, col)
    for i, (x, y) in enumerate(pts[1:-1:2]):
        p.poly([(x - 1.5, y - 1), (x + 1.5, y - 1), (x + (1 if i % 2 else -1) * 2, y - 6)], THORNWOOD_L)
    return pts[0], pts[-1]


def bow_frame(dx=0, dy=0, loaded=True, flash=0.0, pull=None):
    p = Pen(160, 100)
    nut = (88 + dx, 60 + dy)
    # stock from the bottom right up to the prod
    p.limb([(128 + dx, 112 + dy), (106 + dx, 80 + dy), (90 + dx, 48 + dy)], 11, THORNWOOD)
    p.limb([(126 + dx, 110 + dy), (104 + dx, 79 + dy), (89 + dx, 49 + dy)], 4, THORNWOOD_L)
    left, right = _prod(p, 88 + dx, 44 + dy, 40, 9 if loaded else 5)
    string_mid = pull if pull else (nut if loaded else (88 + dx, 47 + dy))
    p.limb([left, string_mid, right], 1.2, (210, 200, 170, 255))
    if loaded:
        for k in (-1, 0, 1):
            tip = (88 + dx + k * 9, 30 + dy + abs(k) * 2)
            p.limb([(nut[0] + k * 2, nut[1]), tip], 2.2, (96, 70, 40, 255))
            p.ell(tip[0], tip[1], 1.8, 2.4, THORN_G)
    if flash:
        p.ell(88 + dx, 30 + dy, 22 * flash, 12 * flash, (150, 255, 120, 255))
        p.ell(88 + dx, 30 + dy, 12 * flash, 7 * flash, (235, 255, 220, 255))
    p.ell(88 + dx, 44 + dy, 5, 4, IRON)                       # iron lock where prod meets stock
    p.limb([(hx + 28, 115) for hx in [112 + dx]] + [(110 + dx, 88 + dy)], 16, LEATHER)
    fist(p, 110 + dx, 86 + dy)
    if pull:                                                  # second hand drawing the string back
        p.limb([(40, 115), (pull[0] - 6, pull[1] + 8)], 14, LEATHER)
        fist(p, pull[0] - 4, pull[1] + 4, 0.8)
    return finish(p.img, 160, 100, shade=False, seed=32)


def gen_bow():
    sheet([bow_frame(), bow_frame(dy=-6, loaded=False, flash=1.0), bow_frame(dx=-8, dy=14, loaded=False, pull=(74, 74))], "w_bow.png")
    # pickup 32x24: the bow lying on its side
    p = Pen(32, 24)
    p.limb([(4, 15), (28, 13)], 2.6, THORNWOOD)
    p.limb([(20, 2), (17, 13), (20, 22)], 2.0, THORNWOOD_L)
    p.limb([(20, 2), (14, 13), (20, 22)], 0.6, (210, 200, 170, 255))
    for y in (11, 13, 15):
        p.limb([(14, y), (29, y - 1)], 0.8, (96, 70, 40, 255))
    p.ell(29, 12, 1.4, 1.4, THORN_G)
    finish(p.img, 32, 24, seed=44).save(os.path.join(SPR, "bow_pickup.png"))
    # thorn bolt seen head-on, 2 spin frames
    p = Pen(16, 16)
    for a in range(0, 360, 120):
        r = math.radians(a + 90)
        p.limb([(8, 8), (8 + math.cos(r) * 6, 8 + math.sin(r) * 6)], 1.4, (60, 120, 40, 255))
    p.ell(8, 8, 3, 3, THORNWOOD)
    p.ell(8, 8, 1.8, 1.8, THORN_G)
    b1 = finish(p.img, 16, 16, shade=False)
    sheet([b1, b1.rotate(60)], "thorn.png")


# ----------------------------------------------------------------------------------------------
# Pyre Bloater (64x72) - a swollen corpse with fire glowing through split skin
# ----------------------------------------------------------------------------------------------
BLOAT = (150, 138, 112, 255)
BLOAT_D = (102, 92, 74, 255)
BLOAT_L = (190, 178, 146, 255)
CRACK = (255, 150, 50, 255)
CRACK_HOT = (255, 236, 160, 255)


def bloater_pose(step=0, swell=0.0, eyes=True, arms_up=0.0):
    p = Pen(64, 72)
    g = 1.0 + swell * 0.18                                     # attack: it puffs up before bursting
    for side in (-1, 1):
        zf, lift = _walk_leg(step, side, 4)
        p.limb([(32 + side * 8, 54, 0), (32 + side * 9, 62 - lift, zf * 0.6), (32 + side * 9, 69 - lift, zf)], 6, BLOAT_D)
        p.ell(32 + side * 10, 70 - lift, 4, 2, BLOAT_D, z=zf + 1.5, rz=4.5)
    p.ell(32, 42, 20 * g, 18 * g, BLOAT_D, z=0, rz=16 * g)
    p.ell(31, 40, 18 * g, 16 * g, BLOAT, z=1, rz=15 * g)
    p.ell(27, 34, 9 * g, 7 * g, BLOAT_L, z=6, rz=8)
    # split seams glowing with fire (bright enough that finish() keeps them unshaded)
    hot = CRACK_HOT if swell > 0.5 else CRACK
    for (x0, y0, x1, y1, x2, y2) in [(22, 36, 28, 42, 25, 50), (38, 32, 35, 40, 40, 47), (30, 48, 34, 53, 31, 57)]:
        p.limb([(x0 * g + 32 * (1 - g), y0, 13 * g), (x1 * g + 32 * (1 - g), y1, 15 * g), (x2 * g + 32 * (1 - g), y2, 13 * g)],
               1.6 + swell * 1.6, hot)
    for side in (-1, 1):
        za = 3 * step * side
        hand_y = 48 - arms_up * 20
        p.limb([(32 + side * 17 * g, 30, 0), (32 + side * 22 * g, 40 - arms_up * 8, za + 2), (32 + side * 21 * g, hand_y, za + 4)], 4.5, BLOAT_D)
        p.ell(32 + side * 21 * g, hand_y, 3, 3, BLOAT, z=za + 4, rz=3)
    # small head sunk between the shoulders
    p.ell(32, 22, 7, 6.5, BLOAT, z=3, rz=6)
    p.ell(31, 20, 5, 3.5, BLOAT_L, z=5, rz=5)
    for side in (-1, 1):
        p.ell(32 + side * 3, 22, 1.8, 1.4, (30, 16, 10, 255), z=8.8, rz=0.6)
        if eyes:
            p.ell(32 + side * 3, 22, 1.1, 0.9, CRACK_HOT, z=9.2, rz=0.5)
    p.ell(32, 26, 2.5, 1.2 + swell * 1.5, (60, 20, 10, 255), z=8.6, rz=1.0)
    return p


def gen_bloater():
    # death: burst in fire, then the scattered remains
    d1 = Pen(64, 72)
    flames(d1, 32, 46, 30, 34, seed=150, n=11)
    d1.ell(32, 44, 14, 12, CRACK_HOT)
    d2 = Pen(64, 72)
    flames(d2, 32, 62, 22, 14, seed=151, n=8)
    for x, y, r in [(18, 64, 5), (44, 66, 6), (30, 68, 4), (52, 60, 3)]:
        d2.ell(x, y, r, r * 0.7, BLOAT_D)
    d3 = Pen(64, 72)
    d3.ell(32, 69, 26, 3.5, (40, 24, 14, 255))
    for x, y, r in [(16, 67, 5), (42, 68, 6), (30, 69, 4), (52, 67, 3)]:
        d3.ell(x, y, r, r * 0.6, BLOAT_D)
        d3.ell(x - 1, y - 1, r * 0.5, r * 0.3, BLOAT)
    d3.ell(36, 66, 1.5, 1, CRACK)
    deaths = [finish(d1.img, 64, 72, seed=152), finish(d2.img, 64, 72, seed=153), finish(d3.img, 64, 72, seed=154)]
    _sheet8("bloater.png", 64, 72, [
        (lambda: bloater_pose(1), None),
        (lambda: bloater_pose(-1), None),
        (lambda: bloater_pose(0, swell=0.6, arms_up=0.5), None),
        (lambda: bloater_pose(0, swell=1.0, arms_up=1.0), None),
        (lambda: bloater_pose(0, swell=0.3, eyes=False), ((255, 200, 160), 0.35)),
    ], deaths, seed=150)


# ----------------------------------------------------------------------------------------------
# The Cinder King (112x136) - final boss: blackened plate split by embers, a crown of fire,
# a tattered crimson mantle and a greatsword with a glowing edge
# ----------------------------------------------------------------------------------------------
PLATE = (54, 50, 56, 255)
PLATE_D = (32, 28, 34, 255)
PLATE_L = (92, 86, 94, 255)
MANTLE = (110, 22, 24, 255)
MANTLE_D = (66, 12, 16, 255)
GOLD_K = (200, 150, 60, 255)


def greatsword(p, hand, angle, length=62, z=0.0, hot=1.0):
    a = math.radians(angle)
    ca, sa = math.cos(a), math.sin(a)
    nx, ny = -sa, ca
    tip = (hand[0] + ca * length, hand[1] + sa * length)
    base = (hand[0] + ca * 6, hand[1] + sa * 6)
    p.limb([(hand[0] - ca * 9, hand[1] - sa * 9), base], 3, (60, 36, 20, 255), z=z)      # grip
    p.limb([(base[0] - nx * 9, base[1] - ny * 9), (base[0] + nx * 9, base[1] + ny * 9)], 3, GOLD_K, z=z + 0.2)  # guard
    blade = [(base[0] - nx * 4, base[1] - ny * 4), (base[0] + nx * 4, base[1] + ny * 4),
             (tip[0] + nx * 1.5, tip[1] + ny * 1.5), (tip[0] + ca * 5, tip[1] + sa * 5), (tip[0] - nx * 1.5, tip[1] - ny * 1.5)]
    p.poly(blade, PLATE_L, z=z, d=1.2)
    edge = CRACK_HOT if hot > 0.6 else CRACK
    p.limb([(base[0] + nx * 3, base[1] + ny * 3), (tip[0] + nx * 1, tip[1] + ny * 1)], 1.4, edge, z=z + 0.3)


def king_pose(step=0, sword_angle=60, hand=(84, 80), cast=0.0, eyes=True, lean=0):
    W, H = 112, 136
    p = Pen(W, H)
    cx = 56
    # mantle hanging behind
    p.poly([(cx - 22, 42), (cx + 22, 42), (cx + 28, 128), (cx + 14, 122), (cx + 4, 130), (cx - 8, 121), (cx - 20, 129), (cx - 28, 124)],
           MANTLE_D, z=-9, d=10)
    for side in (-1, 1):
        zf, lift = _walk_leg(step, side, 7)
        hip = (cx + side * 11, 86, 0)
        knee = (cx + side * 13, 106 - lift, zf * 0.5 + 2)
        foot = (cx + side * 13, 130 - lift, zf)
        p.limb([hip, knee], 11, PLATE_D)
        p.limb([knee, foot], 9, PLATE)
        p.ell(knee[0], knee[1], 6, 5, PLATE_L, z=knee[2] + 3, rz=4)
        p.ell(foot[0], foot[1] + 1, 8, 4, PLATE_D, z=zf + 3, rz=9)
    # torso: cuirass with ember seams
    p.poly([(cx - 21, 44), (cx + 21, 44), (cx + 17, 88), (cx - 17, 88)], PLATE, z=0, d=13)
    p.ell(cx + lean * 0.3, 56, 19, 14, PLATE_L, z=2, rz=12)
    p.ell(cx + lean * 0.3, 58, 15, 10, PLATE, z=6, rz=8)
    for pts in ([(cx - 8, 50), (cx - 4, 60), (cx - 9, 70)], [(cx + 7, 52), (cx + 3, 63), (cx + 8, 74)], [(cx - 2, 70), (cx + 2, 80)]):
        p.limb([(x, y, 13) for x, y in pts], 1.6, CRACK, z=13)
    p.ell(cx, 86, 18, 3, (60, 40, 20, 255), z=1.5, rz=13)                   # belt
    p.rect(cx - 3, 84, cx + 3, 89, GOLD_K, z=14, flat=True)
    tasset = [(cx - 16, 88), (cx + 16, 88), (cx + 18, 102), (cx - 18, 102)]
    p.poly(tasset, PLATE_D, z=0, d=12)
    # pauldrons
    for side in (-1, 1):
        p.ell(cx + side * 24, 44, 12, 9, PLATE_L, z=0.5, rz=10)
        p.ell(cx + side * 24, 46, 9, 6, PLATE, z=3, rz=7)
        p.poly([(cx + side * 30, 38), (cx + side * 34, 30), (cx + side * 26, 38)], PLATE_L, z=0)   # spikes
    # sword arm (viewer's right)
    hz = 10
    p.limb([(cx + 25, 50, 0), (cx + 30, 66, 4), (hand[0], hand[1], hz)], 8, PLATE)
    greatsword(p, hand, sword_angle, z=hz + 1, hot=0.3 + cast)
    p.ell(hand[0], hand[1], 5, 5, PLATE_D, z=hz + 1.5)
    # casting arm (viewer's left): flame cupped in the palm when casting
    lh = (cx - 34 - cast * 6, 74 - cast * 18)
    p.limb([(cx - 25, 50, 0), (cx - 31, 64, 4 + cast * 4), (lh[0], lh[1], 8 + cast * 6)], 8, PLATE)
    p.ell(lh[0], lh[1], 5, 5, PLATE_D, z=9 + cast * 6)
    if cast:
        flames(p, lh[0], lh[1] - 2, 14 * cast + 4, 18 * cast, seed=160, n=5, up=True, z=16)
    # head: horned helm, burning crown
    hx = cx + lean
    p.ell(hx, 30, 11, 12, PLATE, z=0, rz=10)
    p.rect(hx - 11, 28, hx + 11, 40, PLATE, z=0, d=10)
    p.ell(hx - 3, 26, 5, 5, PLATE_L, z=6, rz=4)
    p.rect(hx - 8, 31, hx + 8, 34, (14, 6, 6, 255), z=10.5, flat=True)       # visor slit
    if eyes:
        for side in (-1, 1):
            p.ell(hx + side * 4.5, 32.5, 2, 1.2, CRACK_HOT, z=10.8, rz=0.5)
    for side in (-1, 1):
        p.limb([(hx + side * 10, 24), (hx + side * 17, 16), (hx + side * 16, 6)], 3, BONE)
    p.ell(hx, 19, 10, 3, GOLD_K, z=0, rz=9)
    flames(p, hx, 19, 18, 16, seed=161, n=5, up=True)
    return p


def gen_king():
    d1 = king_pose(0, 110, (80, 98), eyes=False)
    deaths = [finish(rotated(d1, -8, (56, 130)).img, 112, 136, seed=170)]
    d2 = Pen(112, 136)
    body = king_pose(0, 150, (80, 100), eyes=False).img.resize((112 * S, 84 * S))
    d2.img.alpha_composite(rotated_img(body, 75), (0, 52 * S))
    flames(d2, 56, 128, 70, 26, seed=171, n=9, up=True)
    deaths.append(finish(d2.img, 112, 136, seed=171))
    d3 = Pen(112, 136)
    d3.ell(56, 131, 44, 5, (36, 24, 18, 255))
    for x, y, r in [(36, 128, 9), (60, 129, 12), (80, 128, 8), (48, 125, 6)]:
        d3.ell(x, y, r, r * 0.5, PLATE_D)
        d3.ell(x - 1, y - 1, r * 0.6, r * 0.3, PLATE)
    d3.limb([(20, 131), (92, 125)], 3, PLATE_L)                                 # the fallen sword
    d3.ell(70, 124, 8, 2.5, GOLD_K)                                             # the crown
    flames(d3, 70, 124, 10, 7, seed=172, n=3, up=True)
    deaths.append(finish(d3.img, 112, 136, seed=172))
    _sheet8("king.png", 112, 136, [
        (lambda: king_pose(1, 70, (84, 82)), None),
        (lambda: king_pose(-1, 64, (85, 80)), None),
        (lambda: king_pose(0, -100, (82, 34), cast=1.0, lean=-2), None),
        (lambda: king_pose(0, 150, (66, 96), cast=0.4, lean=3), None),
        (lambda: king_pose(0, 80, (84, 82), eyes=False), ((255, 210, 170), 0.35)),
    ], deaths, seed=160)
    # the king's fire: a bigger, redder bolt (2 frames, 24x24)
    frames = []
    for f in range(2):
        p = Pen(24, 24)
        for r, col in [(11, FIRE[3]), (9, FIRE[2]), (6.5, FIRE[1]), (3.5, FIRE[0])]:
            p.ell(12, 12, r * (1.0 if f == 0 else 0.9), r * (0.9 if f == 0 else 1.0), col)
        frames.append(finish(p.img, 24, 24, shade=False, outline=False))
    sheet(frames, "kingfire.png")
    rng = np.random.default_rng(171)
    t = tt(2.2)
    clank = sum(np.sin(2 * np.pi * f * t) * env(t, 0.001, 0.2 + i * 0.08) for i, f in enumerate([180, 271, 404, 611]))
    save_wav("king_sight.wav", growl(2.2, 52, 38, 0.45) + clank * 0.35 + lowpass(rng.normal(0, 1, len(t)), 0.05) * env(t, 0.3, 0.8) * 0.5)
    save_wav("king_pain.wav", growl(0.6, 72, 58, 0.4) + clank[:int(SR * 0.6)] * 0.5)
    t = tt(3.0)
    save_wav("king_death.wav", growl(3.0, 60, 22, 0.5) + lowpass(rng.normal(0, 1, len(t)), 0.04) * env(t, 0.5, 1.2) * 0.8)


def gen_sounds3():
    rng = np.random.default_rng(91)
    t = tt(1.2)
    bubbles = sum(np.sin(2 * np.pi * rng.uniform(120, 260) * t) * env(np.maximum(t - s, 0), 0.005, 0.05) * (t > s)
                  for s in rng.uniform(0, 1.0, 14))
    save_wav("bloater_sight.wav", growl(1.2, 75, 55, 0.7) + bubbles * 0.35)
    t = tt(0.9)
    save_wav("bloater_death.wav", growl(0.9, 90, 40, 0.75) + lowpass(rng.normal(0, 1, len(t)), 0.2) * env(t, 0.01, 0.15) * 0.6)


# ----------------------------------------------------------------------------------------------
# Music - one slow, seamlessly looping dark piece per level (additive synthesis, no samples)
# ----------------------------------------------------------------------------------------------
def _midi(n):
    return 440.0 * 2 ** ((n - 69) / 12.0)


def _voice(f, d, harm, vib=0.004, vib_hz=4.5, attack=1.5, release=2.0, phase=0.0):
    """One sustained tone: harmonics [(multiple, amp)], soft attack/release, gentle vibrato."""
    t = tt(d)
    v = 1 + vib * np.sin(2 * np.pi * vib_hz * t + phase)
    ph = 2 * np.pi * f * np.cumsum(v) / SR
    x = sum(a * np.sin(k * ph + phase * k) for k, a in harm)
    e = np.minimum(1, t / attack) * np.minimum(1, (d - t) / release)
    return x * np.clip(e, 0, 1)


def _bell(f, d=6.0):
    t = tt(d)
    parts = [(0.5, 0.6, 2.2), (1.0, 1.0, 1.6), (1.19, 0.5, 1.0), (1.5, 0.35, 0.8), (2.0, 0.4, 0.6), (2.74, 0.2, 0.35)]
    return sum(a * np.sin(2 * np.pi * f * k * t) * env(t, 0.004, dec) for k, a, dec in parts)


def _music(name, length, chords, harm, root_oct, bell_notes, bell_every, rng, wind=0.15, pulse=None):
    """chords: list of MIDI-note tuples, each lasting length/len(chords) seconds."""
    tail = 6.0
    buf = np.zeros(int(SR * (length + tail)))

    def add(x, at):
        i = int(SR * at)
        buf[i:i + len(x)] += x[:len(buf) - i]

    step = length / len(chords)
    for ci, ch in enumerate(chords):
        for vi, n in enumerate(ch):
            for det in (-0.0025, 0.0025):     # two slightly detuned voices per note = choir width
                add(_voice(_midi(n) * (1 + det), step + 2.5, harm, phase=rng.uniform(0, 6.28),
                           vib_hz=rng.uniform(3.8, 5.2)) * (0.9 if vi == 0 else 0.55), ci * step)
        add(_voice(_midi(ch[0] - 12 * root_oct), step + 2.5, [(1, 1.0), (2, 0.3)], vib=0.0) * 0.9, ci * step)
    for i in range(int(length // bell_every)):
        add(_bell(_midi(bell_notes[i % len(bell_notes)])) * 0.7, i * bell_every + 0.5)
    if pulse:                                 # slow heartbeat drum: (interval, midi)
        every, n = pulse
        for i in range(int(length // every)):
            t = tt(0.6)
            add(np.sin(2 * np.pi * _midi(n) * t * np.exp(-t * 3)) * env(t, 0.003, 0.18) * 0.9, i * every)
    n = int(SR * length)
    loop = buf[:n].copy()
    loop[:len(buf) - n] += buf[n:]            # wrap the overhang round: seamless loop
    if wind:
        w = rng.normal(0, 1, n)
        w = np.convolve(np.concatenate([w[-63:], w]), np.ones(64) / 64, mode="valid")  # circular: loops cleanly
        w *= 0.6 + 0.4 * np.sin(2 * np.pi * np.arange(n) / n * 3)
        loop += w / np.abs(w).max() * np.abs(loop).max() * wind
    save_wav(name, loop)


def gen_music():
    rng = np.random.default_rng(77)
    choir = [(1, 1.0), (2, 0.45), (3, 0.25), (4, 0.12), (5, 0.08), (6, 0.04)]
    organ = [(1, 1.0), (2, 0.7), (3, 0.5), (4, 0.35), (6, 0.2), (8, 0.15)]
    glass = [(1, 1.0), (2, 0.15), (3, 0.3), (5, 0.12)]
    # The Ashgate: D minor, choir. Dm - Bb - Gm - A
    _music("music1.wav", 32.0, [(50, 57, 62, 65), (46, 53, 58, 62), (43, 50, 55, 58), (45, 52, 57, 61)],
           choir, 1, [38, 38, 41, 37], 8.0, rng)
    # The Cinder Abbey: E phrygian, organ and tolling bells. Em - F - Em - Dm - C - F
    _music("music2.wav", 36.0, [(52, 59, 64, 67), (53, 60, 65, 69), (52, 59, 64, 67), (50, 57, 62, 65),
                                (48, 55, 60, 64), (53, 60, 65, 69)], organ, 1, [40, 40, 45], 6.0, rng, wind=0.08)
    # The Hollow Spire: C# minor, thin and cold, with a slow heartbeat. C#m - A - F#m - G#sus
    _music("music3.wav", 32.0, [(49, 61, 64, 68), (45, 61, 64, 69), (42, 57, 61, 66), (44, 56, 61, 63)],
           glass, 1, [73, 68, 71, 66], 4.0, rng, wind=0.22, pulse=(2.0, 33))
    # The Ember Throne: F minor, choir over organ. Fm - Db - Bbm - C
    _music("music4.wav", 32.0, [(53, 60, 65, 68), (49, 56, 61, 65), (46, 53, 58, 61), (48, 55, 60, 64)],
           [(k, (a + b) / 2) for (k, a), (_, b) in zip(choir, organ)], 1, [41, 41, 44, 40], 8.0, rng, wind=0.12, pulse=(4.0, 29))
    # The Cinder King: driving, eight short chords and a war-drum on every beat
    _music("music_boss.wav", 16.0, [(53, 60, 65, 68), (53, 60, 65, 68), (49, 56, 61, 65), (51, 58, 63, 67),
                                    (46, 53, 58, 61), (48, 55, 60, 64), (49, 56, 61, 65), (48, 55, 60, 64)],
           organ, 1, [41, 48], 2.0, rng, wind=0.0, pulse=(0.5, 29))


if __name__ == "__main__":
    SECTIONS = {"music": [gen_music], "bow": [gen_bow], "bloater": [gen_bloater, gen_sounds3], "king": [gen_king]}
    if sys.argv[1:] and all(a in SECTIONS for a in sys.argv[1:]):   # e.g. gen_assets.py bow bloater
        for a in sys.argv[1:]:
            for f in SECTIONS[a]:
                f()
        print("generated", " ".join(sys.argv[1:]))
        sys.exit()
    dl = sys.argv[1] if len(sys.argv) > 1 else None
    if dl:
        gen_textures(dl)
    gen_ghoul()
    gen_wisp()
    gen_warden()
    gen_weapons()
    gen_items()
    gen_archer()
    gen_spider()
    gen_brute()
    gen_extras()
    gen_sounds()
    gen_sounds2()
    gen_bow()
    gen_bloater()
    gen_sounds3()
    gen_king()
    gen_music()
    print("assets generated")
