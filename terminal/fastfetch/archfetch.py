#!/usr/bin/env python3
"""Spinning Arch logo inside a tumbling ring, with a system info card beside it.

The ring is the 150-frame loop traced from the reference clip
(archfetch-ring.txt, 57x27 cells, 25 fps). The Arch logo (archfetch-logo.txt)
is a thin upright plate in braille, the same size as the clip's logo. It spins
around its vertical axis like a coin, nodding a little, with perspective and a
point light that glints across it: the front face in the foreground color, the
back face in the accent color.
Colors come from matugen (colors.json). Rendered logo frames are cached in
~/.cache/archfetch/ per terminal cell size.

The info card is drawn here from fastfetch data (panel.jsonc): a rounded card
with hardware / software / session sections, icons and usage bars.

At an interactive prompt a background process keeps the animation running
until fish starts a new prompt line, clears the screen, runs a command or
exits (see ~/.config/fish/config.fish). It never times out on its own.

  archfetch.py           print and animate
  archfetch.py --static  print one frame only
  archfetch.py --dump    write one plain frame to arch-logo.txt
"""
import fcntl
import json
import math
import os
import re
import select
import shutil
import signal
import struct
import subprocess
import sys
import termios
import time
import tty

HERE = os.path.dirname(os.path.abspath(__file__))
W, MIN_H = 57, 27             # canvas size in cells, as in the clip
CX, CY = 28.0, 13.5           # centre of the ring and logo, in cells
LOGO_RX, LOGO_RY = 11.6, 5.1  # radius of the ring's empty middle, in cells
FPS = 25
SPIN_FRAMES = 150             # frames per logo turn (6 s, the ring's loop)
NOD = 14                      # forward/back nod while spinning, degrees
CAMERA = 6.0                  # camera distance in logo radii (smaller = more perspective)
LIGHT = (-1.6, 1.8, 3.0)      # point light: upper left, in front (logo radii)
LEVELS = 12                   # shades in the logo's color ramp
RING_MIX = 0.30               # ring glyphs: this far from background to foreground
PANEL_W = 46                  # info card width in cells
GAP = 3                       # empty cells between the ring and the card
PROMPT_LINES = 2              # lines fish_prompt prints after its leading blank line
DEFAULT_COLORS = {"background": "#1e1814", "foreground": "#fff5ee", "accent": "#c9a27e",
                  "secondary": "#dcc1a2", "tertiary": "#e6d0b4", "outline": "#8a7058",
                  "outline_variant": "#4e4038", "error": "#d47766",
                  "red": "#e06c75", "green": "#98c379", "yellow": "#e5c07b",
                  "blue": "#61afef", "magenta": "#c678dd", "cyan": "#56b6c2"}
CACHE_DIR = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "archfetch")


# ---------------------------------------------------------------- data ----

def load_colors():
    try:
        with open(os.path.join(HERE, "colors.json")) as f:
            c = json.load(f)
    except (OSError, ValueError):
        c = {}
    return {k: c.get(k) or v for k, v in DEFAULT_COLORS.items()}


def mix(a, b, t):
    a, b = a.lstrip("#"), b.lstrip("#")
    return tuple(round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t) for i in (0, 2, 4))


def fg(rgb):
    return "\x1b[38;2;%d;%d;%dm" % rgb


def load_ring():
    with open(os.path.join(HERE, "archfetch-ring.txt")) as f:
        frames = f.read().split("\n\f\n")
    return [[l.ljust(W)[:W] for l in fr.split("\n")] for fr in frames if fr.strip()]


def load_mask_info():
    """Logo mask: (width, height, centre x, centre y, radius, rows of 0/1 bytes)."""
    with open(os.path.join(HERE, "archfetch-logo.txt")) as f:
        lines = [l for l in f.read().split("\n") if not l.startswith("#")]
    w, h, cx, cy, rad = lines[0].split()
    w, h = int(w), int(h)
    rows = []
    for l in lines[1:1 + h]:
        row = bytearray(w)
        for run in l.split():
            a, b = run.split("-")
            row[int(a):int(b)] = b"\x01" * (int(b) - int(a))
        rows.append(bytes(row))
    return w, h, float(cx), float(cy), float(rad), rows


