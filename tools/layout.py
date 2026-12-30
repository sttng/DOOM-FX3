#!/usr/bin/env python3
"""
layout.py - ROM layout ("linker") for the asar build of DOOM-FX.

asar has no linker, so section placement lives in build/gen/layout.inc (asar is
used with the 'norom' mapper: a section's "real" value is its file offset,
its "pc" value the address the code/data is assembled for).  This tool
measures every section (assembling with the current layout) and places the
relocatable ones, up to 6 rounds until build/gen/layout.inc stops changing; it also
writes build/gen/layout_end.inc (PRINT_LAYOUT).  Section metadata (kind, home bank,
code or data) comes from tools/sections.json.

Both engines in one ROM (MERGED=1, build.sh's default): both are measured
(SPLIT=0 and 1), up to 8 rounds.  A section both assemble alike is placed
once; code, data of another size and the "private" sections of
tools/merged.json are each engine's own (the split screen's code moves to
other banks, a bank's sections together, its FX code to a free 32 KB LoROM
half bank).  build/gen/layout.inc then has if !SPLIT blocks and the
!xsec<engine>_<section>_cpu addresses of both engines; build/merged.json
tells merge.py which sections are whose.

ROM map (FX3, 4 MB; README "Cartridge and memory map"):

  file $000000-$1FFFFF  GamePak ROM, seen by the FX and the CPU
                        CPU/FX $00-$3F:$8000 (LoROM) and $40-$5F (linear);
                        sections are assembled for those
  file $200000-$2FFFFF  GamePak ROM too on the FX3 (the FX reads banks $40-$6F
                        linearly, the CPU too): FX data that no longer fits
                        the first 2 MB, assembled for $60-$6F; CPU-only data
                        that does not fit the last MB, assembled for $E0-$EF
  file $300000-$3FFFFF  Super NES ROM, CPU only, $F0-$FF:$0000-$FFFF (linear,
                        in the CPU ROM window $C0-$FF)

Placement rules
  * absolute sections (fixed LOAD/ORG in the source) stay where they are
  * sections listed in regions.json (below) as "snesrom" (CPU-only data) are
    placed in the Super NES ROM (64 KB banks $F0-$FF), then from the top of
    file $200000-$2FFFFF down
  * every other section first tries its home bank in the GamePak ROM (the
    bank of the original link: code sections MUST stay there because
    of 16-bit jsr/jmp and data-bank assumptions); data sections that do
    not fit move to any GamePak bank with room, the first 2 MB first
  * "lorom" sections (RORG=$8000 originally) stay inside one 32 KB half
    bank, the rest inside one 64 KB bank unless marked "crossok"

regions.json: a data set's own data/regions.json if there is one, else
tools/regions.json.  The 2 MB builds (tools/mk2mb.py)
copy tools/regions-2mb.json there, which lists no "snesrom" sections, so
everything goes to the GamePak ROM and the ROM is 2 MB.

usage:  python3 tools/layout.py [--asar asar] [--report]
"""
import os, re, sys, json, subprocess, argparse, fnmatch

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GEN = os.path.join(ROOT, 'build', 'gen')
LAYOUT = os.path.join(GEN, 'layout.inc')
LAYOUT_END = os.path.join(GEN, 'layout_end.inc')
GAMEPAK2 = (0x000000, 0x200000)     # the first 2 MB (LoROM for code, as on a Super FX)
GAMEPAK = (0x000000, 0x300000)      # (FX3) all the FX reads: banks $40-$6F
SHARED = (0x200000, 0x300000)       # FX data upwards, CPU-only data downwards
SNES_LO = (0x300000, 0x300000)      # (the 8 MB map's LoROM window: none in the 4 MB map)
SNES_HI = (0x300000, 0x400000)

SPLIT = int(os.environ.get('SPLIT', '1'))    # the engine assembled (doom.asm !SPLIT)
MERGED = int(os.environ.get('MERGED', '0'))  # 1: both engines in one ROM (place_merged)

def defines(split):
    return ['--define', 'SPLIT=%d' % split, '--define', 'MERGED=%d' % MERGED]

def load_meta(split=None):
    # (the same for both engines: the RAM sections are at the same addresses)
    return json.load(open(os.path.join(ROOT, 'tools', 'sections.json')))

