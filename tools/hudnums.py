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

The bar (Status2P.def0, 30 x 2 characters, BG palette 0) is the cartridge's
status bar picture (COMP/Status.def0, 216 pixels wide) cut to 12 lines, its
lines 0-10, then its bottom line 31 (the fields' dark edge), and made 240
wide.  Columns (new X -> the cartridge picture's X): the AMMO field 0-49 as
it is, the HEALTH field 50-109 (10 columns of its middle twice), the face's
box (no face in the split screen) 110-144, stone as the fields, for the
current weapon's picture, the keys' panel 145-182 as it is and the ARMOR
field 183-239 (8 columns of its middle twice).  Both players' bars are
these characters: the screen shows their lines 0-11 (lines 12-15 are
empty), below view 2 and, by BG2's scroll, above view 1 (rlirq.asm).
StatusDM.def0 is the deathmatch's: the keys' panel stone too (the frags and
the skull there).

StatArms2P.def0: the cartridge's weapon pictures (COMP/StatArms.def0, 8 of
32x16) with their pictured rows in rows 1-11 (the fist, the chainsaw and the
BFG, taller, squeezed to 11).

HudIcons.def0 (24 4bpp characters: icon k is the 16x16 sprite at characters
2k, 2k+1 / 16+2k, 17+2k; characters 8-15, empty here, are player 1's weapon
picture's in VRAM): the WAD's CLIPA0, MEDIA0, ARM1A0 and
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
STATCHARX = 30                  # RLStatCharX
SRCCHARX = 27                   # the cartridge picture's characters a row
KEYSX0, KEYSX1 = 145, 182       # the keys' panel (deathmatch: stone, its bevel and edge as the fields')
# the icons: (lump, the width of their place: rlstatus.inc StatIcon*X), rows 1-11
ICONS = (('CLIPA0', 9), ('MEDIA0', 16), ('ARM1A0', 16), ('M_SKULL1', 13))


def srccol(x):
    """the bar's column x -> the cartridge picture's"""
    if x <= 74: return x                    # AMMO 0-49, HEALTH 50-109: cartridge 50-99,
    if x <= 109: return x - 10              #  its columns 65-74 twice
    if x == 110: return 100                 # the box: its bevel,
    if x <= 143: return 168 + (x - 111)     #  the stone of the ARMOR field's,
    if x == 144: return 99                  #  its right edge (the HEALTH field's)
    if x <= 207: return x - 16              # the keys' panel 145-182, ARMOR 183-239: cartridge 167-215,
    return x - 24                           #  its columns 184-191 twice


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
    assert len(c) == SRCCHARX * 4 * 32, 'Status.def0: not 27 x 4 characters'
    for name, dm in (('Status2P.def0', False), ('StatusDM.def0', True)):
        d = bytearray(STATCHARX * 2 * 32)
        for y in range(12):                 # (lines 12-15 empty: above view 1 they lie on its first lines)
            sy = srcline(y)
            for x in range(STATCHARX * 8):
                sx = srccol(x)
                if dm and KEYSX0 <= x <= KEYSX1:
                    sx = 100 if x == KEYSX0 else (99 if x == KEYSX1 else 168 + (x - KEYSX0 - 1))
                v = getpx(c, sx, sy, SRCCHARX)
                assert v != 0, 'Status.def0: a transparent pixel in the bar (%d, %d): the view would show through' % (sx, sy)
                setpx(d, x, y, v)
        open(os.path.join(rl, 'COMP', name), 'wb').write(snescomp.compress(bytes(d), 'best'))


def fitrows(c, n=8):
    """n weapon pictures of 32x16 (4 x 2 characters each: the n top rows, then the n bottom rows)
    -> the same with their pictured rows in rows 1-11 (taller ones: rows dropped evenly)"""
    W = n * 4                                   # characters per row
    d = bytearray(len(c))
    for w in range(n):
        ys = [y for y in range(16) if any(getpx(c, w * 32 + x, y, W) for x in range(32))]
        if not ys:
            continue
        y0, h = ys[0], ys[-1] - ys[0] + 1
        m = min(h, 11)
        for r in range(m):
            sy = y0 + (r * h) // m              # (taller: rows dropped evenly)
            for x in range(32):
                setpx(d, w * 32 + x, 1 + (11 - m) // 2 + r, getpx(c, w * 32 + x, sy, W), W)
    return d


def arms(rl):
    c = snescomp.decompress(open(os.path.join(rl, 'COMP', 'StatArms.def0'), 'rb').read())[0]
    assert len(c) == 8 * 4 * 2 * 32, 'StatArms.def0: not 8 pictures of 4 x 2 characters'
    d = fitrows(c)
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
    # the top halves, 8 empty characters (player 1's weapon picture's place in VRAM), the bottom halves
    out = out[:8 * 32] + bytes(8 * 32) + out[16 * 32:24 * 32]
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
