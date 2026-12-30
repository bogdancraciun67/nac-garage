"""make_games_art.py - the pictures of the games on the page "Break" (car/icons/play_*), out of tools/art/games.html: drawn there, taken with the invisible Edge
of this PC, cut and saved here. Nothing goes to the internet, and nothing is copied from anywhere.   make_games_art.py posters DIR   the small pictures of the
page itself, cut out of pictures of the games (tests/desk/pages.py, break-*.png)"""
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
OUT = HERE.parent/'car/icons'


def scene(name):
    edge = next(p for p in (Path(x)/'Microsoft/Edge/Application/msedge.exe' for x in ('C:/Program Files (x86)', 'C:/Program Files')) if p.exists())
    top = tempfile.mkdtemp(prefix='games-edge-')
    to = Path(top)/'x.png'
    try:
        subprocess.run([str(edge), '--headless=new', '--disable-gpu', '--no-first-run', '--disable-extensions', '--hide-scrollbars', f'--user-data-dir={top}/user', '--window-size=1920,720', '--force-device-scale-factor=1',
                        '--default-background-color=00000000', f'--screenshot={to}', f'{(HERE/"art/games.html").as_uri()}?scene={name}'], capture_output=True, timeout=90)
        for _ in range(20):
            if to.exists() and to.stat().st_size:
                break
            time.sleep(.5)
        return Image.open(to).convert('RGBA').copy()
    finally:
        shutil.rmtree(top, ignore_errors=True)


def jpg(im, name, quality=86):
    im.convert('RGB').save(OUT/name, 'JPEG', quality=quality, optimize=True)


def png(im, name):
    box = im.getbbox()                          # without the empty edges
    im.crop(box).save(OUT/name, optimize=True)
    print(name, im.crop(box).size)


def poster(name):                               # the two that would show cut letters
    w, h, k = 264, 432, 4
    im = Image.new('RGB', (w*k, h*k))
    d = ImageDraw.Draw(im)
    a, b = ((23, 57, 79), (77, 47, 20)) if name == 'duel' else ((11, 21, 34), (24, 48, 74))
    for y in range(h*k):
        q = y/(h*k)
        c = [round(x+(z-x)*q) for x, z in zip(a, b)] if name == 'quiz' else [round(x+(8-x)*min(1, q/.45)) if q < .5 else round(8+(z-8)*max(0, (q-.55)/.45)) for x, z in zip(a, b)]
        d.line((0, y, w*k, y), fill=tuple(c))
    disc = lambda x, y, r, c: d.ellipse(((x-r)*k, (y-r)*k, (x+r)*k, (y+r)*k), fill=c)
    if name == 'duel':
        d.line((0, h*k//2, w*k, h*k//2), fill=(96, 106, 116), width=3*k)
        d.ellipse(((w/2-62)*k, (h/2-62)*k, (w/2+62)*k, (h/2+62)*k), outline=(96, 106, 116), width=3*k)
        for i in range(9, 0, -1):
            g = 14+round(12*(9-i)*.9)
            disc(158-i*8, 236+i*11, 17-i, (g+20, g+26, g+32))
        for x, y, c, e in ((96, 76, '#4fb8ff', '#1f5f8c'), (150, 352, '#ff9a3d', '#8c5320')):
            disc(x, y, 46, c); disc(x, y, 25, e)
        disc(158, 236, 21, 'white'); disc(158, 236, 11, '#8a98a6')
    else:
        for i, v in enumerate((30, 62, 96, 140, 120, 84, 104, 58)):
            d.rounded_rectangle(((22+28*i)*k, (400-v)*k, (22+28*i+23)*k, 400*k), 3*k, fill='#7fe08a' if i == 3 else '#3f8fca')
        f = ImageFont.truetype('C:/Windows/Fonts/bahnschrift.ttf', 210*k)
        d.text((w*k/2, 128*k), '?', font=f, fill='white', anchor='mm')
    return im.resize((w, h), Image.LANCZOS)


if __name__ == '__main__':
    if sys.argv[1:2] == ['posters']:
        for name, box in (('yourself', (575, 240, 810, 624)), ('night', (700, 0, 1140, 720)), ('fire', (740, 0, 1180, 720))):
            jpg(Image.open(Path(sys.argv[2])/f'break-{name}.png').convert('RGB').crop(box).resize((264, 432), Image.LANCZOS), f'play_{name}.jpg')
        for name in ('duel', 'quiz'):
            jpg(poster(name), f'play_{name}.jpg')
        sys.exit()
    jpg(scene('night').crop((0, 0, 1920, 330)), 'play_night_sky.jpg')
    jpg(scene('hill'), 'play_hill_sky.jpg')
    jpg(scene('fire'), 'play_fire_sky.jpg')
    s = scene('sprites')
    for i, name in enumerate(('me', 'grey', 'yellow', 'red', 'side', 'ghost')):
        png(s.crop((300*i, 0, 300*i+300, 220)), f'play_car_{name}.png')
    png(s.crop((0, 240, 220, 480)), 'play_cell.png')
    for i, (a, b) in enumerate(((230, 570), (570, 830), (900, 1100), (1180, 1300))):
        png(s.crop((a, 330, b, 720)), f'play_flame{i+1}.png')