def load_regions():
    p = os.path.join(ROOT, 'data', 'regions.json')         # (the data set's own: the 2 MB builds)
    if not os.path.exists(p):
        p = os.path.join(ROOT, 'tools', 'regions.json')
    return json.load(open(p)) if os.path.exists(p) else {}

def region_of(name, regions):
    for pat, reg in regions.items():
        if pat == '_comment': continue    # (section names start with _ too: _CHARDEF*)
        if fnmatch.fnmatchcase(name, pat): return reg
    return 'gamepak'

def readlines(path):
    return open(path).readlines() if os.path.exists(path) else []

def parse_layout(path):
    lay = {}
    for l in readlines(path):
        m = re.match(r'!sec_(\w+)_(real|pc|ram)\s*=\s*\$?([0-9A-Fa-f]+)', l)
        if m:
            n, k, v = m.groups()
            lay.setdefault(n, {})[k] = int(v, 16) if k != 'ram' else int(v)
    return lay

def file_to_pc(off, kind, cpuonly=False):
    """file offset -> address the section is assembled for"""
    if off < 0x200000:
        if kind == 'lorom': return ((off >> 15) << 16) | 0x8000 | (off & 0x7FFF)
        return 0x400000 + off
    if off < 0x300000 and not cpuonly:
        return 0x400000 + off           # FX/CPU $60-$6F
    return 0xC00000 + off               # CPU $E0-$FF

