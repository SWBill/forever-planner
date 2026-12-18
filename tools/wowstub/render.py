"""Draws the stand-in game's frames to a PNG, with the addon's real images and fonts, so layouts can be
checked without the game. Approximate: game fonts are swapped for DejaVu, and there is no clipping
except for scroll areas and frames that clip their children."""
import os
from PIL import Image, ImageFont, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.normpath(os.path.join(HERE, "..", "..", "addon", "ForeverLegacyPlanner"))
SUBST = {"FRIZQT__": "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
         "ARIALN": "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed.ttf",
         "MORPHEUS": "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
         "skurri": "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf"}

def font_file(path):
    p = str(path).replace("\\", "/")
    if "Interface/AddOns/ForeverLegacyPlanner/" in p:
        return os.path.join(ADDON, p.split("Interface/AddOns/ForeverLegacyPlanner/")[1])
    for k, v in SUBST.items():
        if k in p: return v
    return SUBST["FRIZQT__"]

_fonts = {}
def get_font(path, size, scale=1.0):
    key = (str(path), round(size * scale * 4))
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(font_file(path), max(4, round(size * scale)))
    return _fonts[key]

# Metrics in the frame's own units: measure at 4x for accuracy, then divide.
def measure(path, size, text):
    text = strip(str(text))
    if not text: return 0
    f = get_font(path, size, 4)
    return f.getlength(text) / 4

def wrap(path, size, text, width):
    text = strip(str(text)); words = text.split(" "); lines = []; cur = ""
    for w in words:
        t = (cur + " " + w) if cur else w
        if measure(path, size, t) <= width or not cur: cur = t
        else: lines.append(cur); cur = w
    lines.append(cur)
    return lines

def lines(path, size, text, width):
    return len(wrap(path, size, text, width))

def strip(t):
    import re
    return re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", t)

_imgs = {}
def image(path):
    p = str(path).replace("\\", "/")
    if "Interface/AddOns/ForeverLegacyPlanner/" not in p: return None
    f = os.path.join(ADDON, p.split("Interface/AddOns/ForeverLegacyPlanner/")[1])
    if f not in _imgs:
        _imgs[f] = Image.open(f).convert("RGBA") if os.path.exists(f) else None
    return _imgs[f]

class Layout:
    """Works out rectangles (left, bottom, right, top) in the root frame's units, y up."""
    def __init__(self, lua, root):
        self.lua, self.root, self.cache = lua, root, {}
    def size(self, o):
        w, h = o.w or 0, o.h or 0
        if o.kind == "FontString" and o.font:
            tw = measure(o.font[1], o.font[2], o.text or "")
            if not w: w = tw
            n = len(wrap(o.font[1], o.font[2], o.text or "", w)) if (o.wrap and o.w) else 1
            if not h: h = n * o.font[2] * 1.2
        return w, h
    def rect(self, o):
        u = o.uid
        if u not in self.cache: self.cache[u] = self._rect(o)
        return self.cache[u]
    def anchor(self, r, point):
        l, b, rr, t = r
        x = {"LEFT": l, "RIGHT": rr}.get(next((p for p in ("LEFT", "RIGHT") if p in point), ""), (l + rr) / 2)
        y = {"TOP": t, "BOTTOM": b}.get(next((p for p in ("TOP", "BOTTOM") if p in point), ""), (b + t) / 2)
        return x, y
    def _rect(self, o):
        if o.uid == self.root.uid:
            return (0, 0, o.w, o.h)
        parent = o.parent
        prect = self.rect(parent) if parent else (0, 0, 1920, 1080)
        if o.all:
            rel = parent if o.all is True else o.all
            return self.rect(rel)
        w, h = self.size(o)
        pts = list(o.points.values()) if o.points else []
        if not pts:
            return (prect[0], prect[3] - h, prect[0] + w, prect[3])
        L = R = T = B = None; cx = cy = None
        for p in pts:
            args = list(p.values())
            point = args[0]; rel = parent; rp = point; x = y = 0
            rest = args[1:]
            if rest and not isinstance(rest[0], (int, float)):
                rel = rest[0]; rest = rest[1:]
                if rest and isinstance(rest[0], str): rp = rest[0]; rest = rest[1:]
            if rest: x = rest[0]
            if len(rest) > 1: y = rest[1]
            rr = self.rect(rel) if rel is not None else prect
            ax, ay = self.anchor(rr, rp); ax += x; ay += y
            if "LEFT" in point: L = ax
            elif "RIGHT" in point: R = ax
            else: cx = ax
            if "TOP" in point: T = ay
            elif "BOTTOM" in point: B = ay
            else: cy = ay
        if L is None and R is None: L = (cx if cx is not None else prect[0]) - w / 2
        if L is None: L = R - w
        if R is None: R = L + w
        if T is None and B is None: T = (cy if cy is not None else prect[3]) + h / 2
        if T is None: T = B + h
        if B is None: B = T - h
        return (L, B, R, T)

LAYERS = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3}

