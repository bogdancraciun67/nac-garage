"""make_designs.py - the shared parts of the designs (garage/design/shared) and the pictures they need.

  python -X utf8 tools/make_designs.py            copies the shared parts into every design that uses them
  python -X utf8 tools/make_designs.py pictures   also paints wood, chrome ring, sky and planets anew (needs Pillow and numpy)
A design has to be complete in its own folder: that is why the shared parts are copied. Change them only in design/shared.
"""
import re
import sys
from pathlib import Path

APP = Path(__file__).resolve().parents[1]
SHARED, DESIGNS = APP/'design/shared', APP/'car/designs'


def share():
    parts = {f.stem: f.read_bytes().replace(b'\r\n', b'\n') for f in SHARED.glob('*.qml')}
    for d in sorted(x for x in DESIGNS.iterdir() if x.is_dir() and x.name != 'horizon'):
        text = '\n'.join(f.read_text(encoding='utf-8') for f in d.glob('*.qml') if f.stem not in parts)
        for name, data in parts.items():
            to = d/f'{name}.qml'
            if re.search(rf'(?<![\w.]){name}\s*\{{', text):
                to.write_bytes(data)
            elif to.exists():
                to.unlink()


def pictures():
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter
    r = np.random.default_rng(504)

    def noise(w, h, cw, ch):                      # soft noise with grains of cw x ch dots
        n = r.random((max(2, h//ch+2), max(2, w//cw+2)))*255
        return np.asarray(Image.fromarray(n.astype('uint8')).resize((w, h), Image.BICUBIC), float)/255-.5

    # ---- wood
    w, h = 1920, 720
    y = np.arange(h)[:, None]+60*noise(w, h, 700, 120)+14*noise(w, h, 260, 30)
    grain = .5+.5*np.sin(y/7.5+5*noise(w, h, 900, 60))
    v = .62+.20*grain+.22*noise(w, h, 420, 3)+.10*noise(w, h, 60, 2)
    v *= (1-.35*np.abs(np.linspace(-1, 1, h))[:, None]**2)
    wood = np.clip(v[..., None]*np.array([118, 66, 34]), 0, 255).astype('uint8')
    Image.fromarray(wood).save(DESIGNS/'chrome/wood.jpg', quality=86)

    # ---- the chrome ring with its cream face, 600 dots
    s = 1200
    yy, xx = np.mgrid[0:s, 0:s]
    dx, dy = (xx-s/2+.5)/(s/2), (yy-s/2+.5)/(s/2)
    rad, ang = np.hypot(dx, dy), np.arctan2(dy, dx)
    ring = .55+.30*np.cos(2*ang+1.2)+.22*np.cos(5*ang-.6)*.6-.18*dy
    out = np.zeros((s, s, 4))
    chrome = np.clip(ring*(1-1.2*np.abs((rad-.92)/.08)**2*.45), .12, 1)
    out[..., :3] = chrome[..., None]*np.array([236, 238, 242])
    face = np.clip(1.02-.16*rad**3-.10*dy, 0, 1)[..., None]*np.array([242, 231, 204])
    inside, lip = rad < .835, (rad >= .835) & (rad < .855)
    out[inside, :3] = face[inside]
    out[lip, :3] = np.array([70, 58, 44])
    out[..., 3] = np.clip((.985-rad)*s/2/1.5, 0, 1)*255
    shadow = np.clip((1-rad)/.02, 0, 1)*110
    out[..., 3] = np.maximum(out[..., 3], np.where(rad >= .985, shadow, 0))
    Image.fromarray(np.clip(out, 0, 255).astype('uint8'), 'RGBA').resize((600, 600), Image.LANCZOS).save(DESIGNS/'chrome/ring.png', optimize=True)

    # ---- the sky of Orbit
    sky = np.zeros((h, w, 3))
    c = np.clip(.5+noise(w, h, 640, 300)+.5*noise(w, h, 260, 160), 0, 1)
    gy, gx = np.mgrid[0:h, 0:w]
    halo = np.exp(-(((gx-640)/620)**2+((gy-372)/330)**2))
    sky += (c**2)[..., None]*np.array([16, 20, 48])+halo[..., None]*np.array([10, 34, 58])+np.array([2, 3, 9])
    im = Image.fromarray(np.clip(sky+r.normal(0, 1.2, sky.shape), 0, 255).astype('uint8'))
    d = ImageDraw.Draw(im)
    for _ in range(520):
        x, y0, b = int(r.integers(w)), int(r.integers(h)), int(255*r.random()**2.2)+30
        b = min(255, b)
        if y0 > 580 or x > 1420 and y0 < 570 or y0 < 100 and (x < 820 or x > 1220):               # words stand there: a star beside a number looks like a full stop
            continue
        d.point((x, y0), (b, b, min(255, b+12)))
        if b > 235:
            d.ellipse((x-1, y0-1, x+1, y0+1), fill=(b, b, 255))
    im.save(DESIGNS/'orbit/space.jpg', quality=88)

    # ---- its planets, 380 dots
    s = 760
    yy, xx = np.mgrid[0:s, 0:s]
    dx, dy = (xx-s/2+.5)/(s/2*.94), (yy-s/2+.5)/(s/2*.94)
    rad = np.hypot(dx, dy)
    z = np.sqrt(np.clip(1-rad**2, 0, 1))
    light = np.clip(.62*z-.38*dx-.42*dy, 0, 1)
    band = 1+.16*np.sin(dy*13+2.4*noise(s, s, 420, 130)+dx*1.6)+.22*noise(s, s, 330, 40)
    for name, base, edge in (('dark', (26, 38, 58), (60, 90, 130)), ('blue', (52, 172, 218), (150, 240, 255)), ('green', (118, 168, 40), (215, 250, 130)), ('orange', (222, 112, 34), (255, 200, 130))):
        rgb = (light*.85+.22)[..., None]*band[..., None]*np.array(base)+(np.clip(rad, 0, 1)**9*.55)[..., None]*np.array(edge)
        a = np.clip((1-rad)*s/2/1.4, 0, 1)*255
        out = np.dstack([np.clip(rgb, 0, 255), a]).astype('uint8')
        Image.fromarray(out, 'RGBA').resize((380, 380), Image.LANCZOS).save(DESIGNS/f'orbit/{name}.png', optimize=True)


if __name__ == '__main__':
    if sys.argv[1:] == ['pictures']:
        pictures()
    share()
    for d in sorted(x for x in DESIGNS.iterdir() if x.is_dir()):
        print(d.name, sum(f.stat().st_size for f in d.iterdir())//1024, 'kB:', ', '.join(sorted(f.name for f in d.iterdir())))
