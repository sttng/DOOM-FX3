#!/usr/bin/env python3
"""
wad2pspr.py -- (split screen) the weapon images the GSU draws into each player's
view: RLDATA/PSPR/PSPR.BIN.

usage: wad2pspr.py --data DATA --wad WAD [--wad PWAD ...]
       wad2pspr.py show DATA OUT.png             (render every image)

Each weapon image of wad2cut.py's WEAPONS (the cartridge's images, in the order
of rlweapons.asm WeaponFrameList<weapon>) at half the cartridge's scale
(SCALE/2 = 0.3375 of the PC screen: half-size weapons in the 72-line views),
area averaged, in the game colours at full light (the nearest of BASERGB.RGB's
colours 1-255; 0 is transparent).  A lump the WAD lacks (the shareware WAD's
plasma rifle and BFG, DOOM's super shotgun) is an empty image.

PSPR.BIN (one 64 KB bank, offsets from its start):
  dw  9 offsets: per weapon (Fist .. BFG, Super Shotgun) its image table
  per weapon: dw an offset per image
  per image:  db width, height, x, y (signed: the top left corner relative to
              the bottom centre of the view, PC (160, 168)), then height rows
              of width bytes (0 = transparent)
"""
import argparse, os, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, 'datagen'))
from wad import WAD                         # noqa: E402
import wad2cut                              # noqa: E402

ORDER = ['Fist', 'Pistol', 'ShotGun', 'ChainSaw', 'ChainGun', 'Rocket', 'Plasma', 'BFG', 'SuperShotGun']
SCALE = wad2cut.SCALE / 2


def find_patch(wads, name):
    for p in reversed(wads):
        w = WAD(p)
        s, e = w.find('S_START'), w.find('S_END')
        if s is None or e is None:
            continue
        if any(w.lumps[k][0] == name for k in range(s, e)):
            return wad2cut.wad_patch(w, name)
    return None


def playpal(wads):
    for p in reversed(wads):
        w = WAD(p)
        try:
            pp = w.data(w.find('PLAYPAL'))[:768]
            return [tuple(pp[3 * i:3 * i + 3]) for i in range(256)]
        except Exception:
            continue
    sys.exit('no PLAYPAL')


def convert(data, wads):
    from PIL import Image
    pc = playpal(wads)
    game = wad2cut.palette(data)
    cache = {}

    def nearest(c):
        if c not in cache:
            cache[c] = min(range(1, 256), key=lambda k: sum((c[i] - game[k][i]) ** 2 for i in range(3)))
        return cache[c]

    def image(nm):
        p = find_patch(wads, nm)
        if p is None:
            return bytes([0, 0, 0, 0])
        W, H, lo, to, a = p
        im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        for y in range(H):
            for x in range(W):
                if a[y][x] >= 0:
                    im.putpixel((x, y), pc[a[y][x]] + (255,))
        x0, y0 = -lo, -to                    # PC screen position (as wad2cut.py)
        sx = round(SCALE * (x0 - 160))
        sy = round(SCALE * (y0 - 168))
        sw, sh = max(1, round(W * SCALE)), max(1, round(H * SCALE))
        sm = im.resize((sw, sh), Image.BOX)
        rows = []
        for y in range(sh):
            for x in range(sw):
                r, g, b, al = sm.getpixel((x, y))
                rows.append(nearest((r, g, b)) if al >= 128 else 0)
        # the rows below the view (y >= 0) and empty edges are left out
        keep = [y for y in range(sh) if sy + y < 0 and any(rows[y * sw:(y + 1) * sw])]
        if not keep:
            return bytes([0, 0, 0, 0])
        ya, yb = keep[0], keep[-1] + 1
        cols = [x for x in range(sw) if any(rows[y * sw + x] for y in range(ya, yb))]
        xa, xb = cols[0], cols[-1] + 1
        out = bytearray([xb - xa, yb - ya, (sx + xa) & 0xFF, (sy + ya) & 0xFF])
        for y in range(ya, yb):
            out += bytes(rows[y * sw + xa:y * sw + xb])
        assert -128 <= sx + xa < 128 and -128 <= sy + ya < 0
        return bytes(out)

    weapons = []
    for wp in ORDER:
        weapons.append([image(nm) for nm in wad2cut.WEAPONS[wp]])
    blob = bytearray(2 * len(ORDER))
    for i, imgs in enumerate(weapons):
        struct.pack_into('<H', blob, 2 * i, len(blob))
        tbl = len(blob)
        blob += bytes(2 * len(imgs))
        for k, im in enumerate(imgs):
            struct.pack_into('<H', blob, tbl + 2 * k, len(blob))
            blob += im
    assert len(blob) <= 0x10000
    d = os.path.join(data, 'RLDATA', 'PSPR')
    os.makedirs(d, exist_ok=True)
    open(os.path.join(d, 'PSPR.BIN'), 'wb').write(blob)
    n = sum(len(i) for i in weapons)
    big = max((im[0] * im[1], wp) for wp, imgs in zip(ORDER, weapons) for im in imgs)
    print('wad2pspr: %d weapon images, %d bytes (largest %d pixels, %s)' % (n, len(blob), big[0], big[1]))


def show(data, png):
    from PIL import Image
    blob = open(os.path.join(data, 'RLDATA', 'PSPR', 'PSPR.BIN'), 'rb').read()
    game = wad2cut.palette(data)
    ims = []
    for i in range(len(ORDER)):
        tbl = struct.unpack_from('<H', blob, 2 * i)[0]
        n = len(wad2cut.WEAPONS[ORDER[i]])
        for k in range(n):
            o = struct.unpack_from('<H', blob, tbl + 2 * k)[0]
            w, h = blob[o], blob[o + 1]
            x, y = struct.unpack_from('<bb', blob, o + 2)
            im = Image.new('RGB', (240, 72), (40, 0, 40))
            for yy in range(h):
                for xx in range(w):
                    v = blob[o + 4 + yy * w + xx]
                    if v:
                        im.putpixel((120 + x + xx, 72 + y + yy), game[v])
            ims.append(im)
    cols = 6
    sheet = Image.new('RGB', (cols * 244, ((len(ims) + cols - 1) // cols) * 76))
    for k, im in enumerate(ims):
        sheet.paste(im, ((k % cols) * 244, (k // cols) * 76))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(png)


def main():
    if len(sys.argv) > 1 and sys.argv[1] == 'show':
        show(sys.argv[2], sys.argv[3])
        return
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[1])
    ap.add_argument('--data', required=True)
    ap.add_argument('--wad', action='append', required=True)
    a = ap.parse_args()
    convert(a.data, a.wad)


if __name__ == '__main__':
    main()
