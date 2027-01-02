#!/usr/bin/env python3
"""
statusbar.py - the one-player status bar's background as a 4-colour (2bpp) picture.

Reads tools/hud/StatusBar4.png (240 x 32, 30 x 4 places of 8 x 8 pixels) and the game
palette (data/RLDATA/COLOUR/BASERGB.RGB), writes
  build/gen/STATUS4.DEF0  the picture's different characters, 16 bytes each, packed as
                          the engine's transfer lists read them (snescomp.py)
  build/gen/STATUS4.MAP   dw their number, then a word for each of the 120 places: its
                          character, + $4000 mirrored left-right, + $8000 upside down
A place whose pixels equal another's, as they are or mirrored, takes that place's
character (rle.inc RLStatChrs, rlstatus.asm RLStatusBarMap).

The status bar is on BG2, 4 colours in PPU mode 4, with BG palette 2: CGRAM 9, 10
and 11 are its pixel values 1, 2 and 3.  The picture may use those three colours
(4A4A4A, 8C8C8C, 313131 in the game palette) and one more, which becomes pixel
value 0: transparent.  The backdrop shows there: on the status bar's lines CGRAM 0
is the palette's entry 3 (rle.inc RLRGBBackdrop, rlirq.asm).

usage: statusbar.py [--png PNG] [--data DATA] [-o OUT] [--map MAP]
"""
import argparse, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import snescomp

CHARS_X, CHARS_Y = 30, 4
PALETTE = 2                                  # BG2 palette: CGRAM 4*PALETTE .. +3 (rle.inc RLStatPal)


def rgb8(c):
    r, g, b = c & 31, (c >> 5) & 31, (c >> 10) & 31
    return ((r << 3) | (r >> 2), (g << 3) | (g >> 2), (b << 3) | (b >> 2))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--png', default='tools/hud/StatusBar4.png')
    ap.add_argument('--data', default='data')
    ap.add_argument('-o', '--out', default='build/gen/STATUS4.DEF0')
    ap.add_argument('--map', default=None, help='default: OUT with .MAP')
    a = ap.parse_args()
    pal = np.fromfile(os.path.join(a.data, 'RLDATA/COLOUR/BASERGB.RGB'), '<u2')
    value = {rgb8(int(pal[4 * PALETTE + v])): v for v in (1, 2, 3)}      # colour -> pixel value
    im = np.array(Image.open(a.png).convert('RGB'))
    if im.shape[:2] != (CHARS_Y * 8, CHARS_X * 8):
        sys.exit('%s: %dx%d, must be %dx%d' % (a.png, im.shape[1], im.shape[0], CHARS_X * 8, CHARS_Y * 8))
    cols = {tuple(int(v) for v in c) for c in np.unique(im.reshape(-1, 3), axis=0)}
    other = sorted(cols - set(value))
    if len(other) > 1:
        sys.exit('%s: colours %s; only %s and one more (transparent) fit' % (
            a.png, ' '.join('%02X%02X%02X' % c for c in other), ' '.join('%02X%02X%02X' % c for c in value)))
    pix = np.zeros(im.shape[:2], np.uint8)
    for c, v in value.items():
        pix[(im == np.array(c)).all(-1)] = v
    out = bytearray()
    chars = {}                               # a character's pixels -> its number
    places = []
    for ty in range(CHARS_Y):
        for tx in range(CHARS_X):
            t = pix[ty * 8:ty * 8 + 8, tx * 8:tx * 8 + 8]
            for flip, u in ((0, t), (0x4000, t[:, ::-1]), (0x8000, t[::-1]), (0xC000, t[::-1, ::-1])):
                if u.tobytes() in chars:
                    places.append(chars[u.tobytes()] | flip)
                    break
            else:
                chars[t.tobytes()] = len(chars)
                places.append(len(chars) - 1)
                for y in range(8):
                    p0 = p1 = 0
                    for x in range(8):
                        p0 = (p0 << 1) | (int(t[y, x]) & 1)
                        p1 = (p1 << 1) | (int(t[y, x]) >> 1)
                    out += bytes((p0, p1))
    blob = snescomp.compress(bytes(out))
    back, _, _ = snescomp.decompress(blob)
    assert bytes(back) == bytes(out), 'the packed characters do not unpack'
    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    open(a.out, 'wb').write(blob)
    mapf = a.map or os.path.splitext(a.out)[0] + '.MAP'
    open(mapf, 'wb').write(np.array([len(chars)] + places, '<u2').tobytes())
    print('%s: %d places, %d different characters (%d mirrored places), %d bytes (%d packed); transparent: %s, %d pixels' % (
        a.out, CHARS_X * CHARS_Y, len(chars), sum(1 for v in places if v & 0xC000), len(out), len(blob),
        ('%02X%02X%02X' % other[0]) if other else 'none', int((pix == 0).sum())))


if __name__ == '__main__':
    main()
