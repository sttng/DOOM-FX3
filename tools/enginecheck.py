#!/usr/bin/env python3
"""
enginecheck.py - build checks for the two engines in one ROM (tools/build.sh).

The one-player engine (SPLIT=0) and the split screen (SPLIT=1) are one source,
assembled twice; where they differ is in  if !SPLIT  blocks, or in blocks on one
of the flags that name what the split screen has (doom.asm: !TWOVIEWS,
!TWOPLAYERS, !HUDBARS, !FXWEAPON).  These checks catch a section switch that
only one engine makes: code then lands in a section the other engine does not
put it in (e.g. FX code left in ENGINE_GSUDATA, outside the FX code bank: the
FX, jumping there with R15 only, runs whatever is at that address in its own
bank).

  lint   (before assembling) In every block on the engine (if !SPLIT, if !SPLIT
         == 0, if !TWOPLAYERS ...), both branches must leave the same section
         current: a %section() in one branch needs the same switch in the other
         (or the block must switch back).
  syms   (after assembling both engines; build/doom0.sym, doom1.sym and the
         SECVISIT/SECLEAVE lines of build/asar0.log, asar1.log, printed by
         %section in src/macros.inc)
         1. Every label both engines have is in the same section in both.
         2. FX code: a label followed by an FX instruction is in a code section
            (tools/sections.json), and every  iwt r15,#X  (a jump within the
            program bank) goes to a label in the bank of the code it is in.
         3. One RAM map: a variable both engines have (a label in a RAM
            section) is at the same address in both, so what only one engine
            has comes after them in its section.  RAM_DIFFER lists the few
            that can not be (and must still differ).

usage:  python3 tools/enginecheck.py lint
        python3 tools/enginecheck.py syms [--build build] [--engines "0 1"]
Exit status 1 with a list of the problems found.
"""
import os, re, sys, json, glob, argparse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def sources():
    return sorted(glob.glob(os.path.join(ROOT, 'src', '**', '*.asm'), recursive=True) +
                  glob.glob(os.path.join(ROOT, 'src', '**', '*.inc'), recursive=True))

def rel(p):
    return os.path.relpath(p, ROOT)

def code_part(line):
    """The line without its comment (asar: ';' outside quotes)."""
    out, q = [], None
    for ch in line:
        if q:
            out.append(ch)
            if ch == q: q = None
        elif ch in '"\'':
            q = ch; out.append(ch)
        elif ch == ';':
            break
        else:
            out.append(ch)
    return ''.join(out).strip()

SECTION = re.compile(r'^%section\((\w+)\)')
ENGINE = re.compile(r'!(SPLIT|TWOVIEWS|TWOPLAYERS|HUDBARS|FXWEAPON)\b')   # (doom.asm: what differs between the engines)

#
#	>>>   LINT: A SECTION SWITCH IN ONLY ONE ENGINE   <<<
#
def lint():
    problems = []
    for path in sources():
        cur = None                  # the current section (None: inherited from the file before)
        stack = []                  # open if blocks: [engine block?, line, section before, after the first branch, in else?]
        for n, raw in enumerate(open(path, encoding='latin1'), 1):
            t = code_part(raw)
            if not t:
                continue
            if re.match(r'^if\b', t):
                eng = bool(ENGINE.search(t))    # (if !SPLIT, if !TWOPLAYERS == 0, or a condition with one)
                stack.append([eng, n, cur, None, False])
                continue
            if re.match(r'^(else|elseif)\b', t) and stack:
                b = stack[-1]
                if b[0]:
                    b[3] = cur      # the section after the first branch
                    cur = b[2]      # the second branch starts where the block started
                b[4] = True
                continue
            if re.match(r'^endif\b', t) and stack:
                b = stack.pop()
                if b[0]:
                    first = b[3] if b[4] else cur
                    second = cur if b[4] else b[2]
                    if first != second:
                        problems.append('%s:%d: engine block (to line %d) leaves section %s in one engine, %s in the other'
                                        % (rel(path), b[1], n, first or '(the one before)', second or '(the one before)'))
                        cur = first or second
                continue
            m = SECTION.match(t)
            if m:
                cur = m.group(1)
    return problems