class Logo:
    """Thin upright Arch logo spinning like a coin, drawn in braille.

    frame(n) returns {(row, col): (braille char, shade level, back face?)} in canvas cells.
    """

    VERSION = 5

    def __init__(self, cw, ch):
        self.cw, self.ch = cw, ch
        self.mask = None
        self.frames = {}
        self.cache = os.path.join(CACHE_DIR, "logo-v%d-%dx%d-%d-%g.json" % (
            self.VERSION, round(cw * 10), round(ch * 10), SPIN_FRAMES, NOD))
        try:
            with open(self.cache) as f:
                data = json.load(f)
            if len(data) == SPIN_FRAMES:
                self.frames = {i: {(r, c): (chr(0x2800 + b), l, k) for r, c, b, l, k in fr}
                               for i, fr in enumerate(data)}
        except (OSError, ValueError, TypeError):
            self.frames = {}

    def frame(self, n):
        k = n % SPIN_FRAMES
        if k not in self.frames:
            if self.mask is None:
                self._prepare()
            self.frames[k] = self._render(k)
            if len(self.frames) == SPIN_FRAMES:
                self._save()
        return self.frames[k]

    def _save(self):
        try:
            os.makedirs(CACHE_DIR, exist_ok=True)
            data = [[[r, c, ord(g) - 0x2800, l, k] for (r, c), (g, l, k) in sorted(self.frames[i].items())]
                    for i in range(SPIN_FRAMES)]
            tmp = self.cache + ".%d.tmp" % os.getpid()
            with open(tmp, "w") as f:
                json.dump(data, f, separators=(",", ":"))
            os.replace(tmp, self.cache)
        except OSError:
            pass

    def _prepare(self):
        # spin around the middle of the logo's bounding box (so it sits centred in
        # the ring), sized a little under the smallest circle around the logo
        w, h, _, _, mrad, rows = load_mask_info()
        ys = [y for y in range(h) if any(rows[y])]
        xs = [x for x in range(w) if any(rows[y][x] for y in ys[::2])]
        self.mask = (w, h, (xs[0] + xs[-1] + 1) / 2, (ys[0] + ys[-1] + 1) / 2, mrad * 1.08, rows)

    def _render(self, k):
        w, h, bcx, bcy, unit, rows = self.mask
        cw, ch = self.cw, self.ch
        th = 2 * math.pi * k / SPIN_FRAMES                   # spin around the vertical axis
        nod = math.radians(NOD) * math.sin(th * 2)           # nods twice per turn
        ct, st, cn, sn = math.cos(th), math.sin(th), math.cos(nod), math.sin(nod)
        # R = Rx(nod) * Ry(th): plate axes (u right, v up, normal) in camera space
        R = [[ct, 0.0, st],
             [sn * st, cn, -sn * ct],
             [-cn * st, sn, cn * ct]]
        nx, ny, nz = R[0][2], R[1][2], R[2][2]
        D = CAMERA
        rpx = min(LOGO_RX * cw, LOGO_RY * ch) * 0.97
        f = rpx * D
        ox, oy = CX * cw, CY * ch
        lx0, ly0, lz0 = LIGHT
        span_c, span_r = int(LOGO_RX) + 2, int(LOGO_RY) + 2
        out = {}
        for r in range(int(CY) - span_r, int(CY) + span_r + 1):
            for c in range(int(CX) - span_c, int(CX) + span_c + 1):
                bits = 0
                for dx, dy, bit in ((0, 0, 0), (0, 1, 1), (0, 2, 2), (1, 0, 3), (1, 1, 4), (1, 2, 5), (0, 3, 6), (1, 3, 7)):
                    # ray from the camera (0, 0, D) through this braille dot, onto the plate
                    sx = ((c + (dx + 0.5) / 2) * cw - ox) / f
                    sy = (oy - (r + (dy + 0.5) / 4) * ch) / f
                    den = nx * sx + ny * sy - nz
                    if abs(den) < 1e-6:
                        continue
                    t = -nz * D / den
                    X, Y, Z = t * sx, t * sy, D - t
                    u = R[0][0] * X + R[1][0] * Y + R[2][0] * Z
                    v = R[0][1] * X + R[1][1] * Y + R[2][1] * Z
                    mx, my = int(bcx + u * unit), int(bcy - v * unit)
                    if 0 <= mx < w and 0 <= my < h and rows[my][mx]:
                        bits |= 1 << bit
                if not bits:
                    continue
                # light the cell centre: Blinn-Phong, point light, viewer at the camera
                sx = ((c + 0.5) * cw - ox) / f
                sy = (oy - (r + 0.5) * ch) / f
                den = nx * sx + ny * sy - nz
                t = -nz * D / den if abs(den) > 1e-6 else D
                X, Y, Z = t * sx, t * sy, D - t
                vx, vy, vz = -X, -Y, D - Z
                back = nx * vx + ny * vy + nz * vz < 0
                ex, ey, ez = (-nx, -ny, -nz) if back else (nx, ny, nz)
                lx, ly, lz = lx0 - X, ly0 - Y, lz0 - Z
                ll = math.sqrt(lx * lx + ly * ly + lz * lz)
                vl = math.sqrt(vx * vx + vy * vy + vz * vz)
                hx, hy, hz = lx / ll + vx / vl, ly / ll + vy / vl, lz / ll + vz / vl
                hl = math.sqrt(hx * hx + hy * hy + hz * hz)
                diff = max(0.0, (ex * lx + ey * ly + ez * lz) / ll)
                spec = max(0.0, (ex * hx + ey * hy + ez * hz) / hl) ** 40
                b = 0.12 + 0.62 * diff + 0.7 * spec
                out[(r, c)] = (chr(0x2800 + bits), max(0, min(LEVELS - 1, int(b * LEVELS))), int(back))
        return out


