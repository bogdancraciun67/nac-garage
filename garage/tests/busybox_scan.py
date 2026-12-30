"""busybox_scan.py SCRIPTS  - looks for what the NAC's BusyBox 1.21.1 reads differently from every other shell tool. Finds nothing = good.
  awk    a variable, a blank and a bracket, as in  s = s (x ? "a" : "b"),  is a call of a function s for it: the program ends with an error
  grep   -x (the whole line) finds nothing without -F
  trap   after  trap '' CHLD  a command that is waited for only ends when all children have ended, also those in the background. So until the end of the function only tests, starts with & and exec"""
import re, sys
WORDS = 'if for while print printf return in exit else do next delete getline'.split()
KNOWN = WORDS + 'length substr index split sub gsub match sprintf int sin cos atan2 exp log sqrt rand srand tolower toupper close system fflush and or xor compl lshift rshift strftime mktime systime gensub'.split()
def bare(a):                                    # texts, patterns and remarks away, everything keeps its place
    out, i, last = [], 0, ''
    while i < len(a):
        c = a[i]
        if c == '"' or (c == '/' and (last in '(,~!&|{};\n' or last == '')):
            j = i + 1
            while j < len(a) and a[j] != c:
                j += 2 if a[j] == '\\' else 1
            out.append(c + '_' * (j - i - 1) + c); i = j + 1; last = c; continue
        if c == '#':
            j = a.find('\n', i); j = len(a) if j < 0 else j
            out.append(' ' * (j - i)); i = j; continue
        out.append(c)
        if not c.isspace() or c == '\n': last = c
        i += 1
    return ''.join(out)
n = 0
for f in sys.argv[1:]:
    t = open(f, encoding='utf-8').read()
    for m in re.finditer(r"\bawk\b[^\n'|]*'((?:[^']|'\\'')*)'", t):
        n += 1
        a = m.group(1); own = re.findall(r'function\s+(\w+)', a); code = bare(a); assert len(code) == len(a)
        for c in re.finditer(r'(?<![\w$])([A-Za-z_]\w*)(\s*)\(', code):
            name, gap = c.group(1), c.group(2)
            if name in KNOWN and not (gap and name not in WORDS): continue
            if name in own and not gap: continue
            line = t[:m.start(1) + c.start()].count('\n') + 1
            print(f'{f}:{line}: {name}{gap}(   in: {a.splitlines()[a[:c.start()].count(chr(10))].strip()[:140]}')
        # the end of the list is said on the error output, so that a test only sees what was found
    alone = False
    for k, line in enumerate(t.splitlines(), 1):
        code = line.split(' # ')[0].strip()
        if line.startswith('}'): alone = False
        if alone and not re.fullmatch(r"(#.*|fi|(if )?\[ [^]]*\](; then)?|(if \[ [^]]*\]; then )?[^;|&]*(</dev/null|2>&1|>/dev/null|&1)[^;|]* &( fi)?|exec .*)?", code): print(f"{f}:{k}: waits after trap '' CHLD: {code[:140]}")
        if re.search(r"trap '' (SIG)?CHLD", code):
            alone = True
            if not re.search(r"trap '' (SIG)?CHLD(;[^;|]* &)?$", code): print(f"{f}:{k}: more on the line of trap '' CHLD: {code[:140]}")
        for g in re.finditer(r'\bgrep((?: -\w+)+)', line.split(' # ')[0]):
            if 'x' in g.group(1) and 'F' not in g.group(1): print(f'{f}:{k}: grep{g.group(1)}   without -F')
print(n, 'awk programs looked at', file=sys.stderr)
