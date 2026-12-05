#!/usr/bin/env python3
"""Look one thing up in a long Markdown archive without reading it whole.

    python3 section.py ARCHIVE.md 1436            the section that starts at (or holds) line 1436
    python3 section.py ARCHIVE.md firewall block  section titles that hold every word (any case)
    python3 section.py ARCHIVE.md -b firewall     the same, searching section bodies too

A section starts at a `## ` heading.
"""
import sys


def main(argv):
    if len(argv) < 2 or argv[0] in ("-h", "--help"):
        print(__doc__.strip())
        return 0 if argv and argv[0] in ("-h", "--help") else 2
    with open(argv[0], encoding="utf-8") as f:
        lines = f.read().split("\n")
    starts = [i for i, l in enumerate(lines) if l.startswith("## ")]
    args = argv[1:]
    if len(args) == 1 and args[0].lstrip("L").isdigit():
        n = int(args[0].lstrip("L"))
        if not 1 <= n <= len(lines):
            print("section.py: the file has %d lines" % len(lines), file=sys.stderr)
            return 1
        before = [s for s in starts if s <= n - 1]
        s = before[-1] if before else 0
        later = [x for x in starts if x > s]
        e = later[0] if later else len(lines)
        if s != n - 1:
            print("(line %d is inside the section that starts at line %d)\n" % (n, s + 1))
        print("\n".join(lines[s:e]).rstrip())
        return 0
    bodies = args[0] == "-b"
    words = [w.lower() for w in (args[1:] if bodies else args)]
    if not words:
        print(__doc__.strip())
        return 2
    hits = 0
    for k, s in enumerate(starts):
        e = starts[k + 1] if k + 1 < len(starts) else len(lines)
        hay = ("\n".join(lines[s:e]) if bodies else lines[s]).lower()
        if all(w in hay for w in words):
            hits += 1
            print("L%-5d %s" % (s + 1, lines[s][3:200]))
    if not hits:
        print("no section %s holds all of: %s" % ("body" if bodies else "title", " ".join(words)))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
