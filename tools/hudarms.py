#!/usr/bin/env python3
"""
hudarms.py -- the status bar's weapon pictures with the Super Shotgun's (DOOM II).

The data set's weapon pictures (RLDATA/COMP/StatArms.def0: 8 pictures of
32x16, 4 x 2 4bpp characters each, the 8 top rows first, then the 8 bottom
rows: fist, pistol, shotgun, chainsaw, chaingun, rocket launcher, plasma
rifle, BFG) and a ninth, the Super Shotgun's, from tools/hud/SuperShotgun.png
(32 x 16, transparent background; its colours are the weapon pictures' OBJ
palette's, CGRAM 144-159 of RLDATA/COLOUR/BASERGB.RGB: a colour that is not
among them becomes the nearest) -> build/gen/STATARMS.DEF0, the 9 top rows,
then the 9 bottom rows.

--split OUT: the split screen's too, from RLDATA/COMP/StatArms2P.def0
(tools/hudnums.py: the pictures in the bars' rows 1-11) and the same picture
with its rows there.

The engines take these files in place of the data set's when it has the
DOOM II weapons (!RLDOOM2MONSTERS: rlstatus.asm RLStatArmsDef, rle.inc
RLStatArmsN).

usage: hudarms.py [--data DATA] [--png PNG] [-o OUT] [--split OUT2P]
"""
import argparse, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import snescomp
from hudnums import fitrows, setpx
from PIL import Image

OBJPAL = 1                      # the weapon picture's OBJ palette (rlstatus.asm)
CG = 128 + OBJPAL * 16          # its first colour in CGRAM
N = 8                           # the data set's pictures
CHR = 32                        # bytes a 4bpp character


def rgb8(c):
    r, g, b = c & 31, (c >> 5) & 31, (c >> 10) & 31
    return ((r << 3) | (r >> 2), (g << 3) | (g >> 2), (b << 3) | (b >> 2))


def picture(png, pal):
    """the PNG -> one picture (4 top characters, 4 bottom characters), the pixels not exactly in the palette"""
    im = Image.open(png).convert('RGBA')
    assert im.size == (32, 16), '%s: not 32 x 16' % png
    d = bytearray(8 * CHR); off = 0
    for y in range(16):
        for x in range(32):
            r, g, b, a = im.getpixel((x, y))
            if a < 128:
                continue                # transparent: pixel value 0
            v = min(range(1, 16), key=lambda j: sum((p - q) ** 2 for p, q in zip(pal[j], (r, g, b))))
            off += pal[v] != (r, g, b)
            setpx(d, x, y, v, 4)
    return d, off


def add(c, p):
    """8 pictures (top rows, bottom rows) + one more -> 9 pictures"""
    assert len(c) == N * 8 * CHR, 'not %d pictures of 4 x 2 characters' % N
    h = N * 4 * CHR
    return bytes(c[:h]) + bytes(p[:4 * CHR]) + bytes(c[h:]) + bytes(p[4 * CHR:])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--data', default='data')
    ap.add_argument('--png', default='tools/hud/SuperShotgun.png')
    ap.add_argument('-o', '--out', default='build/gen/STATARMS.DEF0')
    ap.add_argument('--split', help="the split screen's pictures too (from StatArms2P.def0)")
    a = ap.parse_args()
    rl = os.path.join(a.data, 'RLDATA')
    w = open(os.path.join(rl, 'COLOUR', 'BASERGB.RGB'), 'rb').read()[CG * 2:CG * 2 + 32]
    pal = [rgb8(w[i] | (w[i + 1] << 8)) for i in range(0, 32, 2)]
    p, off = picture(a.png, pal)
    for out, src, fit in ((a.out, 'StatArms.def0', False), (a.split, 'StatArms2P.def0', True)):
        if not out:
            continue
        c = snescomp.decompress(open(os.path.join(rl, 'COMP', src), 'rb').read())[0]
        d = snescomp.compress(add(c, fitrows(p, 1) if fit else p), 'best')
        open(out, 'wb').write(d)
        print('hudarms: %s = %s + %s, %d pictures, %d bytes packed' % (out, src, os.path.basename(a.png), N + 1, len(d)))
    if off:
        print('hudarms: %d pixels of %s are not in OBJ palette %d: the nearest colour there' % (off, a.png, OBJPAL))


if __name__ == '__main__':
    main()