def measure(asar, split=None):
    """assemble (with every assert removed: cached constants / GSU pads may be
    stale while sections move, tools/fixup.py refreshes them) and collect the
    section end positions printed with PRINT_LAYOUT"""
    import tempfile, shutil, glob
    tmp = tempfile.mkdtemp(prefix='doomfx_lay_')
    try:
        # sections may sit at stale positions while measuring: no bank-border checks
        top = open(os.path.join(ROOT, 'doom.asm'), encoding='latin1').read()
        open(os.path.join(tmp, 'doom.asm'), 'w', encoding='latin1').write(
            top.replace('norom', 'norom\ncheck bankcross off', 1))
        for f in glob.glob(os.path.join(ROOT, 'src', '**', '*'), recursive=True) + glob.glob(os.path.join(GEN, '*')):
            if os.path.isdir(f): continue
            rel = os.path.relpath(f, ROOT); dst = os.path.join(tmp, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            if not f.endswith(('.asm', '.inc')):    # (not source text: build/gen/MUSIC_D.C, byte for byte)
                shutil.copyfile(f, dst); continue
            txt = open(f, encoding='latin1').read()
            txt = re.sub(r'(?m)^(\s*)assert\b.*$', r'\1; (assert removed for layout measurement)', txt)
            txt = re.sub(r'(?m)^(\s*)check bankcross full', r'\1check bankcross off', txt)
            open(dst, 'w', encoding='latin1').write(txt)
        os.symlink(os.path.realpath(os.path.join(ROOT, 'data')), os.path.join(tmp, 'data'))
        out = subprocess.run([asar, '-I.', '--define', 'PRINT_LAYOUT=1'] + defines(SPLIT if split is None else split) + ['--fix-checksum=off',
                              'doom.asm', os.path.join(tmp, '_measure.sfc')], cwd=tmp, capture_output=True, text=True)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    ends = {}
    for l in out.stdout.splitlines() + out.stderr.splitlines():
        m = re.match(r'SECEND (\w+) ([0-9A-Fa-f]+) ([0-9A-Fa-f]+)', l.strip())
        if m: ends[m.group(1)] = (int(m.group(2), 16), int(m.group(3), 16))
    return ends, out

def place(meta, sizes, regions):
    used = []  # (start, end, name)
    def free(a, b):
        for s, e, n in used:
            if a < e and s < b: return False
        return True
    for n, m in meta.items():
        if m['kind'] == 'fixed' and not m['ram']:
            off = m['file']; sz = sizes.get(n, m.get('size', 0))
            if sz: used.append((off, off + sz, n))
    placement = {}
    reloc = [n for n, m in meta.items() if m['kind'] in ('reloc', 'lorom') and sizes.get(n, 0) > 0]
    reloc.sort(key=lambda n: (0 if meta[n]['code'] else 1, -sizes[n]))
    def window(n, off, kind):
        if meta[n].get('crossok'): return 0, 1 << 24
        if SNES_LO[0] <= off < SNES_LO[1] or kind == 'lorom': span = 0x8000
        else: span = 0x10000
        return off - off % span, off - off % span + span
    def try_fit(n, lo, hi, align=1, kind=None, down=False):
        sz = sizes[n]
        cands = sorted(set([lo] + [e for s, e, _ in used if lo <= e < hi] + list(range(lo - lo % 0x8000 + 0x8000, hi, 0x8000))))
        if down:    # (from the top: below a used start or a bank end)
            cands = sorted(set([s - sz for s, e, _ in used if lo < s <= hi] + [hi - sz] +
                               [b - sz for b in range(lo - lo % 0x10000 + 0x10000, hi, 0x10000)]), reverse=True)
            cands = [c - c % align for c in cands if c >= lo]
        mib = meta[n].get('min_in_bank', 0)      # e.g. colourmaps: page >= $80
        for c in cands:
            c = (c + align - 1) // align * align
            if c % 0x10000 < mib: c = c - c % 0x10000 + mib
            w0, w1 = window(n, c, kind or meta[n]['kind'])
            if c + sz <= min(hi, w1) and free(c, c + sz):
                return c
        return None
    for n in reloc:
        m = meta[n]; sz = sizes[n]; align = m.get('align', 1)
        reg = region_of(n, regions)
        if reg == 'snesrom':
            if m['code']:
                raise SystemExit('%s: code sections cannot be moved to the Super NES ROM yet' % n)
            c = try_fit(n, SNES_HI[0], SNES_HI[1], align)
            if c is None: c = try_fit(n, SHARED[0], SHARED[1], align, down=True)
            if c is None: raise SystemExit('Super NES ROM full: cannot place %s ($%X bytes)' % (n, sz))
        else:
            home = m['home_file']
            bank0 = home - home % 0x10000
            # (a home outside the GamePak ROM - the level images' Super NES ROM bank -
            #  is no home there: any GamePak bank)
            c = try_fit(n, bank0, bank0 + 0x10000, align) if home < GAMEPAK[1] else None
            if c is None:
                if m['code']:
                    raise SystemExit('code section %s ($%X bytes) does not fit its home bank $%02X' % (n, sz, 0x40 + bank0 // 0x10000))
                c = try_fit(n, GAMEPAK2[0], GAMEPAK2[1], align)
                if c is None: c = try_fit(n, SHARED[0], SHARED[1], align)
                if c is None:
                    raise SystemExit('GamePak ROM full: cannot place %s ($%X bytes)' % (n, sz))
        used.append((c, c + sz, n)); placement[n] = c
    return placement, used

def write_layout(meta, placement, path, regions):
    lines = [';', ';\tSECTION PLACEMENT  (generated by tools/layout.py - do not edit by hand)', ';',
             ';\treal = file offset (asar norom), pc = address the section is assembled for', ';']
    for n, m in meta.items():
        if m['ram']:
            real, pc = 0, m['pc']          # RAM: skip only, nothing is emitted
        elif m['kind'] == 'fixed':
            real, pc = m['file'], m['pc']
        else:
            real = placement.get(n, m['home_file'])
            pc = file_to_pc(real, m['kind'], region_of(n, regions) == 'snesrom') if not m.get('runpc') else m['runpc']
        lines.append('!sec_%s_real = $%06X\t\t; %s' % (n, real, 'RAM' if m['ram'] else
                     ('GamePak' if real < GAMEPAK[1] and region_of(n, regions) != 'snesrom' else 'Super NES ROM')))
        lines.append('!sec_%s_pc = $%06X' % (n, pc))
        lines.append('!sec_%s_ram = %d' % (n, 1 if m['ram'] else 0))
        if not m['ram']:   # CPU address of the section's ROM start (_real/_pc are advanced to the section end while assembling; _cpu is not)
            lines.append('!sec_%s_cpu = $%06X' % (n, file_to_pc(real, m['kind'], region_of(n, regions) == 'snesrom') if m['kind'] != 'fixed' else pc))
    open(path, 'w').write('\n'.join(lines) + '\n')
    # end-of-assembly section positions for the next measurement
    pr = [';', ';\tSECTION END POSITIONS (generated by tools/layout.py), printed with PRINT_LAYOUT', ';']
    for n in meta:
        pr.append('print "SECEND %s ",hex(!sec_%s_real)," ",hex(!sec_%s_pc)' % (n, n, n))
    open(os.path.join(os.path.dirname(path), 'layout_end.inc'), 'w').write('\n'.join(pr) + '\n')

# ---------------------------------------------------------------- both engines in one ROM
#
# MERGED=1: the one-player engine (SPLIT=0, engine 0) and the split screen (SPLIT=1,
# engine 1) are assembled separately into one ROM (tools/merge.py puts them together).
# Data both engines assemble the same is placed once; code, and data that differs
# (other sizes, or tools/merged.json "private"), is each engine's own: engine 0's where
# the one-engine layout puts it, engine 1's code in other banks (a bank's code sections
# move together: 16-bit calls), its FX code (fixed in bank 0 for engine 0) in a free
# 32 KB LoROM half bank of the first 2 MB.  Fixed sections listed in merged.json
# "engine0" (the reset vector) are engine 0's only.
#
# build/gen/layout.inc then holds  if !SPLIT / else / endif  blocks for what differs, and
# !xsec<engine>_<section>_cpu of every engine's own section for both (the handover);
# build/merged.json lists every section's place and size per engine for merge.py.

def load_merged_cfg():
    return json.load(open(os.path.join(ROOT, 'tools', 'merged.json')))

def parse_layout_cfg(path, cfg):
    lay = {}; state = None
    for l in readlines(path):
        t = l.strip()
        if t.startswith('if !SPLIT'): state = 1; continue
        if t.startswith('else'): state = 0; continue
        if t.startswith('endif'): state = None; continue
        if state is not None and state != cfg: continue
        m = re.match(r'!sec_(\w+)_(real|pc|ram)\s*=\s*\$?([0-9A-Fa-f]+)', t)
        if m:
            n, k, v = m.groups()
            lay.setdefault(n, {})[k] = int(v, 16) if k != 'ram' else int(v)
    return lay

def place_merged(metas, sizes, regions, mcfg):
    used = []       # (start, end, name, engine or None)
    plac = {0: {}, 1: {}}
    kinds1 = {}     # engine 1's sections placed differently from their kind
    pats = mcfg.get('private', [])
    def private(n):
        m0 = metas[0][n]
        return bool(m0['code'] or sizes[0].get(n, 0) != sizes[1].get(n, 0) or
                    any(fnmatch.fnmatchcase(n, p) for p in pats))
    def free(a, b):
        for s_, e_, n_, c_ in used:
            if a < e_ and s_ < b: return False
        return True
    def window(n, off, kind, crossok=False):
        if crossok: return 0, 1 << 24
        span = 0x8000 if kind == 'lorom' else 0x10000
        return off - off % span, off - off % span + span
    def try_fit(n, sz, lo, hi, kind, m, down=False):
        align = m.get('align', 1); mib = m.get('min_in_bank', 0)
        cands = sorted(set([lo] + [e for s_, e, _, _ in used if lo <= e < hi] + list(range(lo - lo % 0x8000 + 0x8000, hi, 0x8000))))
        if down:
            cands = sorted(set([s_ - sz for s_, e, _, _ in used if lo < s_ <= hi] + [hi - sz] +
                               [b - sz for b in range(lo - lo % 0x10000 + 0x10000, hi, 0x10000)]), reverse=True)
            cands = [c - c % align for c in cands if c >= lo]
        for c in cands:
            c = (c + align - 1) // align * align
            if c % 0x10000 < mib: c = c - c % 0x10000 + mib
            w0, w1 = window(n, c, kind, m.get('crossok'))
            if c + sz <= min(hi, w1) and c >= lo and free(c, c + sz):
                return c
        return None
    priv = set(n for n, m in metas[0].items() if not m['ram'] and private(n))
    # 1. fixed sections
    for n, m in metas[0].items():
        if m['kind'] != 'fixed' or m['ram']: continue
        sz = max(sizes[0].get(n, m.get('size', 0)), sizes[1].get(n, 0) if n not in priv else 0)
        if sz: used.append((m['file'], m['file'] + sz, n, 0 if n in priv else None))
        plac[0][n] = m['file']
        if n not in priv or n in mcfg.get('engine0', []):
            plac[1][n] = m['file']
    # 2. engine 0's code: home banks
    code0 = sorted([n for n in priv if metas[0][n]['code'] and metas[0][n]['kind'] != 'fixed' and sizes[0].get(n, 0) > 0],
                   key=lambda n: -sizes[0][n])
    for n in code0:
        m = metas[0][n]; home = m['home_file']; b0 = home - home % 0x10000
        c = try_fit(n, sizes[0][n], b0, b0 + 0x10000, m['kind'], m)
        if c is None:
            raise SystemExit('code section %s ($%X bytes) does not fit its home bank $%02X' % (n, sizes[0][n], 0x40 + b0 // 0x10000))
        used.append((c, c + sizes[0][n], n, 0)); plac[0][n] = c
    # 3. engine 1's FX code (engine 0's is fixed in bank 0): a LoROM half bank
    fx = [n for n in priv if metas[1][n]['code'] and metas[1][n]['kind'] == 'fixed' and sizes[1].get(n, 0) > 0 and n != 'BANK00']
    for n in fx:
        c = try_fit(n, sizes[1][n], 0x8000, GAMEPAK2[1], 'lorom', {})
        if c is None: raise SystemExit('no free 32 KB half bank for engine 1\'s %s' % n)
        used.append((c, c + sizes[1][n], n, 1)); plac[1][n] = c; kinds1[n] = 'lorom'
    # 4. engine 1's other code: each home bank's sections together in another bank
    groups = {}
    for n in priv:
        m = metas[1][n]
        if not m['code'] or n in fx or sizes[1].get(n, 0) == 0: continue
        groups.setdefault(m['home_file'] // 0x10000, []).append(n)
        if m['kind'] == 'fixed': kinds1[n] = 'reloc'
    def bankfree(b):
        return 0x10000 - sum(max(0, min(e, (b + 1) << 16) - max(s_, b << 16)) for s_, e, _, _ in used)
    for hb, ns in sorted(groups.items(), key=lambda kv: -sum(sizes[1][n] for n in kv[1])):
        ns.sort(key=lambda n: -sizes[1][n])
        for b in sorted(range(0x01, GAMEPAK2[1] >> 16), key=lambda b: -bankfree(b)):
            got = []
            for n in ns:
                kind = kinds1.get(n, metas[1][n]['kind'])
                c = try_fit(n, sizes[1][n], b << 16, (b + 1) << 16, kind, metas[1][n])
                if c is None: break
                used.append((c, c + sizes[1][n], n, 1)); got.append(n); plac[1][n] = c
            if len(got) == len(ns): break
            used[:] = [u for u in used if not (u[3] == 1 and u[2] in got)]
            for n in got: del plac[1][n]
        else:
            raise SystemExit('engine 1: no bank for the code of home bank $%02X (%s)' % (0x40 + hb, ' '.join(ns)))
    # 5. data: shared once, each engine's own
    todo = []
    for n, m in metas[0].items():
        if m['ram'] or m['kind'] == 'fixed' or m['code']: continue
        if n in priv:
            for e in (0, 1):
                if sizes[e].get(n, 0) > 0: todo.append((n, e))
        elif max(sizes[0].get(n, 0), sizes[1].get(n, 0)) > 0:
            todo.append((n, None))
    todo.sort(key=lambda t: -max(sizes[0].get(t[0], 0), sizes[1].get(t[0], 0)))
    for n, e in todo:
        m = metas[0 if e is None else e][n]
        sz = sizes[0 if e is None else e][n] if e is not None else max(sizes[0].get(n, 0), sizes[1].get(n, 0))
        reg = region_of(n, regions)
        if reg == 'snesrom':
            c = try_fit(n, sz, SNES_HI[0], SNES_HI[1], m['kind'], m)
            if c is None: c = try_fit(n, sz, SHARED[0], SHARED[1], m['kind'], m, down=True)
            if c is None: raise SystemExit('Super NES ROM full: cannot place %s ($%X bytes)' % (n, sz))
        else:
            home = m['home_file']; b0 = home - home % 0x10000
            c = try_fit(n, sz, b0, b0 + 0x10000, m['kind'], m) if home < GAMEPAK[1] else None
            if c is None: c = try_fit(n, sz, GAMEPAK2[0], GAMEPAK2[1], m['kind'], m)
            if c is None: c = try_fit(n, sz, SHARED[0], SHARED[1], m['kind'], m)
            if c is None: raise SystemExit('GamePak ROM full: cannot place %s ($%X bytes)' % (n, sz))
        used.append((c, c + sz, n, e))
        if e is None: plac[0][n] = plac[1][n] = c
        else: plac[e][n] = c
    return plac, kinds1, used, priv

def write_layout_merged(metas, plac, kinds1, priv, regions, path, mcfg):
    lines = [';', ';\tSECTION PLACEMENT  (generated by tools/layout.py - do not edit by hand)', ';',
             ';\treal = file offset (asar norom), pc = address the section is assembled for',
             ';\tboth engines in one ROM (MERGED=1): what differs per engine in  if !SPLIT  blocks', ';']
    xs = []
    def entry(e, n):
        m = metas[e][n]; kind = kinds1.get(n, m['kind']) if e == 1 else m['kind']
        snes = region_of(n, regions) == 'snesrom'
        if m['ram']:
            return ['!sec_%s_real = $%06X\t\t; RAM' % (n, 0), '!sec_%s_pc = $%06X' % (n, m['pc']), '!sec_%s_ram = 1' % n]
        if kind == 'fixed':
            real, pc = m['file'], m['pc']; cpu = pc
        else:
            real = plac[e].get(n, m['home_file'])
            pc = file_to_pc(real, kind, snes) if not m.get('runpc') else m['runpc']
            cpu = file_to_pc(real, kind, snes)
        return ['!sec_%s_real = $%06X\t\t; %s' % (n, real, 'GamePak' if real < GAMEPAK[1] and not snes else 'Super NES ROM'),
                '!sec_%s_pc = $%06X' % (n, pc), '!sec_%s_ram = 0' % n, '!sec_%s_cpu = $%06X' % (n, cpu)]
    for n in metas[0]:
        a, b = entry(0, n), entry(1, n)
        if a == b:
            lines += a
        else:
            lines += ['if !SPLIT'] + b + ['else'] + a + ['endif']
        if n in priv and not metas[0][n]['ram']:
            for e, t in ((0, a), (1, b)):
                xs.append(t[3].replace('!sec_', '!xsec%d_' % e, 1))
    lines += [';', ';\teach engine\'s own sections, for both engines (the handover)', ';'] + xs
    open(path, 'w').write('\n'.join(lines) + '\n')
    pr = [';', ';\tSECTION END POSITIONS (generated by tools/layout.py), printed with PRINT_LAYOUT', ';']
    for n in metas[0]:
        pr.append('print "SECEND %s ",hex(!sec_%s_real)," ",hex(!sec_%s_pc)' % (n, n, n))
    open(os.path.join(os.path.dirname(path), 'layout_end.inc'), 'w').write('\n'.join(pr) + '\n')

def main_merged(a):
    metas = {0: load_meta(0), 1: load_meta(1)}
    regions = load_regions(); mcfg = load_merged_cfg()
    path = LAYOUT
    lays = {e: parse_layout_cfg(path, e) for e in (0, 1)}
    if any(n not in lays[e] or (metas[e][n]['ram'] and lays[e][n].get('pc') != metas[e][n]['pc'])
           for e in (0, 1) for n in metas[e]) or 'MERGED' not in ''.join(readlines(path)) or \
       not os.path.exists(LAYOUT_END):
        cur = {e: {n: lays[e][n]['real'] for n in lays[e] if n in metas[e] and not metas[e][n]['ram']} for e in (0, 1)}
        kinds1 = {n: ('lorom' if metas[1][n]['code'] and n != 'BANK00' else 'reloc')
                  for n in metas[1] if metas[1][n]['kind'] == 'fixed' and metas[1][n]['code']}
        write_layout_merged(metas, cur, kinds1, set(n for n in metas[0] if metas[0][n]['code']), regions, path, mcfg)
        lays = {e: parse_layout_cfg(path, e) for e in (0, 1)}
    os.makedirs(os.path.join(ROOT, 'build'), exist_ok=True)
    for it in range(8):
        sizes = {}
        for e in (0, 1):
            ends, out = measure(a.asar, e)
            if not ends:
                print(out.stdout[-3000:], out.stderr[-3000:]); raise SystemExit('measure failed (engine %d)' % e)
            sizes[e] = {n: (er - lays[e][n]['real'] if n in lays[e] else 0)
                        for n, (er, ep) in ends.items() if n in metas[e] and not metas[e][n]['ram']}
        plac, kinds1, used, priv = place_merged(metas, sizes, regions, mcfg)
        old = ''.join(readlines(path))
        write_layout_merged(metas, plac, kinds1, priv, regions, path, mcfg)
        new = open(path).read()
        lays = {e: parse_layout_cfg(path, e) for e in (0, 1)}
        if old == new:
            break
    info = {}
    for n in metas[0]:
        if metas[0][n]['ram']: continue
        info[n] = {'private': n in priv, 'engine0': n in mcfg.get('engine0', []),
                   'real0': lays[0][n]['real'] if n in lays[0] else None, 'size0': sizes[0].get(n, 0),
                   'real1': lays[1][n]['real'] if n in lays[1] else None, 'size1': sizes[1].get(n, 0)}
    json.dump(info, open(os.path.join(ROOT, 'build', 'merged.json'), 'w'), indent=1)
    cpu = lambda n: region_of(n, regions) == 'snesrom'
    gp = sum(e - s for s, e, n, c in used if s < GAMEPAK[1] and not cpu(n))
    sn = sum(e - s for s, e, n, c in used if cpu(n) or s >= GAMEPAK[1])
    sh = sum(e - s for s, e, n, c in used if SHARED[0] <= s < SHARED[1] and cpu(n))
    top = max(e for s, e, n, c in used)
    print('layout (both engines): %d sections, %d each engine\'s own; GamePak ROM %d bytes used, %d free; Super NES ROM %d bytes used (%d below $300000); ROM end $%06X'
          % (len(used), len(priv), gp, GAMEPAK[1] - gp - sh, sn, sh, top))
    if a.report:
        for s, e, n, c in sorted(used):
            print('  %06X-%06X %6X %s%s' % (s, e, e - s, n, '' if c is None else ' (engine %d)' % c))

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--asar', default=os.environ.get('ASAR', 'asar'), help='asar binary (default $ASAR or asar)')
    ap.add_argument('--report', action='store_true', help='list every placed section')
    a = ap.parse_args()
    os.makedirs(GEN, exist_ok=True)
    for e in (0, 1):   # the cached values (tools/fixup.py), none yet: all 0
        c = os.path.join(GEN, 'cached%d.inc' % e)
        if not os.path.exists(c): open(c, 'w').close()
    if MERGED:
        return main_merged(a)
    meta = load_meta(); regions = load_regions()
    lay = parse_layout(LAYOUT)
    if any(n not in lay for n in meta) or not os.path.exists(LAYOUT_END) or \
       any(meta[n]['ram'] and lay[n].get('pc') != meta[n]['pc'] for n in meta if n in lay):
        # (or the other engine's RAM section addresses: SPLIT changed)
        # new sections: start from their home positions, then measure
        cur = {n: lay[n]['real'] for n in lay if n in meta and not meta[n]['ram']}
        write_layout(meta, cur, LAYOUT, regions)
        lay = parse_layout(LAYOUT)
    os.makedirs(os.path.join(ROOT, 'build'), exist_ok=True)
    for it in range(6):
        ends, out = measure(a.asar)
        if not ends:
            print(out.stdout[-3000:], out.stderr[-3000:]); raise SystemExit('measure failed')
        sizes = {}
        for n, (endreal, endpc) in ends.items():
            if n not in meta or meta[n]['ram']: continue
            sizes[n] = endreal - lay[n]['real'] if n in lay else 0
        placement, used = place(meta, sizes, regions)
        old = ''.join(readlines(LAYOUT))
        write_layout(meta, placement, LAYOUT, regions)
        new = open(LAYOUT).read()
        lay = parse_layout(LAYOUT)
        if old == new:
            break
    cpu = lambda n: region_of(n, regions) == 'snesrom'
    gp = sum(e - s for s, e, n in used if s < GAMEPAK[1] and not cpu(n))
    sn = sum(e - s for s, e, n in used if cpu(n) or s >= GAMEPAK[1])
    sh = sum(e - s for s, e, n in used if SHARED[0] <= s < SHARED[1] and cpu(n))
    top = max(e for s, e, n in used)
    print('layout: %d sections; GamePak ROM %d bytes used, %d free; Super NES ROM %d bytes used (%d below $300000); ROM end $%06X'
          % (len(used), gp, GAMEPAK[1] - gp - sh, sn, sh, top))
    if a.report:
        for s, e, n in sorted(used):
            print('  %06X-%06X %6X %s' % (s, e, e - s, n))

if __name__ == '__main__':
    main()
