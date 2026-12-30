"""make_icons.py - draws Garage's own icons (line drawings, no picture of the car maker is used).

  car/icons/            for the car's 1920x720 screen: tiles 192x141, as large as the stock ones there
  car/icons-800x480/    for the small screen (screen=7), and the emulator's: tiles 120x88

Every tile has three pictures, as the car's tile button expects them: NAME, NAME_click, NAME_disable. While a tile is pressed
the button paints its background in the theme's colour, so the pressed picture stays white in every theme.
"""
import math
import re
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent.parent
WHITE, GREY, RED = (237, 237, 255, 255), (110, 116, 130, 255), (211, 19, 36, 255)
OVER = 6                                # drawn six times as large, then scaled down


def gear(teeth=8, top=9.4, root=7.1):
    p = []
    for k in range(teeth):
        for turn, r in ((-0.27, root), (-0.17, top), (0.17, top), (0.27, root)):
            w = 2*math.pi*k/teeth+turn
            p.append(f'{12+r*math.sin(w):.2f} {12-r*math.cos(w):.2f}')
    return 'M'+' L'.join(p)+'Z M12 8.8a3.2 3.2 0 1 1 -0.01 0'


# 24 x 24 units, drawn with a line of 1.1 units
TILES = {
    'garage': 'M3 11.5L12 4l9 7.5 M5 10v10h14V10 M8 20v-7h8v7 M8 15.2h8 M8 17.6h8',
    'car': 'M4 19v-5.2l2.2-5.7h11.6L20 13.8V19 M4 13.8h16 M4 19h16 M7 16.4h1.8 M15.2 16.4H17',
    'drives': 'M3 13.5h18 M5.5 13.5V8 M9.2 13.5V4 M12.9 13.5v5 M16.6 13.5V6.5 M20 13.5v3',
    'bolt': 'M13 2L4 14h7l-1 8 9-12h-7l1-8z',
    'mods': 'M4 7h9 M17 7h3 M15 5v4 M4 17h3 M11 17h9 M9 15v4',
    'sport': 'M12 6a7.5 7.5 0 1 1 -0.01 0 M12 6V2.8 M9.4 2.8h5.2 M17.9 7.8l1.6-1.6 M12 13.5l3.2-4.2',
    'settings': gear(),
    'live': 'M3 15.5C5.2 15.5 5.4 9 7.4 9C9.2 9 9.2 12.4 10.6 12.4C12.4 12.4 12.3 4.5 14.6 4.5C17.2 4.5 16.6 15.5 21 15.5 M3 15.5h18 M6 15.5C7 19.8 9.6 19.8 10.6 15.5',
    'break': 'M5 9h11v6.5a4 4 0 0 1 -4 4H9a4 4 0 0 1 -4 -4z M16 10.5h1.8a2.3 2.3 0 0 1 0 5.4H16 M8.2 6q-1.4 -1.3 0 -2.8 M12.4 6q-1.4 -1.3 0 -2.8 M4 21.5h14',
    'designs': 'M3 6h18v12.5H3z M3 14.5l4.2-4.4 3.4 3.2 3.6-4.6 6.8 6.4 M6.2 21h11.6',
    'papers': 'M6 3h9l4 4v14H6z M15 3v4h4 M9 10.5h7 M9 13.8h7 M9 17.6l1.6 1.6 3-3.2',
    'seat_left': 'M8 3h4a1 1 0 0 1 1 1v9h5a1 1 0 0 1 1 1v3H8a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z M10 21h8 M14 17v4 M3 7q1.5 1.5 0 3 M3 12q1.5 1.5 0 3',
}


def arc(x1, y1, r, large, sweep, x2, y2):
    """a circle's arc between two points -> points on it"""
    dx, dy = x2-x1, y2-y1
    half = math.hypot(dx, dy)/2
    r = max(r, half)
    h = math.sqrt(max(0.0, r*r-half*half))*(1 if large != sweep else -1)
    cx, cy = (x1+x2)/2-h*dy/(2*half)*1, (y1+y2)/2+h*dx/(2*half)*1
    a, b = math.atan2(y1-cy, x1-cx), math.atan2(y2-cy, x2-cx)
    if sweep and b < a:
        b += 2*math.pi
    if not sweep and b > a:
        b -= 2*math.pi
    n = max(6, int(abs(b-a)*8))
    return [(cx+r*math.cos(a+(b-a)*k/n), cy+r*math.sin(a+(b-a)*k/n)) for k in range(1, n+1)]


