"""laptop_test.py - what garage.cmd (tools/garage.py) refuses and sends. A stand-in takes the place of ssh: no NAC, no car, no network."""
import os
import re
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOL = HERE.parent/'tools/garage.py'
FAKE = '''import os, sys
from pathlib import Path
log = Path(os.environ["FAKE_LOG"])
sent = sys.stdin.buffer.read()
log.write_bytes((log.read_bytes() if log.exists() else b"") + sys.argv[-1].encode() + b"\\n---\\n" + sent[:4000] + b"\\n===\\n")
sys.stdout.buffer.write(("garage-connected\\n" + os.environ.get("FAKE_SAYS", "")).encode()); sys.stdout.flush(); sys.exit(int(os.environ.get("FAKE_CODE", "0")))
'''
checks = failed = 0


def ok(name, is_, should):
    global checks, failed
    checks += 1
    if is_ != should:
        failed += 1
        print(f'FAIL  {name}: {is_!r} instead of {should!r}')


def run(ws, *words, **env):
    """(exit code, what it says, what reached the NAC)"""
    log = ws/'sent.log'
    log.unlink(missing_ok=True)
    done = subprocess.run([sys.executable, '-X', 'utf8', str(TOOL), *words, '--yes'], capture_output=True, stdin=subprocess.DEVNULL,
                          env={**os.environ, 'GARAGE_TEST_WS': str(ws), 'GARAGE_TEST_SSH': str(ws/'fake.py'), 'FAKE_LOG': str(log), **env})
    return done.returncode, (done.stdout+done.stderr).decode('utf-8', 'replace'), log.read_text(encoding='utf-8') if log.exists() else ''


with tempfile.TemporaryDirectory() as folder:
    ws = Path(folder)
    (ws/'fake.py').write_text(FAKE)
    template = (HERE.parent/'car/garage.conf').read_text(encoding='utf-8')
    # ---- the settings file belongs to the car: what drives it is taken from there
    for car, other in (('508', 'e2008'), ('e2008', '508')):
        (ws/car/'backup').mkdir(parents=True)
        (ws/'mark').write_bytes(b'02:00:00:12:34:56\0')
        with tarfile.open(ws/car/'backup/nac-backup-20260101-000000.tar', 'w') as tar:
            tar.add(ws/'mark', 'Data/mnt-wt/wifi/node/mac.txt')
        conf = ws/car/'garage.conf'
        code, said, sent = run(ws, car, 'settings')
        ok(f'{car}: made from the template and sent', (code, f'\ncar={car}\n' in sent, 'powertrain=' in re.sub('#.*', '', sent)), (0, True, False))
        kinds = {'508': 'hybrid', 'e2008': 'electric'}
        for name, text, good in (
                ('the other car', template.replace('\ncar=508\n', f'\ncar={other}\n'), False),
                ('no car', template.replace('\ncar=508\n', '\ncar=\n'), False),
                ('the powertrain of the other car', template.replace('\ncar=508\n', f'\ncar={car}\npowertrain={kinds[other]}\n'), False),
                ('petrol', template.replace('\ncar=508\n', f'\ncar={car}\npowertrain=petrol\n'), False),
                ('a word nobody knows', template.replace('\ncar=508\n', f'\ncar={car}\npowertrain=diesel\n'), False),
                ('its own powertrain', template.replace('\ncar=508\n', f'\ncar={car}\npowertrain={kinds[car]}\n'), True),
                ('Windows line ends', template.replace('\ncar=508\n', f'\ncar={car}\n').replace('\n', '\r\n'), True)):
            conf.write_bytes(text.encode('utf-8'))
            code, said, sent = run(ws, car, 'settings')
            ok(f'{car}, {name}', (code, bool(sent), f'does not fit the {car}' in said), (0, True, False) if good else (1, False, True))
        conf.unlink()

    # ---- the recovery
    for words, reached in ((('rescue',), ('rescue.sh acted; sh /opt/garage-rescue/rescue.sh status',)), (('rescue', 'watch'), ('rescue.sh mode watch',)), (('rescue', 'ON'), ('rescue.sh mode on',)),
                           (('rescue', 'test', '3'), ('rescue.sh test 3',)), (('rescue', 'reset'), ('rescue.sh reset',))):
        code, said, sent = run(ws, '508', *words)
        ok(' '.join(words), (code, [w for w in reached if w not in sent]), (0, []))
    for words in (('rescue', 'maybe'), ('rescue', 'test'), ('rescue', 'test', '0'), ('rescue', 'test', '10'), ('rescue', 'on', '3'), ('rescue', 'test', '3; reboot')):
        code, said, sent = run(ws, '508', *words)
        ok(f'{words} is refused', (code, sent), (1, ''))

print(f'{checks} checks, '+(f'{failed} FAILED' if failed else 'ALL PASSED'))
sys.exit(failed > 0)
