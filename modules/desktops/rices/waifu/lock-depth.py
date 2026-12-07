"""Depth-effect lock screen: the clock sits behind the wallpaper's subject.

    waifu-depth [WALLPAPER]

For each monitor it writes three things hyprlock reads (see default.nix):
  - the wallpaper cropped to the monitor exactly as hyprlock would show it,
  - the subject cut out of that crop (BiRefNet via rembg), drawn above the clock,
  - lock.conf: the background, date, clock and cut-out, with the clock placed
    where the subject overlaps only the lower part of its digits.

A plain lock.conf (wallpaper and clock, no cut-out) is written straight away, so
the lock screen always works; the depth version replaces it about a minute
later. Masks are cached per wallpaper, so each is only computed once. When no
spot leaves the time readable (the subject fills the top of the picture), the
clock stays in front, as on iOS.
"""

import argparse
import fcntl
import hashlib
import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageFont

HOME = os.path.expanduser("~")
STATE = os.path.join(os.environ.get("XDG_STATE_HOME", HOME + "/.local/state"), "waifu-shell")
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME", HOME + "/.cache"), "waifu-shell", "depth")
CONF = os.path.join(STATE, "lock.conf")
FONT = "Maple Mono NF ExtraBold"
VERSION = "4"  # bump to recompute cached crops and placements


def monitors():
    try:
        out = subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True, timeout=5).stdout
        mons = [m for m in json.loads(out) if not m.get("disabled")]
        if mons:
            return [(m["name"], int(m["width"]), int(m["height"])) for m in mons]
    except Exception:
        pass
    return [("", 1920, 1080)]


def cover(img, w, h):
    """Scale to cover w×h and crop the middle, as hyprlock's background does."""
    s = max(w / img.width, h / img.height)
    nw, nh = max(w, round(img.width * s)), max(h, round(img.height * s))
    img = img.resize((nw, nh), Image.LANCZOS)
    x, y = (nw - w) // 2, (nh - h) // 2
    return img.crop((x, y, x + w, y + h))


class Clock:
    """Sizes of the clock as hyprlock draws it (points at 96 dpi, centred line box)."""

    def __init__(self, font_file, h):
        self.pt = round(h * 0.15)
        px = self.pt * 96 / 72
        f = ImageFont.truetype(font_file, round(px))
        ascent, descent = f.getmetrics()
        # Ink box of the digits, relative to the top of the line box.
        l, t, r, b = f.getbbox("00:00", anchor="la")
        self.ink_w, self.ink_h = r - l, b - t
        # How far the ink's centre sits from the line box's centre.
        self.dy = (t + b) / 2 - (ascent + descent) / 2
        # The date in the shell's heading size (20 px = 15 pt), at any resolution.
        self.date_pt = 15