class Palette:
    def __init__(self, colors):
        bg, fgc, acc = colors["background"], colors["foreground"], colors["accent"]
        self.ring = fg(mix(bg, fgc, RING_MIX))
        # logo shades: front face from dim to the foreground, back face from dim to the accent
        def ramp(lo, hi):
            return [fg(tuple(round(a + (b - a) * i / (LEVELS - 1)) for a, b in zip(lo, hi)))
                    for i in range(LEVELS)]
        self.logo = (ramp(mix(bg, fgc, 0.30), mix(fgc, fgc, 1)),
                     ramp(mix(bg, acc, 0.30), mix(acc, fgc, 0.35)))
        hexes = dict(colors)
        self.rgb = {k: mix(v, v, 0) for k, v in hexes.items()}


def compose(ring_rows, logo, rows, cols, pal):
    """Canvas rows (rows/cols are ranges of full-canvas cells) as colored strings."""
    out = []
    for r in rows:
        line = ring_rows[r] if 0 <= r < len(ring_rows) else ""
        s, cur = [], None
        for c in cols:
            cell = logo.get((r, c))
            if cell:
                g, lvl, back = cell
                col = pal.logo[back][lvl]
            else:
                g = line[c] if c < len(line) else " "
                col = pal.ring if g != " " else cur
            if col is not cur:
                s.append(col)
                cur = col
            s.append(g)
        s.append("\x1b[39m")
        out.append("".join(s))
    return out


def ring_bounds(ring):
    rs = [r for fr in ring for r, l in enumerate(fr) if l.strip()]
    cs = [c for fr in ring for l in fr for c, g in enumerate(l) if g != " "]
    return min(rs), max(rs) + 1, min(cs), max(cs) + 1


# ---------------------------------------------------------------- card ----

def nf(cp):
    return chr(cp)


ICONS = {
    "user": nf(0xF303), "hardware": nf(0xF061A), "software": nf(0xF03D6), "session": nf(0xF0150),
    "host": nf(0xF0379), "cpu": nf(0xF4BC), "gpu": nf(0xF08AE), "ram": nf(0xF035B), "disk": nf(0xF02CA),
    "os": nf(0xF303), "kernel": nf(0xF17C), "pkgs": nf(0xF03D7), "shell": nf(0xF120),
    "wm": nf(0xF2D0), "theme": nf(0xF03D8), "term": nf(0xF489),
    "uptime": nf(0xF051F), "age": nf(0xF00EB),
}
VENDORS = {"ASUSTeK COMPUTER INC.": "ASUS", "Micro-Star International Co., Ltd.": "MSI",
           "Gigabyte Technology Co., Ltd.": "Gigabyte", "ASRock": "ASRock", "LENOVO": "Lenovo"}


def panel_data():
    try:
        res = subprocess.run(["fastfetch", "-c", os.path.join(HERE, "panel.jsonc"), "--pipe", "true"],
                             capture_output=True, text=True, timeout=10)
        text = res.stdout
    except Exception:
        text = ""
    data = {}
    for line in text.splitlines():
        k, _, rest = line.partition("\t")
        if k and k not in data:
            data[k] = rest.split("\t")
    return data


def field(data, key, i=0, default=""):
    v = data.get(key) or []
    return v[i].strip() if i < len(v) and v[i].strip() else default


