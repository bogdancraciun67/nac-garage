"""make_skies.py - draws the three skies of the design Horizon: car/designs/horizon/electric.jpg, petrol.jpg, sport.jpg. 1920 x 720.

Own drawings, no picture of the car maker. Finished pictures cost the NAC nothing while it shows them; drawing them there would.
There is nothing in them that could be taken for a value: colours, a light behind "now", stars, lines on the water.
"""
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent.parent/'car/designs/horizon'
W, H, LINE, NOW = 1920, 720, 440, 1250                          # LINE, NOW: as in Main.qml
MOODS = {'electric': ('#03070f', '#0a1f3a', '#1b4a70', '#58b9e6', '#040b16', '#010307', 170),
         'petrol': ('#0a0610', '#2b1320', '#7a3417', '#ff9a4a', '#120a10', '#040203', 60),
         'sport': ('#0b0204', '#2c040b', '#8a0f1c', '#ff4a4a', '#120305', '#040001', 0)}


def rgb(text):
    return tuple(int(text[i:i+2], 16) for i in (1, 3, 5))


def down(size, *stops):                                         # a gradient from top to bottom: (place 0..1, colour)
    strip = Image.new('RGB', (1, size[1]))
    for y in range(size[1]):
        p = y/(size[1]-1)
        a, b = next((stops[i], stops[i+1]) for i in range(len(stops)-1) if p <= stops[i+1][0])
        f = (p-a[0])/(b[0]-a[0])
        strip.putpixel((0, y), tuple(round(m+(n-m)*f) for m, n in zip(rgb(a[1]), rgb(b[1]))))
    return strip.resize(size)


def draw(name):
    top, mid, low, glow, water, deep, stars = MOODS[name]
    r = random.Random(11)
    sky = down((W, LINE), (0, top), (.55, mid), (1, low))
    light = ImageChops.invert(Image.radial_gradient('L')).resize((1700, 1700), Image.BICUBIC).point(lambda v: round(150*(v/255)**2.6))
    mask = Image.new('L', (W, LINE))
    mask.paste(light, (NOW-850, LINE-850))
    sky.paste(Image.new('RGB', sky.size, rgb(glow)), (0, 0), mask)
    dots = Image.new('L', (W*2, LINE*2))
    pen = ImageDraw.Draw(dots)
    for _ in range(stars):
        x, y, s = r.random()*W*2, r.random()*r.random()*LINE*1.6, 1+r.random()*2
        pen.ellipse((x-s, y-s, x+s, y+s), fill=round(30+150*r.random()))
    sky.paste(Image.new('RGB', sky.size, 'white'), (0, 0), dots.resize(sky.size, Image.LANCZOS))
    out = Image.new('RGB', (W, H))
    out.paste(sky, (0, 0))
    out.paste(down((W, H-LINE), (0, water), (1, deep)), (0, LINE))
    lines = Image.new('L', (W, H))
    pen = ImageDraw.Draw(lines)
    for _ in range(46):
        x, y = r.random()*W, LINE+6+r.random()**1.6*(H-LINE)
        pen.line((x, y, x+20+r.random()*130, y), fill=24)
    out.paste(Image.new('RGB', (W, H), '#a0cdeb'), (0, 0), lines)
    random.seed(5)
    grain = Image.effect_noise((W, H), 5).filter(ImageFilter.GaussianBlur(.6))      # against visible steps in the dark
    out = ImageChops.add(out, Image.merge('RGB', [grain]*3), 1, -128)
    out.save(HERE/f'{name}.jpg', quality=88, optimize=True)
    print(name, (HERE/f'{name}.jpg').stat().st_size//1024, 'kB')


if __name__ == '__main__':
    for n in MOODS:
        draw(n)