def place(mask, w, h, clock):
    """Pick the clock's centre (ink box) so the subject covers some of its lower half.
    Returns (cx, cy, depth). Without such a spot the clock goes in front, where
    it covers the least of the subject (not over a face)."""
    best = None
    front = None
    margin = round(h * 0.045)
    # Across the upper half, every 4% of the width and 1.5% of the height.
    for i in range(15):
        cx = w * (0.22 + i * 0.04)
        x0, x1 = round(cx - clock.ink_w / 2), round(cx + clock.ink_w / 2)
        if x0 < margin or x1 > w - margin:
            continue
        for k in range(24):
            cy = h * (0.1 + k * 0.015)
            y0, y1 = round(cy - clock.ink_h / 2), round(cy + clock.ink_h / 2)
            # Room above for the date.
            if y0 < margin + h * 0.06:
                continue
            box = mask[y0:y1, x0:x1]
            top = box[: box.shape[0] // 3]
            cover = box.mean()
            plain = cover + 0.25 * abs(cx / w - 0.5) + 0.3 * abs(cy / h - 0.22)
            if front is None or plain < front[0]:
                front = (plain, cx, cy)
            # Readable: the top third of every digit clear (a subject's side edge
            # would hide whole digits), the subject rising into the lower part.
            if not (0.05 <= cover <= 0.35 and top.mean() <= 0.03 and (top.max(axis=0) > 0.5).mean() <= 0.05):
                continue
            # Most like iOS: about a fifth hidden, high up, near the middle.
            score = -abs(cover - 0.2) - 0.3 * abs(cy / h - 0.22) - 0.25 * abs(cx / w - 0.5)
            if best is None or score > best[0]:
                best = (score, cx, cy)
    if best:
        return best[1], best[2], True
    if front:
        return front[1], front[2], False
    return w / 2, h * 0.22, False


def ink_colour(bg, cx, cy, clock):
    """Clock colour from the picture behind it: a pale tint of it over dark
    areas, a deep shade of it over bright ones. Returns (text, shadow) as hex."""
    x0, y0 = max(0, round(cx - clock.ink_w / 2)), max(0, round(cy - clock.ink_h / 2))
    box = np.asarray(bg.crop((x0, y0, x0 + round(clock.ink_w), y0 + round(clock.ink_h))), dtype=np.float32) / 255
    mean = box.reshape(-1, 3).mean(axis=0)
    lum = float(mean @ np.array([0.2126, 0.7152, 0.0722]))
    # Hue of the area, at full strength, so tints carry its colour.
    hue = mean / max(1e-3, mean.max())
    if lum > 0.58:
        text, shadow = hue * 0.22, (1.0, 1.0, 1.0)
    else:
        text, shadow = 0.88 + 0.12 * hue, (0.0, 0.0, 0.0)
    h = lambda c: "".join(f"{round(min(1, max(0, v)) * 255):02x}" for v in c)
    return h(text), h(shadow)


def conf_blocks(name, w, h, bg, clock, cx, cy, fg, ink="fff4fb", glow="000000"):
    # Label positions are offsets of the line box's centre from the screen's centre (y up).
    x = round(cx - w / 2)
    y = round(h / 2 - (cy - clock.dy))
    date_y = round(h / 2 - (cy - clock.ink_h / 2 - h * 0.035))
    out = f"""
background {{
    monitor = {name}
    path = {bg}
    color = rgb(0d1117)
    blur_passes = 0
    zindex = -1
}}

label {{
    monitor = {name}
    text = cmd[update:60000] LC_TIME=en_US.UTF-8 date +"%A, %-d %B"
    color = rgba({ink}dd)
    font_size = {clock.date_pt}
    font_family = Maple Mono NF SemiBold
    shadow_passes = 2
    shadow_size = 4
    shadow_color = rgba({glow}55)
    position = {x}, {date_y}
    halign = center
    valign = center
    zindex = 1
}}

label {{
    monitor = {name}
    text = $TIME
    color = rgba({ink}f2)
    font_size = {clock.pt}
    font_family = {FONT}
    shadow_passes = 2
    shadow_size = 8
    shadow_color = rgba({glow}44)
    position = {x}, {y}
    halign = center
    valign = center
    zindex = 1
}}
"""
    if fg:
        # The subject, over the clock. Same size as the screen, so it lines up exactly.
        out += f"""
image {{
    monitor = {name}
    path = {fg}
    size = {h}
    rounding = 0
    border_size = 0
    position = 0, 0
    halign = center
    valign = center
    zindex = 2
}}
"""
    return out


def write_conf(text):
    os.makedirs(STATE, exist_ok=True)
    tmp = CONF + ".tmp"
    with open(tmp, "w") as f:
        f.write("# Written by waifu-depth for the current wallpaper.\n" + text)
    os.replace(tmp, CONF)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("wallpaper", nargs="?", default=os.path.join(STATE, "wallpaper"))
    ap.add_argument("--font", required=True, help="font file of " + FONT)
    ap.add_argument("--plain", action="store_true", help="only write the plain config")
    args = ap.parse_args()

    link = os.path.join(STATE, "wallpaper")
    wall = os.path.realpath(args.wallpaper)
    if not os.path.isfile(wall):
        sys.exit(f"no wallpaper at {args.wallpaper}")
    mons = monitors()
    clocks = {h: Clock(args.font, h) for _, _, h in mons}

    st = os.stat(wall)
    key = hashlib.sha1(f"{VERSION}:{wall}:{st.st_size}:{st.st_mtime_ns}".encode()).hexdigest()[:16]
    cdir = os.path.join(CACHE, key)

    def superseded():
        # The desktop moved on to another wallpaper meanwhile.
        return os.path.exists(link) and os.path.realpath(link) != wall

    def cached_conf():
        parts = []
        for name, w, h in mons:
            meta = os.path.join(cdir, f"{w}x{h}", "place.json")
            if not os.path.exists(meta):
                return None
            p = json.load(open(meta))
            fg = os.path.join(cdir, f"{w}x{h}", "fg.png") if p["depth"] else None
            parts.append(conf_blocks(name, w, h, os.path.join(cdir, f"{w}x{h}", "bg.jpg"), clocks[h], p["cx"], p["cy"], fg, p["ink"], p["glow"]))
        return "".join(parts)

    done = cached_conf()
    if done:
        write_conf(done)
        return

    # Until the depth version is ready: the wallpaper and the clock.
    write_conf("".join(conf_blocks(n, w, h, wall, clocks[h], w / 2, h * 0.22, None) for n, w, h in mons))
    if args.plain:
        return

    # One at a time; a run whose wallpaper is no longer current gives up.
    os.makedirs(CACHE, exist_ok=True)
    lock = open(os.path.join(CACHE, ".lock"), "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    if superseded():
        return

    os.makedirs(cdir, exist_ok=True)
    img = Image.open(wall).convert("RGB")
    mask_file = os.path.join(cdir, "mask.png")
    if os.path.exists(mask_file):
        mask = Image.open(mask_file).convert("L")
    else:
        from rembg import new_session, remove

        session = new_session("birefnet-general-lite")
        mask = remove(img, session=session, only_mask=True).convert("L")
        mask.save(mask_file)

    for name, w, h in mons:
        d = os.path.join(cdir, f"{w}x{h}")
        os.makedirs(d, exist_ok=True)
        bg = cover(img, w, h)
        m = cover(mask, w, h)
        bg.save(os.path.join(d, "bg.jpg"), quality=95)
        fg = bg.convert("RGBA")
        fg.putalpha(m)
        fg.save(os.path.join(d, "fg.png"))
        cx, cy, depth = place(np.asarray(m, dtype=np.float32) / 255, w, h, clocks[h])
        ink, glow = ink_colour(bg, cx, cy, clocks[h])
        json.dump({"cx": cx, "cy": cy, "depth": depth, "ink": ink, "glow": glow}, open(os.path.join(d, "place.json"), "w"))

    if not superseded():
        write_conf(cached_conf() or "")


if __name__ == "__main__":
    main()
