"""fent / fentoy brand asset generator.

Draws the fern-leaf logo and wordmark procedurally (no external art needed) and
writes every icon / theme asset used by the fentoy rebrand of Ventoy.

Editions:
  fentoy  - standard edition. "fent" in green, "oy" in yellow, forest/lake
            background (download (3).jfif).
  fent    - Billie edition. all-green "fent" wordmark, Billie Eilish photo
            background.

Usage:
  python brand.py                 # render previews into assets/
  python brand.py build [edition] # write out/<edition>/...
  python brand.py all             # both editions
"""
import math
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "assets")
OUT = os.path.join(HERE, "out")
ROOT = os.path.dirname(HERE)
os.makedirs(ASSETS, exist_ok=True)

# Brand palette
EMERALD = (16, 185, 129)
GREEN = (34, 197, 94)
BRIGHT = (74, 222, 128)
LIME = (163, 230, 53)
DEEP = (5, 46, 25)
DARK = (6, 24, 16)
INK = (240, 253, 244)

GREEN_STOPS = [(0.0, (190, 242, 100)), (0.32, (74, 222, 128)), (0.68, (34, 197, 94)), (1.0, (5, 150, 105))]
YELLOW_STOPS = [(0.0, (254, 249, 195)), (0.30, (253, 224, 71)), (0.68, (250, 204, 21)), (1.0, (217, 150, 6))]
LEAF_STOPS = [(0.0, (190, 242, 100)), (0.35, (74, 222, 128)), (0.72, (34, 197, 94)), (1.0, (5, 150, 105))]

BILLIE_PHOTO = r"C:\Users\olive\Downloads\billie-eilish-7680x5120-9783.jpg"
FOREST_PHOTO = r"C:\Users\olive\Downloads\download (3).jfif"


def lerp(a, b, t):
    return int(round(a + (b - a) * t))


def vgrad_image(size, stops):
    """Vertical gradient RGB image. stops: list of (pos0..1, (r,g,b))."""
    w, h = size
    col = Image.new("RGB", (1, h))
    px = col.load()
    for y in range(h):
        t = y / max(1, h - 1)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                u = (t - p0) / max(1e-9, p1 - p0)
                px[0, y] = (lerp(c0[0], c1[0], u), lerp(c0[1], c1[1], u), lerp(c0[2], c1[2], u))
                break
    return col.resize((w, h))