#
#	>>>   RAM: ONE MAP   <<<
#
RAM_DIFFER = {      # labels both engines have at different addresses, and why
    'RAM1End': "the split screen's own variables are before it",
    'RAM7BEnd': "the split screen's own variables are before it",
    '_RLWallPlots': "behind the visible objects' pool (28 objects, split screen 27: view 1's fill a screen buffer hole)",
    '_RLClipRange': "behind the visible objects' pool",
    '_RLFloorStart': "behind the visible objects' pool",
    '_RLFloors': "behind _RLFloorStart, a byte per line of the view",
    '_RLWalls': "behind _RLFloorStart, a byte per line of the view",
}

def ram_labels(meta):
    """Labels defined (Name:) while a RAM section is current: name -> (section, file, line)."""
    out = {}
    for path in sources():
        cur = None
        for n, raw in enumerate(open(path, encoding='latin1'), 1):
            t = code_part(raw)
            if not t:
                continue
            m = SECTION.match(t)
            if m:
                cur = m.group(1); continue
            m = re.match(r'^([A-Za-z_]\w*):', t)
            if m and cur and meta.get(cur, {}).get('ram'):
                out.setdefault(m.group(1), (cur, rel(path), n))
    return out

def check_ram(meta, s0, s1):
    problems = []
    labels = ram_labels(meta)
    for name, (sec, f, n) in sorted(labels.items(), key=lambda x: (x[1][1], x[1][2])):
        if name not in s0 or name not in s1:
            continue
        if s0[name] != s1[name] and name not in RAM_DIFFER:
            problems.append('%s:%d: RAM: %s (%s) is at $%06X in the one-player engine, $%06X in the split screen: '
                            'what only one engine has goes after the variables both have' % (f, n, name, sec, s0[name], s1[name]))
        if s0[name] == s1[name] and name in RAM_DIFFER:
            problems.append('%s:%d: RAM: %s is at the same address in both engines now: take it out of RAM_DIFFER (tools/enginecheck.py)' % (f, n, name))
    for name in RAM_DIFFER:
        if name not in labels:
            problems.append('RAM_DIFFER (tools/enginecheck.py): %s is not a RAM label' % name)
    return problems

#
#	>>>   SYMBOL CHECKS   <<<
#
def load_syms(path):
    syms, inlabels = {}, False
    for l in open(path, encoding='latin1'):
        if l.startswith('['):
            inlabels = l.strip() == '[labels]'
            continue
        m = re.match(r'([0-9a-fA-F]{2}):([0-9a-fA-F]{4}) (\S+)$', l.strip())
        if inlabels and m and not m.group(3).startswith(':'):
            syms[m.group(3)] = (int(m.group(1), 16) << 16) | int(m.group(2), 16)
    return syms

def load_visits(path):
    """Each visit of a section: (name, start pc, end pc), from the SECVISIT/SECLEAVE prints."""
    visits, open_ = [], {}
    for l in open(path, encoding='latin1'):
        m = re.match(r'\s*SEC(VISIT|LEAVE) (\w+) ([0-9A-Fa-f$]+)', l)
        if not m:
            continue
        kind, name, pc = m.group(1), m.group(2), int(m.group(3).lstrip('$'), 16)
        if kind == 'VISIT':
            open_[name] = pc
        elif name in open_:
            s = open_.pop(name)
            if s < pc <= s + 0x20000:                   # (else a base change inside the visit: not usable)
                visits.append((name, s, pc))
    return visits

class Sections:
    def __init__(self, visits):
        self.v = sorted(visits, key=lambda x: x[1])
    def of(self, addr):
        for name, s, e in self.v:
            if s <= addr < e:
                return name
        return None
    def candidates(self, addr):
        """The sections a label at addr may be in: the one holding addr, and one that
        ends there (a label after a section's last byte, e.g. BANK00End)."""
        return {name for name, s, e in self.v if s <= addr <= e}

FX_OPS = set('''iwt ibt lms sms lm sm to from with move moves add adc sub sbc cmp and or xor bic not
    ldw stw ldb stb getb getbh getbl getbs getc romb ramb link jmp ljmp bra beq bne bpl bmi bcc bcs bvc
    bvs blt bge nop stop cache loop alt1 alt2 alt3 mult umult lmult fmult inc dec lsr asr rol ror div2
    swap sex hib lob merge sbk plot rpix color cmode'''.split())
DATA_OPS = set('db dw dl dd incbin fillbyte fill skip align table'.split())

