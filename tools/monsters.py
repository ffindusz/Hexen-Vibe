"""Depth-aware monster drawing for 'Ashen Vigil'.

Each monster pose is built from primitives with a depth value z (+z points out of the monster's
front, towards the viewer in the front view). Pen.render(theta) rotates the pose around the
vertical axis and paints back-to-front, so one pose function yields all 8 view directions.
"""
import math
import os

from PIL import Image, ImageDraw

S = 4  # supersampling factor


class Pen:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.cx = w / 2.0
        self.prims = []
        self.theta = 0.0
        self._img = None

    # -- recording ---------------------------------------------------------------------------
    def ell(self, cx, cy, rx, ry, col, z=0.0, rz=None):
        """Ellipsoid seen side-on: rx = half width, rz = half depth (defaults to rx)."""
        self.prims.append(("ell", (cx, cy, z, rx, ry, rx if rz is None else rz), col))
        self._img = None

    def poly(self, pts, col, z=0.0, d=None, flat=False, anchor=None):
        """Polygon. By default it keeps facing the viewer (a volume like a cloak) and narrows to
        half-thickness d in profile; flat=True projects every vertex (surface details)."""
        pts3 = [(p[0], p[1], p[2] if len(p) > 2 else z) for p in pts]
        self.prims.append(("poly", (pts3, d, flat, anchor), col))
        self._img = None

    def limb(self, pts, wid, col, z=0.0):
        pts3 = [(p[0], p[1], p[2] if len(p) > 2 else z) for p in pts]
        self.prims.append(("limb", (pts3, wid), col))
        self._img = None

    def rect(self, x0, y0, x1, y1, col, z=0.0, d=None, flat=False):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col, z, d, flat)

    def paste(self, other, ox=0, oy=0):
        self.prims.append(("img", (other.img, ox, oy), None))
        self._img = None

    # -- rendering ---------------------------------------------------------------------------
    @property
    def img(self):
        if self._img is None:
            self._img = self.render(self.theta)
        return self._img

    @img.setter
    def img(self, v):
        self._img = v

    def render(self, theta):
        t = math.radians(theta)
        c, s = math.cos(t), math.sin(t)

        def proj(x, z):
            X = x - self.cx
            return self.cx + X * c + z * s, round(-X * s + z * c, 3)

        items = []
        for i, (kind, data, col) in enumerate(self.prims):
            if kind == "ell":
                cx, cy, z, rx, ry, rz = data
                px, dep = proj(cx, z)
                rxp = max(0.3, math.sqrt((rx * c) ** 2 + (rz * s) ** 2))
                items.append((dep, i, kind, (px, cy, rxp, ry), col))
            elif kind == "limb":
                pts, wid = data
                pp = [proj(x, z) for x, _, z in pts]
                dep = round(sum(q[1] for q in pp) / len(pp), 3)
                items.append((dep, i, kind, ([(q[0], p[1]) for q, p in zip(pp, pts)], wid), col))
            elif kind == "poly":
                pts, d, flat, anchor = data
                if flat:
                    pp = [proj(x, z) for x, _, z in pts]
                    pts2 = [(q[0], p[1]) for q, p in zip(pp, pts)]
                    dep = round(sum(q[1] for q in pp) / len(pp), 3)
                else:
                    xa = anchor if anchor is not None else sum(p[0] for p in pts) / len(pts)
                    za = sum(p[2] for p in pts) / len(pts)
                    ax, dep = proj(xa, za)
                    hw = max(abs(p[0] - xa) for p in pts) or 1.0
                    dd = hw if d is None else d
                    k = math.sqrt(c * c + (dd / hw) ** 2 * s * s)
                    pts2 = [(ax + (p[0] - xa) * k, p[1]) for p in pts]
                items.append((dep, i, kind, pts2, col))
            else:
                items.append((0.0, i, kind, data, col))
        items.sort(key=lambda it: (it[0], it[1]))

        img = Image.new("RGBA", (self.w * S, self.h * S), (0, 0, 0, 0))
        dr = ImageDraw.Draw(img)
        for _, _, kind, data, col in items:
            if kind == "ell":
                cx, cy, rx, ry = data
                dr.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=col)
            elif kind == "limb":
                pts, wid = data
                dr.line([(x * S, y * S) for x, y in pts], fill=col, width=max(1, int(wid * S)), joint="curve")
                r = wid / 2
                for x, y in pts:
                    dr.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=col)
            elif kind == "poly":
                dr.polygon([(x * S, y * S) for x, y in data], fill=col)
            else:
                im, ox, oy = data
                img.alpha_composite(im, (int(ox * S), int(oy * S)))
        return img


def dir_sheet(path, W, H, poses, deaths, seed, finish, tint):
    """8x8 sheet: row r = view rotated r*45 degrees; columns = 5 rotating frames + 3 death frames.
    poses: list of (pen_factory, tint_args_or_None). deaths: 3 finished front-view images."""
    out = Image.new("RGBA", (W * 8, H * 8), (0, 0, 0, 0))
    for r in range(8):
        for i, (factory, tn) in enumerate(poses):
            pen = factory()
            pen.theta = r * 45.0
            im = finish(pen.img, W, H, seed=seed + i)
            if tn:
                im = tint(im, *tn)
            out.paste(im, (i * W, r * H))
        for j, im in enumerate(deaths):
            out.paste(im, ((5 + j) * W, r * H))
    out.save(path)
