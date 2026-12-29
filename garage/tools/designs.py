"""designs.py - a design for the whole screen: a folder of car/designs with about.json, Main.qml, preview.jpg and what else it needs.
It only draws. What it may use comes from "stage" (car/qml/Stage.qml), and this check holds it to that before it goes to a car.

  python tools/designs.py              checks all of them
  python tools/designs.py put FOLDER   writes them there as they lie on a NAC (for the emulated one)
"""
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]/'car/designs'
GARAGE = HERE.parent/'qml'
KINDS = {'petrol', 'diesel', 'hybrid', 'electric'}
MOST, AREA = 4*1024*1024, 1920*720*3//2                # bytes of a design; dots of one picture (each takes four bytes of the NAC's memory)
TAKEN = 'anchors|antialiasing|baseline|baselineOffset|bottom|children|childrenRect|clip|data|enabled|focus|height|horizontalCenter|implicitHeight|implicitWidth|layer|left|opacity|parent|resources|right|rotation|scale|smooth|state|states|top|transform|transitions|verticalCenter|visible|width|x|y|z'
OWN = {'Big', 'Cell', 'ChargeCurve', 'Hills', 'Named', 'PowerMap', 'Strip', 'Text1'}               # Garage's own building blocks that only draw (tests/laptop_test.py looks at each). All others read, write or ask for something
NEVER = [(r'XMLHttpRequest|https?:|ftp:|file:', 'reads or sends something by itself'),
         (r'InternetApi|openUrlExternally|Qt\.quit|createQmlObject|WorkerScript|LocalStorage', 'uses something of the car or of Qt that a design does not need'),
         (r'\.\s*(garage|reader|ask|write)\b|\b(?:stage|past)\s*\.\s*(back|parent|keep|months|second)\b|\bstage\s*\[|\[\s*["\'](?:garage|reader|ask|write)', 'takes something from the stage that is not meant for a design'),
         (r'Animation\.Infinite|loops\s*:|FrameAnimation|AnimatedImage|ShaderEffect|Particle', 'moves all the time: that costs the NAC power it needs elsewhere'),
         (r'=>|`|\blet\s|\bconst\s|\bclass\s|\.includes\(|\bfor\s*\(\s*var\s+\w+\s+of\b', 'is written for a newer Qt than the car has (5.5)')]


def size_of(data):
    """(width, height) of a PNG or JPEG, None if it is neither"""
    if data[:8] == b'\x89PNG\r\n\x1a\n':
        return struct.unpack('>II', data[16:24])
    i = 2 if data[:2] == b'\xff\xd8' else len(data)
    while i+9 < len(data) and data[i] == 0xff:
        if 0xc0 <= data[i+1] <= 0xcf and data[i+1] not in (0xc4, 0xc8, 0xcc):
            h, w = struct.unpack('>HH', data[i+5:i+9])
            return w, h
        i += 2+struct.unpack('>H', data[i+2:i+4])[0]
    return None


def bare(text):
    """without remarks; what stands between quotes stays"""
    return re.sub(r'("(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\')|//[^\n]*|/\*.*?\*/', lambda m: m.group(1) or ' ', text, flags=re.S)


def block(text, at):
    """what stands between the { before `at` and its own }"""
    depth, i = 1, at
    while i < len(text) and depth:
        depth += {'{': 1, '}': -1}.get(text[i], 0)
        i += 1
    return text[at:i]


def files(folder):
    """{name: bytes} of a design, with its own list of checksums"""
    all_ = {f.name: f.read_bytes().replace(b'\r\n', b'\n') if f.suffix in ('.qml', '.js', '.json') else f.read_bytes() for f in sorted(folder.iterdir()) if f.is_file()}
    all_.pop('files.md5', None)
    all_['files.md5'] = ''.join(f'{hashlib.md5(d).hexdigest()}  {n}\n' for n, d in all_.items()).encode()
    return all_