def fx_code_labels():
    """Labels followed by an FX instruction (assembled under arch superfx), and the
    iwt r15 jumps: (file, line, the label before it, its target)."""
    code, jumps = {}, []
    for path in sources():
        arch, pending, last = '65816', [], None
        for n, raw in enumerate(open(path, encoding='latin1'), 1):
            t = code_part(raw)
            if not t:
                continue
            m = re.match(r'^arch\s+(\S+)', t)
            if m:
                arch = m.group(1); continue
            m = re.match(r'^([A-Za-z_]\w*):(.*)$', t)
            if m:
                pending.append(m.group(1)); last = m.group(1)
                t = m.group(2).strip()
                if not t:
                    continue
            op = t.split()[0].lower()
            if op.startswith('%'):                      # a macro
                mac = op[1:].split('(')[0]
                if mac in ('ds', 'cached', 'cachedds'):  # data
                    pending = []
                    continue
                if mac in ('align_pad', 'section', 'section_close', 'cacheb', 'cachee'):
                    continue                            # (no instruction)
                fx = True                               # an instruction macro (%add_i, %RAMB71 ...)
            elif op.startswith('!') or op.startswith('.') or re.match(r'^[\w.]+\s*=', t) or op in (
                    'if', 'else', 'elseif', 'endif', 'assert', 'incsrc', 'print', 'for', 'endfor', 'macro',
                    'endmacro', 'warn', 'error', 'base', 'org', 'pushpc', 'pullpc', 'check', 'namespace'):
                continue                                # (directives, sublabels, defines)
            else:
                fx = op in FX_OPS
            if arch == 'superfx' and fx:
                for p in pending:
                    code[p] = (rel(path), n)
                m = re.match(r'^iwt\s+r15\s*,\s*#\s*(?:lo16\()?\s*([A-Za-z_]\w*)', t, re.I)
                if m and last:
                    jumps.append((rel(path), n, last, m.group(1)))
            pending = []
    return code, jumps

def check_syms(build, engines):
    meta = json.load(open(os.path.join(ROOT, 'tools', 'sections.json')))
    eng = {}
    for e in engines:
        sym, log = os.path.join(build, 'doom%d.sym' % e), os.path.join(build, 'asar%d.log' % e)
        if os.path.exists(sym) and os.path.exists(log):
            eng[e] = (load_syms(sym), Sections(load_visits(log)))
    if not eng:
        return ['no build/doom<e>.sym with build/asar<e>.log']
    problems = []
    # 1. the same section in both engines
    if len(eng) == 2:
        (s0, sec0), (s1, sec1) = eng[0], eng[1]
        isram = lambda n: meta.get(n, {}).get('ram', False)
        for name in sorted(set(s0) & set(s1)):
            a, b = sec0.candidates(s0[name]), sec1.candidates(s1[name])
            if a and b and not (a & b) and not any(isram(n) for n in a | b):   # (RAM: by address, below)
                problems.append('%s: section %s in the one-player engine, %s in the split screen'
                                % (name, '/'.join(sorted(a)), '/'.join(sorted(b))))
        # 3. one RAM map
        problems += check_ram(meta, s0, s1)
    # 2. FX code in code sections; iwt r15 within the bank
    code, jumps = fx_code_labels()
    for e, (syms, secs) in eng.items():
        who = ('one-player engine', 'split screen')[e]
        for name, (f, n) in sorted(code.items()):
            if name not in syms:
                continue
            s = secs.of(syms[name])
            if s and not meta.get(s, {}).get('code', False):
                problems.append('%s:%d: FX code %s is in data section %s (%s)' % (f, n, name, s, who))
        for f, n, here, to in jumps:
            if here in syms and to in syms and (syms[here] >> 16) != (syms[to] >> 16):
                problems.append('%s:%d: iwt r15 from %s (bank $%02X) to %s (bank $%02X): another bank (%s)'
                                % (f, n, here, syms[here] >> 16, to, syms[to] >> 16, who))
    return problems

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('what', choices=('lint', 'syms'))
    ap.add_argument('--build', default=os.path.join(ROOT, 'build'))
    ap.add_argument('--engines', default='0 1', help='the engines assembled (build.sh: $ENGINES)')
    a = ap.parse_args()
    problems = lint() if a.what == 'lint' else check_syms(a.build, [int(e) for e in a.engines.split()])
    for p in problems:
        print('enginecheck: ' + p)
    if problems:
        sys.exit(1)
    print('enginecheck %s: ok' % a.what)

if __name__ == '__main__':
    main()