class Card:
    """Builds colored lines of exactly PANEL_W cells."""

    def __init__(self, pal):
        c = pal.rgb
        self.c = c
        self.fg = fg(c["foreground"])
        self.dim = fg(c["outline"])
        self.border = fg(c["outline_variant"])
        self.acc = fg(c["accent"])
        self.sec = fg(c["secondary"])
        self.ter = fg(c["tertiary"])
        self.err = fg(c["error"])

    @staticmethod
    def width(segs):
        return sum(len(t) for t, _ in segs)

    @staticmethod
    def render(segs):
        return "".join("\x1b[22m" + col + t for t, col in segs) + "\x1b[0m"

    def fit(self, segs, n):
        """Cut segments to n cells (with an ellipsis), then pad with spaces."""
        out, used = [], 0
        for t, col in segs:
            if used + len(t) > n:
                t = t[:max(0, n - used - 1)] + "…"
                out.append((t, col))
                used += len(t)
                break
            out.append((t, col))
            used += len(t)
        out.append((" " * (n - used), self.fg))
        return out

    def rule(self, left, icon, title, right, color):
        k = PANEL_W - 6 - len(title) - len(icon)
        return self.render([(left + "─ ", self.border), (icon + " ", color),
                            (title, "\x1b[1m" + color), (" ", color),
                            ("─" * k + right, self.border)])

    def row(self, icon, key, value, color):
        kw = 7
        vw = PANEL_W - 6 - kw
        return self.render([("│ ", self.border), (icon + " ", color), (key.ljust(kw), self.dim)]
                           + self.fit(value, vw) + [(" │", self.border)])

    def bar(self, pct, used, total, n=13):
        try:
            p = max(0.0, min(100.0, float(pct.rstrip("%"))))
        except ValueError:
            p = 0.0
        k = round(p / 100 * n)
        hot = p >= 85
        segs = []
        for i in range(k):
            t = i / max(1, n - 1)
            col = self.err if hot else fg(mix("#%02x%02x%02x" % self.c["accent"],
                                               "#%02x%02x%02x" % self.c["tertiary"], t))
            segs.append(("━", col))
        segs.append(("─" * (n - k), self.border))
        u, _, unit = used.partition(" ")
        tot, _, tunit = total.partition(" ")
        segs += [("  " + u, self.fg), (" / ", self.dim), (tot, self.fg), (" " + (tunit or unit), self.dim)]
        return segs

    def build(self, d):
        V, Dm = self.fg, self.dim
        sep = (" · ", Dm)
        user = field(d, "title", 0, os.environ.get("USER", "user"))
        vendor = field(d, "host", 0)
        vendor = VENDORS.get(vendor, vendor.split(" ")[0] if vendor else "")
        cpu = re.sub(r"\((R|TM)\)|^AMD |^Intel |CPU", "", field(d, "cpu", 0, "?")).strip()
        cpu = re.sub(r"\s+", " ", cpu)
        threads, freq = field(d, "cpu", 1), field(d, "cpu", 2)
        pk_pac, pk_flat = field(d, "pkgs", 0, "0"), field(d, "pkgs", 1, "0")
        up_d, up_h, up_m = (int(field(d, "uptime", i, "0") or 0) for i in range(3))
        uptime = " ".join(x for x in ("%dd" % up_d if up_d else "", "%dh" % up_h if up_h or up_d else "", "%dm" % up_m) if x)
        age = field(d, "age", 0, "?")
        theme = re.sub(r"\s*\[.*\]$", "", field(d, "theme", 0, "?"))

        hw = [
            ("host", [(vendor + " ", V), (field(d, "host", 1, "?"), V)] if vendor else [(field(d, "host", 1, "?"), V)]),
            ("cpu", [(cpu, V)] + ([sep, (threads + "t", V)] if threads else []) + ([sep, (freq, V)] if freq else [])),
            ("gpu", [(field(d, "gpu", 0, "?"), V)]),
            ("ram", self.bar(field(d, "ram", 2, "0"), field(d, "ram", 0, "?"), field(d, "ram", 1, "?"))),
            ("disk", self.bar(field(d, "disk", 2, "0"), field(d, "disk", 0, "?"), field(d, "disk", 1, "?"))),
        ]
        sw = [
            ("os", [("Arch Linux", V), sep, (field(d, "os", 0, "x86_64"), V)]),
            ("kernel", [(field(d, "kernel", 0, "?").replace("cachyos", "arch"), V)]),
            ("pkgs", [(pk_pac, V), (" pacman", Dm)] + ([sep, (pk_flat, V), (" flatpak", Dm)] if pk_flat not in ("", "0") else [])),
            ("shell", [(field(d, "shell", 0, "?"), V), (" " + field(d, "shell", 1), Dm)]),
            ("wm", [(field(d, "wm", 0, "?"), V)] + ([sep, (field(d, "wm", 1), Dm)] if field(d, "wm", 1) else [])),
            ("theme", [(theme, V)]),
            ("term", [(field(d, "term", 0, "?"), V), (" " + field(d, "term", 1), Dm)]),
        ]
        se = [
            ("uptime", [(uptime, V)]),
            ("age", [(age, V), (" days" if age != "1" else " day", Dm)]),
        ]
        left = [(" " + ICONS["user"] + "  ", self.acc), (user, "\x1b[1m" + self.acc),
                (" on ", Dm), ("arch", "\x1b[1m" + self.ter)]
        header = self.render(left + [(" " * (PANEL_W - self.width(left)), V)])

        lines = [header, ""]
        lines.append(self.rule("╭", ICONS["hardware"], "hardware", "╮", self.acc))
        lines += [self.row(ICONS[k], k, v, self.acc) for k, v in hw]
        lines.append(self.rule("├", ICONS["software"], "software", "┤", self.ter))
        lines += [self.row(ICONS[k], k, v, self.ter) for k, v in sw]
        lines.append(self.rule("├", ICONS["session"], "session", "┤", self.sec))
        lines += [self.row(ICONS[k], k, v, self.sec) for k, v in se]
        lines.append(self.render([("╰" + "─" * (PANEL_W - 2) + "╯", self.border)]))
        dots = ["accent", "secondary", "tertiary", "red", "yellow", "green", "cyan", "blue", "magenta"]
        sw_segs = []
        for name in dots:
            sw_segs += [("●", fg(self.c[name])), ("  ", V)]
        sw_segs = sw_segs[:-1]
        pad = (PANEL_W - self.width(sw_segs)) // 2
        lines += ["", self.render([(" " * pad, V)] + sw_segs)]
        # blank lines still need the full width so the canvas rows line up
        return [l if l else " " * PANEL_W for l in lines]