def check(folder):
    """-> what is wrong with it, in words; an empty list if it may go to a car"""
    if not folder.is_dir():
        return ['there is no such folder']
    bad, have = [], files(folder)
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,23}', folder.name) or folder.name in ('none', 'live'):              # both have a meaning of their own (helper.sh)
        bad.append('its folder is not named with small letters, digits and "-", or is named "none" or "live"')
    bad += [f'there is a folder in it: {f.name}' for f in folder.iterdir() if f.is_dir()]
    bad += [f'{n}: only .qml, .js, .json, .png and .jpg' for n in have if n != 'files.md5' and not re.fullmatch(r'[A-Za-z0-9_-]+\.(qml|js|json|png|jpg)', n)]
    bad += [f'{n} is missing' for n in ('about.json', 'Main.qml', 'preview.jpg') if not have.get(n)]
    if sum(map(len, have.values())) > MOST:
        bad.append('it is larger than 4 MB')
    try:
        about = json.loads(have.get('about.json', b'{}'))
        if not (isinstance(about.get('name'), str) and 0 < len(about['name']) <= 24 and isinstance(about.get('line'), str) and len(about['line']) <= 120):
            bad.append('about.json: "name" (up to 24 letters) and "line" (up to 120)')
        if not (isinstance(about.get('cars'), list) and about['cars'] and set(about['cars']) <= KINDS):
            bad.append('about.json: "cars" is a list out of '+', '.join(sorted(KINDS)))
    except (ValueError, AttributeError):
        bad.append('about.json can not be read')
    for n, data in have.items():
        if n.endswith(('.png', '.jpg')):
            wide = size_of(data)
            if not wide or wide[0]*wide[1] > AREA:
                bad.append(f'{n}: not a picture that can be read' if not wide else f'{n}: {wide[0]} x {wide[1]} is too large')
        if not n.endswith(('.qml', '.js')):
            continue
        text = bare(data.decode('utf-8', 'replace'))
        for what, why in NEVER:
            m = re.search(what, text)
            if m:
                bad.append(f'{n} {why}: {m.group(0).strip()}')
        for m in re.finditer(r'^\s*\.?import\s+(.+?)\s*;?\s*$', text, re.M):
            w = m.group(1)
            if not re.fullmatch(r'QtQuick 2\.[0-5]|UiKit 1\.0|"\.\./\.\./qml"|"(\.\./\.\./qml/)?[A-Za-z0-9]+\.js"( as [A-Z]\w*)?', w):
                bad.append(f'{n} may not import {w}')
        for m in re.finditer(r'\bproperty\s+[\w<>]+\s+('+TAKEN+r')\b', text):
            bad.append(f'{n}: "{m.group(1)}" is a name of Qt itself')
        for m in re.finditer(r'\bTimer\s*\{', text):
            whole = block(text, m.end())
            t = re.findall(r'\binterval\s*:\s*([^\n;}]*)', whole)
            if ('repeat' in whole or re.search(r'\b(re)?start\s*\(', whole)) and not (len(t) == 1 and re.fullmatch(r'\d+', t[0].strip()) and int(t[0]) >= 500):
                bad.append(f'{n}: a timer that comes back more often than twice a second')
        if n.endswith('.qml'):
            mine = {x[:-4] for x in have if x.endswith('.qml')}
            for m in re.finditer(r'(?<![\w.])([A-Z]\w*)\s*\{', text):
                if (GARAGE/f'{m.group(1)}.qml').exists() and m.group(1) not in OWN | mine:
                    bad.append(f'{n} uses {m.group(1)}: of Garage\'s own building blocks only {", ".join(sorted(OWN))}')
    return bad


def all_of(base=HERE):
    return sorted(f for f in base.iterdir() if f.is_dir()) if base.is_dir() else []


if __name__ == '__main__':
    if sys.argv[1:2] == ['put']:
        for f in all_of():
            for n, d in files(f).items():
                (Path(sys.argv[2])/f.name).mkdir(parents=True, exist_ok=True)
                (Path(sys.argv[2])/f.name/n).write_bytes(d)
        sys.exit()
    wrong = 0
    for f in all_of():
        faults = check(f)
        wrong += bool(faults)
        print(f.name, f'{sum(map(len, files(f).values()))//1024} kB', 'good' if not faults else '\n  '+'\n  '.join(faults))
    sys.exit(1 if wrong else 0)