def lines(path):
    """an SVG path (the commands used here: M L H V C Q A Z, large or small) -> list of (points, closed)"""
    words = re.findall(r'[A-Za-z]|-?\d*\.?\d+', path)
    need = dict(M=2, L=2, H=1, V=1, C=6, Q=4, A=7, Z=0)
    out, now, x, y, k, what = [], None, 0.0, 0.0, 0, ''
    while k < len(words):
        if words[k].isalpha():
            what = words[k]
            k += 1
        n = [float(w) for w in words[k:k+need[what.upper()]]]
        k += len(n)
        ox, oy = (x, y) if what.islower() else (0, 0)
        c = what.upper()
        if c == 'M':
            x, y = ox+n[0], oy+n[1]
            now = [[(x, y)], False]
            out.append(now)
            what = 'l' if what == 'm' else 'L'
        elif c in 'LHV':
            x, y = (ox+n[0] if c in 'LH' else x), (oy+n[-1] if c in 'LV' else y)
            now[0].append((x, y))
        elif c in 'CQ':
            p = [(ox+n[i], oy+n[i+1]) for i in range(0, len(n), 2)]
            for s in range(1, 17):
                t = s/16
                w = [(1-t)**2, 2*t*(1-t), t*t] if c == 'Q' else [(1-t)**3, 3*t*(1-t)**2, 3*t*t*(1-t), t**3]
                q = [(x, y)]+p
                now[0].append((sum(a*b[0] for a, b in zip(w, q)), sum(a*b[1] for a, b in zip(w, q))))
            x, y = p[-1]
        elif c == 'A':
            now[0].extend(arc(x, y, n[0], n[3] != 0, n[4] != 0, ox+n[5], oy+n[6]))
            x, y = ox+n[5], oy+n[6]
        else:
            now[1] = True
            x, y = now[0][0]
    return out


def stroke(draw, path, scale, dx, dy, colour, width, fill=None, mirror=0):
    for points, closed in lines(path):
        p = [((mirror-x if mirror else x)*scale+dx, y*scale+dy) for x, y in points]
        if fill:
            draw.polygon(p, fill=fill)
        if closed:
            p.append(p[0])
        w = width*scale
        draw.line(p, fill=colour, width=max(1, round(w)), joint='curve')
        for x, y in p:
            draw.ellipse((x-w/2, y-w/2, x+w/2, y+w/2), fill=colour)


def tile(path, colour, w, h, mirror=False):
    image = Image.new('RGBA', (w*OVER, h*OVER), colour[:3]+(0,))
    size = 0.74*h*OVER                  # the drawing fills three quarters of the height, as in the mockup (104 of 141)
    stroke(ImageDraw.Draw(image), path, size/24, (w*OVER-size)/2, (h*OVER-size)/2, colour, 1.1, mirror=24 if mirror else 0)
    return image.resize((w, h), Image.LANCZOS)


def car_from_above(height):
    """a sedan or small SUV seen from above; the wheels, the battery and the engine are drawn by the page"""
    width = height//2
    s = height*OVER/480
    image = Image.new('RGBA', (width*OVER, height*OVER), (237, 237, 255, 0))
    draw = ImageDraw.Draw(image)
    glass, dark, soft = (20, 34, 48, 255), (5, 9, 13, 255), (120, 137, 160, 255)
    for x, y in ((17, 84), (201, 84), (17, 344), (201, 344)):
        draw.rounded_rectangle((x*s, y*s, (x+22)*s, (y+58)*s), 6*s, fill=(70, 78, 92, 255))

    def part(path, colour, line, fill=None):
        stroke(draw, path, s, 0, 0, colour, line, fill)
    part('M120 6 C158 6 184 13 196 34 C206 52 209 82 209 114 C209 152 205 190 205 238 C205 300 209 340 208 388 C207 428 202 450 187 461 '
         'C168 472 144 474 120 474 C96 474 72 472 53 461 C38 450 33 428 32 388 C31 340 35 300 35 238 C35 190 31 152 31 114 '
         'C31 82 34 52 44 34 C56 13 82 6 120 6 Z', WHITE, 2.6, dark)
    part('M64 152 C68 108 74 62 86 20 M176 152 C172 108 166 62 154 20', soft, 1.3)
    part('M58 160 C90 142 150 142 182 160 L168 208 C148 201 92 201 72 208 Z', WHITE, 1.6, glass)
    part('M72 208 C67 252 67 296 73 338 M168 208 C173 252 173 296 167 338', WHITE, 1.4)
    part('M73 338 C94 331 146 331 167 338 L181 418 C152 430 88 430 59 418 Z', WHITE, 1.6, glass)
    part('M52 168 L66 212 C62 252 62 296 67 336 L52 392 C47 330 46 236 52 168 Z', soft, 1.2, glass)
    part('M188 168 L174 212 C178 252 178 296 173 336 L188 392 C193 330 194 236 188 168 Z', soft, 1.2, glass)
    part('M36 172 L18 166 C12 167 11 178 16 183 L35 188', WHITE, 1.8, dark)
    part('M204 172 L222 166 C228 167 229 178 224 183 L205 188', WHITE, 1.8, dark)
    part('M44 58 C48 40 58 28 78 22 M196 58 C192 40 182 28 162 22', WHITE, 3)
    part('M42 446 C52 456 66 460 84 462 M198 446 C188 456 174 460 156 462', RED, 3)
    return image.resize((width, height), Image.LANCZOS)


for folder, w, h, car in ((HERE/'car'/'icons', 192, 141, 472), (HERE/'car'/'icons-800x480', 120, 88, 315)):
    folder.mkdir(parents=True, exist_ok=True)
    total = 0
    for name, path in list(TILES.items())+[('seat_right', TILES['seat_left'])]:
        for end, colour in (('', WHITE), ('_click', (255, 255, 255, 255)), ('_disable', GREY)):
            tile(path, colour, w, h, name == 'seat_right').save(folder/(name+end), 'PNG', optimize=True)
    car_from_above(car).save(folder/'car_from_above', 'PNG', optimize=True)
    total = sum(f.stat().st_size for f in folder.iterdir())
    print(folder.relative_to(HERE), len(list(folder.iterdir())), 'files,', total, 'bytes')