# ------------------------------------------------------------ terminal ----

def cell_pixels():
    """Cell size in pixels from the terminal, or a typical 1:2.2 guess."""
    try:
        rows, cols, xp, yp = struct.unpack("HHHH", fcntl.ioctl(sys.stdout.fileno(), termios.TIOCGWINSZ, b"\0" * 8))
        if rows and cols and xp and yp:
            return xp / cols, yp / rows
    except OSError:
        pass
    return 10.0, 22.0


def cursor_row():
    """Ask the terminal where the cursor is. Returns 1-based row or None."""
    fd = sys.stdin.fileno()
    if not os.isatty(fd):
        return None
    old = termios.tcgetattr(fd)
    try:
        tty.setcbreak(fd, termios.TCSANOW)
        os.write(sys.stdout.fileno(), b"\x1b[6n")
        buf, end = b"", time.time() + 0.4
        while time.time() < end:
            r, _, _ = select.select([fd], [], [], max(0, end - time.time()))
            if not r:
                break
            buf += os.read(fd, 64)
            m = re.search(rb"\x1b\[(\d+);(\d+)R", buf)
            if m:
                return int(m.group(1))
    finally:
        termios.tcsetattr(fd, termios.TCSANOW, old)
    return None


def pidfile(owner):
    base = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
    return os.path.join(base, "archfetch-%d.pid" % owner)


def _unlink(path):
    try:
        os.unlink(path)
    except OSError:
        pass


# ----------------------------------------------------------- animation ----

