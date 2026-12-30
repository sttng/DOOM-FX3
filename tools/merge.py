#!/usr/bin/env python3
"""
merge.py - put the two engines' ROMs together (both engines in one ROM).

tools/build.sh (MERGED=1) assembles the one-player engine (SPLIT=0, engine 0) and
the split screen (SPLIT=1, engine 1) with one layout (tools/layout.py: build/merged.json).
The ROM is engine 0's, with each section engine 1 has its own copy of (code, data
that differs) copied in from engine 1's ROM.  Every other section must be the same
bytes in both (shared data, placed once); fixed sections listed as "engine0"
(the reset vector) are engine 0's.  Engine 1's own sections must not overlap any of
engine 0's.

usage: merge.py ENGINE0.sfc ENGINE1.sfc OUT.sfc [--info build/merged.json]
"""
import argparse, json, os, sys

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('rom0'); ap.add_argument('rom1'); ap.add_argument('out')
    ap.add_argument('--info', default=os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'merged.json'))
    a = ap.parse_args()
    r0 = bytearray(open(a.rom0, 'rb').read()); r1 = open(a.rom1, 'rb').read()
    info = json.load(open(a.info))
    if len(r1) > len(r0): r0 += bytes(len(r1) - len(r0))
    own0 = [(v['real0'], v['real0'] + v['size0'], n) for n, v in info.items() if v['private'] and v['size0']]
    bad = []
    copied = 0
    for n, v in sorted(info.items()):
        if v['private']:
            if not v['size1'] or v['engine0']: continue
            s, e = v['real1'], v['real1'] + v['size1']
            for s0, e0, n0 in own0:
                if s < e0 and s0 < e:
                    sys.exit('merge: engine 1\'s %s ($%06X-$%06X) overlaps engine 0\'s %s' % (n, s, e, n0))
            r0[s:e] = r1[s:e]; copied += e - s
        else:
            size = max(v['size0'], v['size1'])
            if not size or v['engine0']: continue
            s = v['real0']
            if v['real1'] != s:
                bad.append('%s placed apart ($%06X / $%06X)' % (n, s, v['real1'])); continue
            if r0[s:s + size] != r1[s:s + size]:
                d = next(i for i in range(size) if r0[s + i] != r1[s + i])
                bad.append('%s differs at $%06X (+$%X)' % (n, s + d, d))
    if bad:
        sys.exit('merge: sections the engines share differ (tools/merged.json "private"?):\n  ' + '\n  '.join(bad))
    open(a.out, 'wb').write(r0)
    print('merge: %d bytes of engine 1\'s own sections into %s' % (copied, a.out))

if __name__ == '__main__':
    main()
