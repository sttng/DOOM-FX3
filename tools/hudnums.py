#!/usr/bin/env python3
"""
hudnums.py -- the split screen's status bars: 12 lines each, the
intermission's numbers with an icon in front of each (ammo: the clip, health:
the medikit, armor: the green armor, deathmatch frags: the menu's skull, from
the WAD's sprites).  The ROM holds the one-player engine too: the data set's own
Status.def0, StatNum.def0 and StatArms.def0 stay as they are; this writes
Status2P.def0, StatusDM.def0, StatNum2P.def0, StatArms2P.def0, HudIcons.def0
and RLDATA/hudicons.inc.

Digits (StatNum2P.def0): the intermission digits (COMP/ScoreNum.def0, 10 digits
of 2x2 4bpp tiles: the top halves first, then the bottom halves) in OBJ palette
6 (the 3D view's colours 224-239, as the cartridge's status digits): each of
their 8 colours (ART/ScoreNum.rgb) -> the nearest of the palette's.  Their
bottom line (11, a dark outline) is dropped: the digits take the bar's lines
1-11.

The bar (Status2P.def0, 27 x 4 characters, BG palette 0) is the cartridge's
status bar picture (COMP/Status.def0) cut to 12 lines: its lines 0-10, then
its bottom line 31 (the fields' dark edge).  Columns (new X -> the cartridge
picture's X): the AMMO field 0-41 (8 columns cut from its middle), the HEALTH
field 42-93 (2 columns added in its middle), the face's box (no face in the
split screen) 94-128, stone as the fields, for the current weapon's picture,
the keys' panel and the ARMOR field as they are.  The screen shows a bar's
12 lines of its 2 character rows: player 2's bar (below view 2) their lines
0-11 (rows 0-1 of the file), player 1's (above view 1) lines 4-15 (rows 2-3:
the same, 4 lines lower); rlirq.asm turns the display on and off 4 lines
nearer the views (RLHudCut).  StatusDM.def0 is the deathmatch's: the keys'
panel stone too (the frags and the skull there).

StatArms2P.def0: the cartridge's weapon pictures (COMP/StatArms.def0, 8 of
32x16) with their pictured rows in rows 1-11 (the fist, the chainsaw and the
BFG, taller, squeezed to 11).

HudIcons.def0 (2 rows of 16 4bpp characters: icon k is the 16x16 sprite at
characters 2k, 2k+1 / 16+2k, 17+2k): the WAD's CLIPA0, MEDIA0, ARM1A0 and
M_SKULL1 area-averaged to fit their place (ICONS: width, rows 1-11), each in
the OBJ palette that matches it best (the medikit's red cross drawn 6 x 6);
hudicons.inc gives those palettes (!HUDPAL0-3).  Without --wad the icons are empty.

usage: hudnums.py --data DATA [--wad WAD]
"""
import argparse, os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import snescomp
from wad import WAD

OBJPAL = 6                      # the status bar digits' OBJ palette (rlstatus.asm)
CG = 128 + OBJPAL * 16          # its first colour in CGRAM
STATCHARX = 27                  # RLStatCharX
KEYSX0, KEYSX1 = 129, 166       # the keys' panel (deathmatch: stone, its bevel and edge as the fields')
# the icons: (lump, the width of their place: rlstatus.inc StatIcon*X), rows 1-11
ICONS = (('CLIPA0', 9), ('MEDIA0', 16), ('ARM1A0', 16), ('M_SKULL1', 13))


def srccol(x):
    """the bar's column x -> the cartridge picture's"""
    if x <= 20: return x                    # AMMO 0-41: 8 columns cut from its middle
    if x <= 41: return x + 8
    if x <= 66: return x + 8                # HEALTH 42-93: cartridge 50-99, 2 columns doubled
    if x <= 68: return x + 6
    if x <= 93: return x + 6
    if x == 94: return 100                  # the box: its bevel,
    if x <= 127: return 168 + (x - 95)      #  the stone of the ARMOR field's,
    if x == 128: return 99                  #  its right edge (the HEALTH field's)
    return x


def srcline(y):
    return y if y < 11 else 31             # lines 0-10, then the dark bottom edge