def spin(ring, logo, pal, rows, cols, top, prompt_row, owner, size, need):
    """Background loop: redraw the canvas in place until fish stops us.

    Follows window resizes the way kitty moves text: when the window gets shorter
    than the prompt's row, everything scrolls up so the prompt stays on the last
    line; when it gets taller nothing moves back down.
    """
    out = sys.stdout.fileno()
    pf = pidfile(owner)

    def bye(*_):
        try:
            if open(pf).read().strip() == str(os.getpid()):
                _unlink(pf)
        except OSError:
            pass
        os._exit(0)

    signal.signal(signal.SIGTERM, bye)
    signal.signal(signal.SIGHUP, bye)
    prev, n = None, 1
    lines = size.lines
    t0 = time.monotonic()
    while True:
        try:
            os.kill(owner, 0)
            cur = os.get_terminal_size(out)
        except OSError:
            bye()
        if cur.columns < need:
            bye()               # the info lines rewrap, so the canvas rows are no longer known
        if cur.lines != lines:
            if prompt_row > cur.lines:
                top -= prompt_row - cur.lines
                prompt_row = cur.lines
            lines, prev = cur.lines, None
            if top + len(rows) <= 1:
                bye()           # scrolled out of sight
        frame = compose(ring[n % len(ring)], logo.frame(n), rows, cols, pal)
        parts = ["\x1b[%d;1H%s" % (top + i, row) for i, row in enumerate(frame)
                 if top + i >= 1 and (prev is None or prev[i] != row)]
        prev = frame
        if parts:
            # one write per frame so it never interleaves with fish's own output;
            # ESC7/ESC8 keep fish's cursor, ?2026 makes kitty show the frame at once
            data = ("\x1b[?2026h\x1b7" + "".join(parts) + "\x1b8\x1b[?2026l").encode()
            try:
                while data:
                    data = data[os.write(out, data):]
            except OSError:
                bye()
        n += 1
        delay = t0 + n / FPS - time.monotonic()
        if delay < -1:          # we were stopped or starved; don't race to catch up
            t0, delay = time.monotonic() - n / FPS, 0
        time.sleep(max(0.0, delay))


def main():
    args = sys.argv[1:]
    pal = Palette(load_colors())
    ring = load_ring()
    ry0, ry1, rx0, rx1 = ring_bounds(ring)

    if "--dump" in args:
        frame = compose(ring[0], Logo(10.0, 22.0).frame(0), range(MIN_H), range(W), pal)
        with open(os.path.join(HERE, "arch-logo.txt"), "w") as f:
            f.write("\n".join(re.sub(r"\x1b\[[0-9;]*m", "", r).rstrip() for r in frame) + "\n")
        return

    size = shutil.get_terminal_size((100, 40))
    info = Card(pal).build(panel_data())
    # Columns: the clip's ring, trimmed to 1 empty column each side, so the whole
    # thing also fits a half-screen tiled window. Rows: the clip's 27 when they fit
    # with the prompt, else just the ring's own rows.
    cols = range(max(0, rx0 - 1), min(W, rx1 + 1))
    need = len(cols) + GAP + PANEL_W + 1
    if size.columns < need:
        if size.columns > PANEL_W:      # too narrow for side by side: just the card
            sys.stdout.write("\n".join(info) + "\n")
        else:
            subprocess.run(["fastfetch", "--logo", "none"])
        return
    if size.lines >= MIN_H + PROMPT_LINES + 1:
        first, span = 0, MIN_H
    else:
        first, span = ry0, ry1 - ry0
    h = max(span, len(info))
    info_at = max(0, (h - len(info) + 1) // 2)     # card centred beside the ring
    rows = range(first, first + h)

    logo = Logo(*cell_pixels())
    frame = compose(ring[0], logo.frame(0), rows, cols, pal)
    sys.stdout.write("\n".join(r + (" " * GAP + info[i - info_at] if 0 <= i - info_at < len(info) else "") + "\x1b[0m\x1b[K"
                               for i, r in enumerate(frame)) + "\n")
    sys.stdout.flush()

    if "--static" in args or not sys.stdout.isatty() or os.environ.get("ARCHFETCH_STATIC"):
        return
    row = cursor_row()
    if row is None:
        return
    # the fish prompt prints a blank line, then PROMPT_LINES lines; near the bottom
    # of the window that scrolls everything up
    scroll = max(0, row + PROMPT_LINES - size.lines)
    top = row - h - scroll       # may be < 1 if the canvas scrolled partly off-screen
    if top + h <= 3:
        return
    owner = os.getppid()
    pf = pidfile(owner)
    try:
        os.kill(int(open(pf).read().strip()), signal.SIGTERM)   # a previous spinner from this shell
    except (OSError, ValueError):
        pass
    pid = os.fork()
    if pid:
        with open(pf, "w") as f:   # written here so fish can stop it right away
            f.write(str(pid))
        return
    os.setsid()
    devnull = os.open(os.devnull, os.O_RDWR)
    os.dup2(devnull, 0)
    os.dup2(devnull, 2)
    try:
        spin(ring, logo, pal, rows, cols, top, min(row + PROMPT_LINES, size.lines), owner, size, need)
    finally:
        os._exit(0)


if __name__ == "__main__":
    main()