# ---------------------------------------------------------------------------
# Fern silhouette
# ---------------------------------------------------------------------------
def fern_mask(size, tilt=22.0, margin=0.05, n_pairs=15, angle_base=52.0, angle_tip=28.0,
              len_w=0.355, halfw=0.0112, pinch=0.55, curl=0.14, bow=0.055):
    """Return an L mask (size x size) containing a fern frond silhouette."""
    ss = 3
    W = size * ss
    canvas = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(canvas)

    H = W
    cx = W / 2.0

    def curve(t):
        """Rachis centerline: base (t=0) to tip (t=1)."""
        y = H * (0.965 - 0.90 * t)
        x = cx + W * bow * math.sin(math.pi * (t * 0.92)) - W * 0.03 * t
        return x, y

    max_len = W * len_w
    base_w = W * 0.026

    def pinna(t, side, length_scale=1.0, width_scale=1.0):
        bx, by = curve(t)
        prof = math.sin(math.pi * (t ** 0.80)) ** 0.80
        prof = max(0.10, prof)
        L = max_len * prof * length_scale
        ang_deg = angle_tip + (angle_base - angle_tip) * (1.0 - t) ** 1.2
        ang = math.radians(ang_deg)
        dx = side * math.cos(ang)
        dy = -math.sin(ang)
        px_, py_ = -dy, dx
        maxw = W * halfw * (0.45 + 0.75 * prof) * width_scale
        steps = 16
        upper = []
        lower = []
        for i in range(steps + 1):
            s = i / steps
            c = curl * s * s
            ux = dx * math.cos(c) - dy * math.sin(c)
            uy = dx * math.sin(c) + dy * math.cos(c)
            x = bx + ux * L * s + side * W * 0.010 * s * s
            y = by + uy * L * s
            w = maxw * (math.sin(math.pi * (s ** pinch)) ** 0.9) if 0 < s < 1 else 0.0
            w = max(w, 0.0)
            upper.append((x + px_ * w, y + py_ * w))
            lower.append((x - px_ * w, y - py_ * w))
        d.polygon(upper + lower[::-1], fill=255)

    for i in range(n_pairs):
        t = 0.07 + 0.86 * (i / (n_pairs - 1))
        for side in (-1, 1):
            pinna(t, side)

    prev = None
    for i in range(0, 141):
        t = i / 140.0
        x, y = curve(t)
        w = base_w * (1.30 * (1 - t) + 0.10) * 0.40
        if prev is not None:
            d.line([prev, (x, y)], fill=255, width=max(1, int(w * 2)))
            d.ellipse((x - w, y - w, x + w, y + w), fill=255)
        prev = (x, y)

    rot = canvas.rotate(-tilt, resample=Image.BICUBIC, expand=False, center=(cx, H * 0.52))
    bbox = rot.getbbox()
    rot = rot.crop(bbox)
    bw, bh = rot.size
    target = W * (1.0 - 2 * margin)
    sc = min(target / bw, target / bh)
    rot = rot.resize((max(1, int(bw * sc)), max(1, int(bh * sc))), Image.LANCZOS)
    out = Image.new("L", (W, W), 0)
    out.paste(rot, ((W - rot.width) // 2, (W - rot.height) // 2))
    return out.resize((size, size), Image.LANCZOS)


def fern_logo(size, stops=None, glow=False):
    """RGBA fern leaf logo with green gradient fill."""
    stops = stops or LEAF_STOPS
    mask = fern_mask(size)
    grad = vgrad_image((size, size), stops).convert("RGBA")
    grad.putalpha(mask)
    if glow:
        gm = mask.filter(ImageFilter.GaussianBlur(size * 0.03)).point(lambda v: int(v * 0.55))
        halo_rgb = Image.new("RGBA", (size, size), GREEN + (0,))
        halo_rgb.putalpha(gm)
        out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        out.alpha_composite(halo_rgb)
        out.alpha_composite(grad)
        return out
    return grad


def app_icon(size, edition="fentoy", inner=0.72):
    """Rounded-square dark green app icon with the fern leaf."""
    ss = 3
    S = max(size, 32) * ss
    base = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sq = vgrad_image((S, S), [(0.0, (10, 74, 46)), (0.55, (8, 48, 32)), (1.0, (4, 22, 15))]).convert("RGBA")
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), radius=int(S * 0.22), fill=255)
    base.paste(sq, (0, 0), mask)
    rim = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    rim_col = (250, 204, 21, 190) if edition == "fentoy" else (52, 211, 153, 150)
    ImageDraw.Draw(rim).rounded_rectangle(
        (int(S * 0.015), int(S * 0.015), S - 1 - int(S * 0.015), S - 1 - int(S * 0.015)),
        radius=int(S * 0.21), outline=rim_col, width=max(2, int(S * 0.018)))
    base.alpha_composite(rim)
    stops = [(0.0, (253, 230, 138)), (0.3, (190, 242, 100)), (0.62, (34, 197, 94)), (1.0, (5, 150, 105))] \
        if edition == "fentoy" else LEAF_STOPS
    f = fern_logo(int(S * inner), stops=stops)
    off = (S - f.width) // 2
    base.alpha_composite(f, (off, off))
    return base.resize((size, size), Image.LANCZOS)


def font(name, size):
    for cand in (name, "seguibl.ttf", "segoeuib.ttf", "arialbd.ttf"):
        p = os.path.join(r"C:\Windows\Fonts", cand)
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, int(size))
            except Exception:
                pass
    return ImageFont.load_default()


def edition_spec(edition):
    if edition == "fentoy":
        return {
            "text": "fentoy",
            "segments": [("fent", GREEN_STOPS), ("oy", YELLOW_STOPS)],
            "tagline": (134, 239, 172),
            "accent": [(190, 242, 100), (250, 204, 21)],
        }
    return {
        "text": "fent",
        "segments": [("fent", GREEN_STOPS)],
        "tagline": (134, 239, 172),
        "accent": [(74, 222, 128), (163, 230, 53)],
    }