def setpx(d, x, y, v, w=STATCHARX):
    t = (y // 8) * w + x // 8
    b = t * 32; x &= 7; y &= 7
    for p in range(4):
        i = b + (p // 2) * 16 + (p & 1) + y * 2
        d[i] = (d[i] | (0x80 >> x)) if (v >> p) & 1 else (d[i] & ~(0x80 >> x) & 0xFF)


def getpx(d, x, y, w=STATCHARX):
    t = (y // 8) * w + x // 8
    b = t * 32; x &= 7; y &= 7
    return sum(((d[b + (p // 2) * 16 + (p & 1) + y * 2] >> (7 - x)) & 1) << p for p in range(4))


def bars(rl):
    f = os.path.join(rl, 'COMP', 'Status.def0')
    cart = os.path.join(rl, 'COMP', 'Status.cart.def0')
    if os.path.exists(cart):        # (a data set an older version overwrote Status.def0 in: the cartridge's back)
        os.replace(cart, f)
    c = snescomp.decompress(open(f, 'rb').read())[0]
    assert len(c) == STATCHARX * 4 * 32, 'Status.def0: not 27 x 4 characters'
    for name, dm in (('Status2P.def0', False), ('StatusDM.def0', True)):
        d = bytearray(len(c))
        for y in range(16):
            sy = srcline(min(y, 11))        # (lines 12-15: never shown)
            for x in range(STATCHARX * 8):
                sx = srccol(x)
                if dm and KEYSX0 <= x <= KEYSX1:
                    sx = 100 if x == KEYSX0 else (99 if x == KEYSX1 else 168 + (x - KEYSX0 - 1))
                v = getpx(c, sx, sy)
                setpx(d, x, y, v)               # rows 0-1: player 2's (lines 0-11 shown)
                if y + 4 < 16:
                    setpx(d, x, y + 4 + 16, v)  # rows 2-3: player 1's (lines 4-15 shown)
            if y < 4:
                for x in range(STATCHARX * 8):
                    setpx(d, x, y + 16, getpx(d, x, 0))
        open(os.path.join(rl, 'COMP', name), 'wb').write(snescomp.compress(bytes(d), 'best'))


def arms(rl):
    c = snescomp.decompress(open(os.path.join(rl, 'COMP', 'StatArms.def0'), 'rb').read())[0]
    assert len(c) == 8 * 4 * 2 * 32, 'StatArms.def0: not 8 pictures of 4 x 2 characters'
    W = 8 * 4                                   # characters per row: the top rows of all 8, then the bottom rows
    d = bytearray(len(c))
    for w in range(8):
        ys = [y for y in range(16) if any(getpx(c, w * 32 + x, y, W) for x in range(32))]
        if not ys:
            continue
        y0, h = ys[0], ys[-1] - ys[0] + 1
        n = min(h, 11)
        for r in range(n):
            sy = y0 + (r * h) // n              # (taller: rows dropped evenly)
            for x in range(32):
                setpx(d, w * 32 + x, 1 + (11 - n) // 2 + r, getpx(c, w * 32 + x, sy, W), W)
    open(os.path.join(rl, 'COMP', 'StatArms2P.def0'), 'wb').write(snescomp.compress(bytes(d), 'best'))


def picture(w, name):
    """a WAD picture: rows of PLAYPAL indices, -1 transparent"""
    i = w.find(name)
    if i < 0:
        return None
    d = w.data(i)
    W, H = struct.unpack('<hh', d[:4])
    a = [[-1] * W for _ in range(H)]
    for x in range(W):
        o = struct.unpack('<i', d[8 + 4 * x:12 + 4 * x])[0]
        while d[o] != 255:
            top, n = d[o], d[o + 1]
            for i in range(n):
                if top + i < H:
                    a[top + i][x] = d[o + 3 + i]
            o += n + 4
    return a


def icons(rl, wadfn):
    game = [tuple(((v >> s) & 31) * 8 for s in (0, 5, 10))
            for v in struct.unpack('<256H', open(os.path.join(rl, 'COLOUR', 'BASERGB.RGB'), 'rb').read()[:512])]
    out = bytearray(32 * 32)
    pals = []
    w = WAD(wadfn) if wadfn else None
    pp = w.get('PLAYPAL') if w else None
    for k, (lump, aw) in enumerate(ICONS):
        a = picture(w, lump) if w else None
        if a is None:
            pals.append(0)
            continue
        H, W = len(a), len(a[0])
        s = min(aw / W, 11 / H, 1.0)
        tw, th = max(1, round(W * s)), max(1, round(H * s))
        px = []                                 # area averaged: (r, g, b) or None
        for ty in range(th):
            row = []
            for tx in range(tw):
                acc = [0, 0, 0]; n = 0; cells = 0
                for y in range(int(ty * H / th), max(int(ty * H / th) + 1, int((ty + 1) * H / th))):
                    for x in range(int(tx * W / tw), max(int(tx * W / tw) + 1, int((tx + 1) * W / tw))):
                        cells += 1
                        if a[y][x] >= 0:
                            n += 1
                            for i in range(3): acc[i] += pp[3 * a[y][x] + i]
                if n * 2 < cells:
                    row.append(None)
                    continue
                # area averaged, but a strongly coloured pixel of the cell kept (the medikit's
                # cross, the skull's eyes)
                cs = [tuple(pp[3 * a[y][x] + i] for i in range(3))
                      for y in range(int(ty * H / th), max(int(ty * H / th) + 1, int((ty + 1) * H / th)))
                      for x in range(int(tx * W / tw), max(int(tx * W / tw) + 1, int((tx + 1) * W / tw))) if a[y][x] >= 0]
                sat = lambda c: (max(c) - min(c)) / max(c) if max(c) else 0
                mean = tuple(v / n for v in acc)
                vivid = max(cs, key=lambda c: sat(c) * max(c))
                row.append(vivid if sat(vivid) > 0.6 and sat(vivid) > sat(mean) + 0.2 else mean)
            px.append(row)
        cols = [c for r in px for c in r if c]
        err = lambda p, c: min(sum((c[i] - game[128 + 16 * p + j][i]) ** 2 for i in range(3)) for j in range(1, 16))
        p = min(range(8), key=lambda p: sum(err(p, c) for c in cols))
        pals.append(p)
        x0, y0 = (aw - tw) // 2, 1 + (11 - th) // 2
        near = lambda c: min(range(1, 16), key=lambda j: sum((c[i] - game[128 + 16 * p + j][i]) ** 2 for i in range(3)))
        for ty in range(th):
            for tx in range(tw):
                c = px[ty][tx]
                if c:
                    setpx(out, 2 * k * 8 + x0 + tx, y0 + ty, near(c), 16)
        if lump == 'MEDIA0':
            # the red cross, a pixel or two at this size: drawn 6 x 6 (arms 2 thick) at its place
            reds = [(x, y) for y in range(H) for x in range(W) if a[y][x] >= 0 and
                    pp[3 * a[y][x]] > 2 * max(pp[3 * a[y][x] + 1], pp[3 * a[y][x] + 2]) + 40]
            if reds:
                cx = x0 + round(sum(x for x, _ in reds) / len(reds) * tw / W) - 1
                cy = y0 + round(sum(y for _, y in reds) / len(reds) * th / H) - 1
                red = near(max((tuple(pp[3 * a[y][x] + i] for i in range(3)) for x, y in reds), key=lambda c: c[0]))
                for d in range(-2, 4):
                    for e in (0, 1):
                        setpx(out, 2 * k * 8 + cx + d, cy + e, red, 16)
                        setpx(out, 2 * k * 8 + cx + e, cy + d, red, 16)
    open(os.path.join(rl, 'COMP', 'HudIcons.def0'), 'wb').write(snescomp.compress(bytes(out), 'best'))
    with open(os.path.join(rl, 'hudicons.inc'), 'w') as f:
        f.write('; the split screen\'s status bar icons\' OBJ palettes (generated by tools/hudnums.py)\n')
        for k, p in enumerate(pals):
            f.write('!HUDPAL%d = %d\t; %s\n' % (k, p, ICONS[k][0]))
    return pals


def rgb(raw, n):
    return [tuple(((w >> s) & 31) for s in (0, 5, 10)) for w in struct.unpack_from('<%dH' % n, raw)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--data', required=True)
    ap.add_argument('--wad', help='the WAD the icons come from')
    a = ap.parse_args()
    rl = os.path.join(a.data, 'RLDATA')
    src = snescomp.decompress(open(os.path.join(rl, 'COMP', 'ScoreNum.def0'), 'rb').read())[0]
    spal = rgb(open(os.path.join(rl, 'ART', 'ScoreNum.rgb'), 'rb').read(), 8)
    gpal = rgb(open(os.path.join(rl, 'COLOUR', 'BASERGB.RGB'), 'rb').read()[CG * 2:], 16)
    assert len(src) == 10 * 4 * 32, 'ScoreNum.def0: not 10 digits of 2x2 4bpp tiles'
    # colour 0 stays transparent; 1-7 -> the nearest of OBJ palette 6's colours 1-15
    remap = [0] + [min(range(1, 16), key=lambda j: sum((x - y) ** 2 for x, y in zip(spal[i], gpal[j])))
                   for i in range(1, 8)]
    out = bytearray(len(src))
    for t in range(len(src) // 32):
        b = src[t * 32:(t + 1) * 32]
        for y in range(8):
            for x in range(8):
                v = sum(((b[(p // 2) * 16 + (p & 1) + y * 2] >> (7 - x)) & 1) << p for p in range(4))
                v = remap[v]
                if t >= 20 and y == 3:      # line 11, the dark outline under the digit: dropped
                    v = 0
                for p in range(4):
                    if (v >> p) & 1:
                        out[t * 32 + (p // 2) * 16 + (p & 1) + y * 2] |= 0x80 >> x
    open(os.path.join(rl, 'COMP', 'StatNum2P.def0'), 'wb').write(snescomp.compress(bytes(out), 'best'))
    bars(rl)
    arms(rl)
    pals = icons(rl, a.wad)
    print('hudnums: Status2P.def0, StatusDM.def0, StatArms2P.def0; StatNum2P.def0 from ScoreNum.def0 (OBJ palette %d); '
          'HudIcons.def0 %s' % (OBJPAL, ', '.join('%s palette %d' % (n, p) for (n, _), p in zip(ICONS, pals)) if a.wad else '(no WAD: empty)'))


if __name__ == '__main__':
    main()