def render(lua, root, out, px=1.0, bg=(5, 8, 12)):
    lay = Layout(lua, root)
    W, H = int(root.w * px), int(root.h * px)
    img = Image.new("RGBA", (W, H), bg + (255,))
    def to_px(r):
        l, b, rr, t = r
        return (l * px, (root.h - t) * px, rr * px, (root.h - b) * px)
    def draw_region(o, clip):
        r = to_px(lay.rect(o))
        x0, y0, x1, y1 = [round(v) for v in r]
        if x1 - x0 < 1 or y1 - y0 < 1: return
        if o.kind == "Texture":
            col = o.vcolor
            if o.color:
                c = o.color; a = c[4] if c[4] is not None else 1
                tile = Image.new("RGBA", (x1 - x0, y1 - y0), (int(c[1]*255), int(c[2]*255), int(c[3]*255), int(a*255)))
            else:
                src = image(o.texture) if o.texture else None
                if src is None: return
                tc = list(o.texcoord.values()) if o.texcoord else [0, 1, 0, 1]
                sw, sh = src.size
                u0, u1, v0, v1 = tc[0], tc[1], tc[2], tc[3]
                flip = u0 > u1
                a0, a1 = min(u0, u1), max(u0, u1)
                crop = src.crop((round(a0 * sw), round(v0 * sh), max(round(a0*sw)+1, round(a1 * sw)), max(round(v0*sh)+1, round(v1 * sh))))
                if flip: crop = crop.transpose(Image.FLIP_LEFT_RIGHT)
                if o.rotation: crop = crop.rotate(o.rotation * 57.2958, expand=False)
                tile = crop.resize((x1 - x0, y1 - y0), Image.BILINEAR)
                if col:
                    r_, g_, b_ = col[1], col[2], col[3]; a_ = col[4] if col[4] is not None else 1
                    pr, pg, pb, pa = tile.split()
                    pr = pr.point(lambda v: int(v * r_)); pg = pg.point(lambda v: int(v * g_)); pb = pb.point(lambda v: int(v * b_))
                    pa = pa.point(lambda v: int(v * a_))
                    tile = Image.merge("RGBA", (pr, pg, pb, pa))
            if (o.alpha or 1) < 1:
                pa = tile.split()[3].point(lambda v: int(v * o.alpha)); tile.putalpha(pa)
            paste(tile, x0, y0, clip)
        elif o.kind == "FontString" and o.font and o.text:
            c = o.tcolor or {1: 1, 2: 1, 3: 1, 4: 1}
            color = (int(c[1]*255), int(c[2]*255), int(c[3]*255), int((c[4] if c[4] is not None else 1)*255))
            f = get_font(o.font[1], o.font[2], px)
            text = strip(str(o.text))
            ls = wrap(o.font[1], o.font[2], text, o.w) if (o.wrap and o.w) else [text]
            layer = Image.new("RGBA", img.size, (0, 0, 0, 0)); d = ImageDraw.Draw(layer)
            lh = o.font[2] * 1.2 * px
            fw = (x1 - x0)
            for i, line in enumerate(ls):
                tw = f.getlength(line)
                j = o.justifyH
                tx = x0 + (fw - tw) / 2 if j == "CENTER" else (x1 - tw if j == "RIGHT" else x0)
                d.text((tx, y0 + i * lh), line, font=f, fill=color)
            if clip: layer = layer.crop(clip); paste(layer, clip[0], clip[1], None)
            else: img.alpha_composite(layer)
    def paste(tile, x, y, clip):
        if clip:
            cx0, cy0, cx1, cy1 = clip
            l, t = max(x, cx0), max(y, cy0); r, b = min(x + tile.width, cx1), min(y + tile.height, cy1)
            if r <= l or b <= t: return
            tile = tile.crop((l - x, t - y, r - x, b - y)); x, y = l, t
        if x < 0 or y < 0:
            tile = tile.crop((max(0, -x), max(0, -y), tile.width, tile.height)); x, y = max(0, x), max(0, y)
        img.alpha_composite(tile, (int(x), int(y)))
    def walk(o, clip):
        if not o.shown: return
        kids = list(o.children.values()) if o.children else []
        regions = [k for k in kids if k.kind in ("Texture", "FontString")]
        frames = [k for k in kids if k.kind not in ("Texture", "FontString")]
        myclip = clip
        if o.kind == "ScrollFrame" or o.clips:
            r = [round(v) for v in to_px(lay.rect(o))]
            myclip = (max(r[0], clip[0]) if clip else r[0], max(r[1], clip[1]) if clip else r[1],
                      min(r[2], clip[2]) if clip else r[2], min(r[3], clip[3]) if clip else r[3])
        for k in sorted(regions, key=lambda k: LAYERS.get(k.layer or "ARTWORK", 2)):
            if k.shown: draw_region(k, myclip)
        for k in sorted(frames, key=lambda k: k.level or 0):
            if o.kind == "ScrollFrame" and o.scrollChild and k.uid == o.scrollChild.uid:
                # the scroll child moves up by the scroll offset
                walk_offset(k, myclip, o.vscroll or 0)
            else:
                walk(k, myclip)
    def walk_offset(child, clip, off):
        # shift: temporarily move the child's rect up by `off`
        r = lay.rect(child)
        lay.cache[child.uid] = (r[0], r[1] + off, r[2], r[3] + off)
        # descendants were cached relative to the old rect; clear their cache
        def clear(o):
            for k in (o.children.values() if o.children else []):
                lay.cache.pop(k.uid, None)
                clear(k)
        clear(child)
        walk(child, clip)
    walk(root, None)
    img.convert("RGB").save(out)
    return out