def wordmark(height, text="fent", font_name="seguibl.ttf", segments=None, tracking=0.0):
    """Render the wordmark with vertical gradients, transparent background."""
    ss = 3
    fs = height * ss * 1.32
    f = font(font_name, fs)
    tmp = ImageDraw.Draw(Image.new("RGBA", (10, 10)))
    bbs = [tmp.textbbox((0, 0), ch, font=f) for ch in text]
    top = min(b[1] for b in bbs)
    bottom = max(b[3] for b in bbs)
    gap = int(fs * tracking)
    total_w = sum(b[2] - b[0] for b in bbs) + gap * (len(text) - 1)
    pad = int(fs * 0.10)
    Wc = int(math.ceil(total_w + pad * 2))
    Hc = int(math.ceil(bottom - top + pad * 2))
    Wout = max(1, int(round(Wc / ss)))
    Hout = max(1, int(round(Hc / ss)))

    if segments is None:
        segments = [(text, GREEN_STOPS)]
    char_stops = []
    for sub, stops in segments:
        char_stops.extend([stops] * len(sub))
    assert len(char_stops) == len(text), (char_stops, text)

    out = Image.new("RGBA", (Wout, Hout), (0, 0, 0, 0))
    cache = {}
    x = pad
    for ch, bb, stops in zip(text, bbs, char_stops):
        m = Image.new("L", (Wc, Hc), 0)
        ImageDraw.Draw(m).text((x - bb[0], pad - top), ch, font=f, fill=255)
        m = m.resize((Wout, Hout), Image.LANCZOS)
        key = tuple(stops)
        if key not in cache:
            cache[key] = vgrad_image((Wout, Hout), stops)
        g = cache[key].convert("RGBA")
        g.putalpha(m)
        out.alpha_composite(g)
        x += (bb[2] - bb[0]) + gap
    return out, out.getchannel("A")


def wordmark_image(edition, height):
    spec = edition_spec(edition)
    wm, _ = wordmark(int(height), text=spec["text"], segments=spec["segments"])
    return wm


