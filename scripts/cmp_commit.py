#!/usr/bin/env python3
import re
import sys
from collections import deque

LINE = re.compile(r"core\s+\d+:\s+\d+\s+0x([0-9a-f]+)\s+\(0x([0-9a-f]+)\)(.*)")
CONTEXT = 5


def records(path):
    with open(path) as f:
        for line in f:
            m = LINE.match(line)
            if m:
                yield (int(m[1], 16), int(m[2], 16), tuple(m[3].split()))


def fmt(rec):
    if rec is None:
        return "(none)"
    pc, insn, rest = rec
    width = 8 if insn & 3 == 3 else 4
    return f"0x{pc:016x} (0x{insn:0{width}x}) {' '.join(rest)}".rstrip()


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: cmp_commit.py <dut.log> <spike.log>")
    dut = records(sys.argv[1])
    ref = records(sys.argv[2])

    d = next(dut, None)
    if d is None:
        sys.exit(f"no commits in {sys.argv[1]}")
    r = next((r for r in ref if r[0] == d[0]), None)
    if r is None:
        sys.exit(f"pc 0x{d[0]:016x} not found in {sys.argv[2]}")

    prev = deque(maxlen=CONTEXT)
    n = 0
    while d is not None:
        if d != r:
            print(f"mismatch at commit {n}")
            for p in prev:
                print(f"     {fmt(p)}")
            print(f"dut: {fmt(d)}")
            print(f"ref: {fmt(r)}")
            sys.exit(1)
        prev.append(d)
        n += 1
        d = next(dut, None)
        if d is not None:
            r = next(ref, None)

    print(f"match ({n} commits)")


if __name__ == "__main__":
    main()
