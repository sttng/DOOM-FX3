#!/usr/bin/env python3
"""
menuskull.py - the pause menu's skull, a frame at a time.

Reads the data set's menu skull (data/RLDATA/COMP/MenuSkulls.def0: 8 characters of 32
bytes, the two frames side by side: characters 0 1 / 4 5 and 2 3 / 6 7) and writes
build/gen/MENUSKULL.BIN: frame 0's four characters (top left, top right, bottom left,
bottom right), then frame 1's, 128 bytes each, as they go to VRAM (rlmenus.asm
_RLMenuSkull2: VRAM holds the frame shown only).

usage: menuskull.py [--data DATA] [-o OUT]
"""
import argparse, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import snescomp


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--data', default='data')
    ap.add_argument('-o', '--out', default='build/gen/MENUSKULL.BIN')
    a = ap.parse_args()
    src = os.path.join(a.data, 'RLDATA/COMP/MenuSkulls.def0')
    raw = bytes(snescomp.decompress(open(src, 'rb').read())[0])
    if len(raw) != 8 * 32:
        sys.exit('%s: %d bytes unpacked, must be 256 (8 characters)' % (src, len(raw)))
    out = b''.join(raw[c * 32:c * 32 + 32] for f in (0, 2) for c in (f, f + 1, f + 4, f + 5))
    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    open(a.out, 'wb').write(out)
    print('%s: 2 frames of 4 characters, %d bytes' % (a.out, len(out)))


if __name__ == '__main__':
    main()
