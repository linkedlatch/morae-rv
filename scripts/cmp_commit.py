#!/usr/bin/env python3
import re
import sys

LINE = re.compile(r"core\s+\d+:\s+\d+\s+0x([0-9a-f]+)\s+\(0x([0-9a-f]+)\)(.*)")
CONTEXT = 5


def parse(path):
    recs = []
    with open(path) as f:
        for line in f:
            m = LINE.match(line)
            if m:
                recs.append((int(m[1], 16), int(m[2], 16), tuple(m[3].split())))
    return recs


def fmt(rec):
    if rec is None:
        return "(none)"
    pc, insn, rest = rec
    width = 8 if insn & 3 == 3 else 4
    return f"0x{pc:016x} (0x{insn:0{width}x}) {' '.join(rest)}".rstrip()


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: cmp_commit.py <dut.log> <spike.log>")
    dut = parse(sys.argv[1])
    ref = parse(sys.argv[2])
    if not dut:
        sys.exit(f"no commits in {sys.argv[1]}")

    start = next((i for i, r in enumerate(ref) if r[0] == dut[0][0]), None)
    if start is None:
        sys.exit(f"pc 0x{dut[0][0]:016x} not found in {sys.argv[2]}")
    ref = ref[start:]

    for i, d in enumerate(dut):
        r = ref[i] if i < len(ref) else None
        if d == r:
            continue
        print(f"mismatch at commit {i}")
        for j in range(max(0, i - CONTEXT), i):
            print(f"     {fmt(dut[j])}")
        print(f"dut: {fmt(d)}")
        print(f"ref: {fmt(r)}")
        sys.exit(1)

    print(f"match ({len(dut)} commits)")


if __name__ == "__main__":
    main()