def lockup(height, layout="row", gap=0.18, word_h=0.78, glow=False, edition="fentoy"):
    """Fern leaf + wordmark lockup on transparent background."""
    wm = wordmark_image(edition, height * word_h)
    if layout == "stack":
        leaf = fern_logo(int(height * 0.62), glow=glow)
        W = max(leaf.width, wm.width)
        out = Image.new("RGBA", (W, leaf.height + wm.height + int(height * 0.02)), (0, 0, 0, 0))
        out.alpha_composite(leaf, ((W - leaf.width) // 2, 0))
        out.alpha_composite(wm, ((W - wm.width) // 2, leaf.height + int(height * 0.02)))
        return out
    leaf = fern_logo(int(height), glow=glow)
    g = int(height * gap)
    W = leaf.width + g + wm.width
    H = max(leaf.height, wm.height)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.alpha_composite(leaf, (0, (H - leaf.height) // 2))
    out.alpha_composite(wm, (leaf.width + g, (H - wm.height) // 2 + int(height * 0.03)))
    return out


# ---------------------------------------------------------------------------
# Backgrounds & GRUB theme
# ---------------------------------------------------------------------------
def photo_path(edition):
    p = BILLIE_PHOTO if edition == "fent" else FOREST_PHOTO
    if not os.path.exists(p):
        p = os.path.join(ASSETS, os.path.basename(p))
    return p


def cover(img, W, H, focus=(0.5, 0.5), resample=Image.LANCZOS):
    sw, sh = img.size
    scale = max(W / sw, H / sh)
    nw, nh = int(math.ceil(sw * scale)), int(math.ceil(sh * scale))
    im = img.resize((nw, nh), resample)
    left = int(round((nw - W) * focus[0]))
    top = int(round((nh - H) * focus[1]))
    return im.crop((left, top, left + W, top + H))


def gradient_mask_h(W, H, func):
    row = Image.new("L", (W, 1))
    px = row.load()
    for x in range(W):
        px[x, 0] = max(0, min(255, int(round(func(x / max(1, W - 1))))))
    return row.resize((W, H), Image.BILINEAR)


def gradient_mask_v(W, H, func):
    col = Image.new("L", (1, H))
    px = col.load()
    for y in range(H):
        px[0, y] = max(0, min(255, int(round(func(y / max(1, H - 1))))))
    return col.resize((W, H), Image.BILINEAR)


def with_shadow(img, blur=10, offset=(0, 5), alpha=150):
    pad = blur * 3
    out = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
    a = img.getchannel("A")
    sh = Image.new("RGBA", img.size, (0, 0, 0, alpha))
    sh.putalpha(a.point(lambda v: int(v * alpha / 255)))
    out.alpha_composite(sh, (pad + offset[0], pad + offset[1]))
    out.alpha_composite(img, (pad, pad))
    return out


def tracked_text(text, font_name, size, fill, tracking=0.18):
    f = font(font_name, size)
    tmp = ImageDraw.Draw(Image.new("RGBA", (8, 8)))
    av = [tmp.textlength(ch, font=f) for ch in text]
    bbs = [tmp.textbbox((0, 0), ch, font=f) for ch in text]
    top = min(b[1] for b in bbs)
    bottom = max(b[3] for b in bbs)
    gap = size * tracking
    W = int(sum(av) + gap * (len(text) - 1)) + 8
    H = bottom - top + 8
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = 4.0
    for ch in text:
        d.text((x, 4 - top), ch, font=f, fill=fill)
        x += tmp.textlength(ch, font=f) + gap
    return img


def gradient_rect(w, h, colors, radius=None):
    """Horizontal gradient rounded rectangle RGBA (colors = evenly spaced RGB list)."""
    ss = 3
    n = len(colors)
    colors = [(i / max(1, n - 1), colors[i]) for i in range(n)]
    g = Image.new("RGB", (w * ss, 1))
    px = g.load()
    for x in range(w * ss):
        t = x / max(1, w * ss - 1)
        for i in range(len(colors) - 1):
            p0, c0 = colors[i]
            p1, c1 = colors[i + 1]
            if p0 <= t <= p1:
                u = (t - p0) / max(1e-9, p1 - p0)
                px[x, 0] = (lerp(c0[0], c1[0], u), lerp(c0[1], c1[1], u), lerp(c0[2], c1[2], u))
                break
    g = g.resize((w * ss, h * ss))
    g = g.convert("RGBA")
    if radius:
        m = Image.new("L", (w * ss, h * ss), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w * ss - 1, h * ss - 1), radius=radius * ss, fill=255)
        g.putalpha(m)
    return g.resize((w, h), Image.LANCZOS)


def boot_background(edition="fentoy", W=1920, H=1080):
    spec = edition_spec(edition)
    photo = Image.open(photo_path(edition)).convert("RGB")
    if edition == "fentoy":
        # pixel-art scene: upscale with nearest-neighbour to keep crisp pixel look
        base = cover(photo, W, H, focus=(0.5, 0.42), resample=Image.NEAREST).convert("RGBA")
        # soft overall grade so the white logo/menu pop
        grade = Image.new("RGBA", (W, H), (4, 24, 16, 70))
        base.alpha_composite(grade)
    else:
        base = cover(photo, W, H, focus=(0.5, 0.32)).convert("RGBA")

    # top / bottom darkening
    top = Image.new("RGBA", (W, H), (3, 14, 9, 0))
    top.putalpha(gradient_mask_v(W, H, lambda t: 205 * max(0.0, 1 - t / 0.24) ** 1.5))
    base.alpha_composite(top)
    bot = Image.new("RGBA", (W, H), (3, 14, 9, 0))
    bot.putalpha(gradient_mask_v(W, H, lambda t: 190 * max(0.0, (t - 0.76) / 0.24) ** 1.3))
    base.alpha_composite(bot)

    # dark green sheet on the left so the menu items always read well
    fade_end = 0.64 if edition == "fentoy" else 0.55
    strength = 242 if edition == "fentoy" else 228
    sheet = Image.new("RGBA", (W, H), (3, 20, 13, 0))
    sheet.putalpha(gradient_mask_h(W, H, lambda t: strength * (1 - min(1.0, max(0.0, (t - 0.04) / fade_end)) ** 1.25)))
    base.alpha_composite(sheet)

    # Brand lockup, top-left
    lk = with_shadow(lockup(168, edition=edition), blur=12, offset=(0, 6), alpha=180)
    base.alpha_composite(lk, (54 - 36, 30 - 36))

    # Tagline under lockup
    tag = tracked_text("MULTIBOOT  USB", "segoeuib.ttf", 26, spec["tagline"] + (235,), tracking=0.36)
    base.alpha_composite(tag, (86, 222))

    # Thin green->yellow accent line under tagline
    line = gradient_rect(330, 4, spec["accent"], radius=2)
    base.alpha_composite(line, (86, 262))

    return base.convert("RGB")


def rounded_rect_rgba(w, h, radius, fill, outline=None, outline_w=2):
    ss = 3
    img = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0, 0, w * ss - 1, h * ss - 1), radius=radius * ss, fill=fill,
                        outline=outline, width=max(1, outline_w * ss) if outline else 0)
    return img.resize((w, h), Image.LANCZOS)


def slice_pixmap(template, c):
    """Cut a 3c x 3c template into GRUB 9-slice pixmaps (all slices c x c)."""
    names = {}
    for ny, v in enumerate(("n", "", "s")):
        for nx, h in enumerate(("w", "", "e")):
            name = (v + h) or "c"
            names[name] = template.crop((nx * c, ny * c, (nx + 1) * c, (ny + 1) * c))
    return names


def save_theme_slices(out_dir, edition="fentoy"):
    os.makedirs(out_dir, exist_ok=True)
    pin = (250, 204, 21, 225) if edition == "fentoy" else (52, 211, 153, 220)

    # menu panel: dark green glass, hairline border
    C = 30
    panel = rounded_rect_rgba(3 * C, 3 * C, 22, (5, 24, 16, 208), outline=pin, outline_w=2)
    for k, im in slice_pixmap(panel, C).items():
        im.save(os.path.join(out_dir, f"menu_{k}.png"))

    # selected item highlight: bright green rounded pill
    Cs = 36
    sel = vgrad_image((3 * Cs, 3 * Cs), [(0.0, (190, 242, 100)), (0.45, (74, 222, 128)), (1.0, (34, 197, 94))]).convert("RGBA")
    mask = Image.new("L", (3 * Cs * 3, 3 * Cs * 3), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 3 * Cs * 3 - 1, 3 * Cs * 3 - 1), radius=12 * 3, fill=255)
    sel.putalpha(mask.resize((3 * Cs, 3 * Cs), Image.LANCZOS).point(lambda v: int(v * 0.97)))
    for k, im in slice_pixmap(sel, Cs).items():
        im.save(os.path.join(out_dir, f"select_{k}.png"))

    # scrollbar thumb
    Ct = 8
    th = rounded_rect_rgba(3 * Ct, 3 * Ct, 4, (74, 222, 128, 235))
    for k, im in slice_pixmap(th, Ct).items():
        im.save(os.path.join(out_dir, f"slider_{k}.png"))

    # terminal / message box
    Cb = 16
    tb = rounded_rect_rgba(3 * Cb, 3 * Cb, 9, (2, 14, 9, 238), outline=(52, 211, 153, 200), outline_w=1)
    for k, im in slice_pixmap(tb, Cb).items():
        im.save(os.path.join(out_dir, f"terminal_box_{k}.png"))


THEME_TXT = '''# fentoy boot theme (green rebrand of the GRUB2 theme)
desktop-image: "background.png"
title-text: " "
title-color: "#86efac"
message-color: "#d1fae5"
message-bg-color: "#04120c"

terminal-box: "terminal_box_*.png"
terminal-font: "Unicode Regular 14"

+ boot_menu {
  left = 4.5%
  width = 45%
  top = 31%
  height = 55%

  menu_pixmap_style = "menu_*.png"

  item_color = "#ecfdf5"
  item_height = 36

  item_spacing = 3
  item_padding = 4

  selected_item_color = "#03140c"
  selected_item_pixmap_style = "select_*.png"

  item_icon_space = 0

  scrollbar = true
  scrollbar_width = 10
  scrollbar_thumb = "slider_*.png"
}


+ progress_bar {
  id = "__timeout__"
  text = "@TIMEOUT_NOTIFICATION_SHORT@"

  left = 90%
  width = 10%
  top = 90%

  text_color = "#a3e635"
  bar_style = "*"
  highlight_style = "*"
}

+ hbox{
    left = 28%
    top = 95%
    width = 10%
    height = 25
    + label {text = "@FENTOY_HOTKEY_TIP@" color = "#86efac" align = "left"}
}


+ hbox{
    left = 30%
    top = 95%-25
    width = 10%
    height = 25
    + label {text = "@FENTOY_MEM_DISK@" color = "#fbbf24" align = "left"}
}


+ hbox{
    left = 30%
    top = 95%-50
    width = 10%
    height = 25
    + label {text = "@FENTOY_ISO_RAW@" color = "#fbbf24" align = "left"}
}


+ hbox{
    left = 30%+200
    top = 95%-50
    width = 10%
    height = 25
    + label {text = "@FENTOY_GRUB2_MODE@" color = "#fbbf24" align = "left"}
}

+ hbox{
    left = 30%+200
    top = 95%-25
    width = 10%
    height = 25
    + label {text = "@FENTOY_WIMBOOT_MODE@" color = "#fbbf24" align = "left"}
}

+ hbox{
    left = 90%
    top = 55
    width = 10%
    height = 25
    + label {text = "@FENTOY_ISO_UEFI_DRV@" color = "#fbbf24" align = "left"}
}
'''


# ---------------------------------------------------------------------------
# Icon set
# ---------------------------------------------------------------------------
LOGO_SIZES = [16, 32, 48, 64, 72, 128, 256, 512]
ICO_SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]

WINDOW_ICON_HEADER = '''/******************************************************************************
 * window_icon_data.c
 *
 * Copyright (c) 2021, longpanda <admin@ventoy.net>
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public License as
 * published by the Free Software Foundation; either version 3 of the
 * License, or (at your option) any later version.
 * 
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
 * General Public License for more details.
 * 
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, see <http://www.gnu.org/licenses/>.
 *
 */

#include <stdio.h>
#include <stdlib.h>

'''


def ico_bytes(edition):
    tmp = os.path.join(OUT, f"_{edition}_tmp.ico")
    os.makedirs(OUT, exist_ok=True)
    app_icon(256, edition).save(tmp, format="ICO", sizes=ICO_SIZES)
    data = open(tmp, "rb").read()
    os.remove(tmp)
    return data


def c_array_from_bytes(name, data):
    lines = []
    for i in range(0, len(data), 16):
        line = ", ".join("0x%02X" % b for b in data[i:i + 16])
        lines.append("    " + line)
    body = ",\n".join(lines)
    return (f"static unsigned char {name}[] = \n{{\n{body}\n}};\n\n"
            f"void *get_window_icon_raw_data(int *len)\n{{\n"
            f"    *len = (int)sizeof({name});\n    return {name};\n}}\n\n")


def build_edition(edition="fentoy"):
    out = os.path.join(OUT, edition)
    theme = os.path.join(out, "theme")
    icons = os.path.join(out, "icons")
    os.makedirs(theme, exist_ok=True)
    os.makedirs(icons, exist_ok=True)

    print(f"[{edition}] boot background ...")
    bg = boot_background(edition)
    bg.save(os.path.join(out, "background.png"), optimize=True)

    print(f"[{edition}] theme slices ...")
    save_theme_slices(theme, edition)
    with open(os.path.join(theme, "theme.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(THEME_TXT)

    print(f"[{edition}] icons ...")
    for s in LOGO_SIZES:
        app_icon(s, edition).save(os.path.join(icons, f"logo_{s}.png"), optimize=True)
    app_icon(128, edition).save(os.path.join(out, "FentoyLogo.png"), optimize=True)
    app_icon(32, edition).save(os.path.join(icons, "logo_32.png"), optimize=True)

    ico = ico_bytes(edition)
    with open(os.path.join(out, "app.ico"), "wb") as fh:
        fh.write(ico)
    with open(os.path.join(out, "window_icon_data.c"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(WINDOW_ICON_HEADER)
        fh.write(c_array_from_bytes("window_icon_hexData", ico))

    print(f"[{edition}] done -> {out}")


def preview():
    for ed in ("fentoy", "fent"):
        bg = boot_background(ed)
        bg.resize((1280, 720), Image.LANCZOS).save(os.path.join(ASSETS, f"preview_boot_{ed}.png"))
        sheet = Image.new("RGBA", (1400, 380), (8, 16, 12, 255))
        lk = lockup(240, edition=ed)
        sheet.alpha_composite(lk, (30, 40))
        st = lockup(240, layout="stack", edition=ed)
        sheet.alpha_composite(st, (700, 30))
        ic = app_icon(180, ed)
        sheet.alpha_composite(ic, (1160, 60))
        sheet.save(os.path.join(ASSETS, f"preview_brand_{ed}.png"))
    print("preview ok")


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
    if mode == "preview":
        preview()
    elif mode == "build":
        build_edition(sys.argv[2] if len(sys.argv) > 2 else "fentoy")
    elif mode == "all":
        build_edition("fentoy")
        build_edition("fent")
    else:
        print(__doc__)
