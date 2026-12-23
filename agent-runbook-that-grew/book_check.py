#!/usr/bin/env python3
"""Keep a short book short, and its pointers into a frozen archive true.

    python3 book_check.py --book BOOK.md --archive ARCHIVE.md [--cap 24576]
                          [--frozen-mark "FROZEN 2026-12-05"] [--verbose]

Silent and exit 0 when all is well. Otherwise ONE line and exit 1, so it can sit in a
session-start hook and speak only when something is wrong.

Checks
  1. the book is at most --cap bytes
  2. nobody appended a dated section to it (a heading that starts with a date, `## 2026-...`)
  3. every pointer in the book lands on a section heading of the archive.
     A pointer is `L<line>` after an arrow: `→ L1436 L1555`
  4. with --frozen-mark: the archive's line 2 still holds that text
"""
import argparse
import re
import sys


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--book", required=True)
    ap.add_argument("--archive", required=True)
    ap.add_argument("--cap", type=int, default=24 * 1024)
    ap.add_argument("--frozen-mark")
    ap.add_argument("--verbose", action="store_true")
    a = ap.parse_args(argv)

    try:
        with open(a.book, "rb") as f:
            raw = f.read()
    except OSError as e:
        print("BOOK CHECK: the book cannot be read (%s)" % e.__class__.__name__)
        return 1
    book = raw.decode("utf-8", "replace")
    problems = []
    if len(raw) > a.cap:
        problems.append("%d bytes, over its %d cap by %d: edit a line, do not append" % (len(raw), a.cap, len(raw) - a.cap))
    dated = [l for l in book.split("\n") if re.match(r"^#{1,3} +\d{4}-\d{2}-\d{2}", l)]
    if dated:
        problems.append("%d dated section(s) appended, first: %s" % (len(dated), dated[0][:60]))
    pointers = sorted({int(n) for run in re.findall(r"→((?: L\d+)+)", book) for n in re.findall(r"L(\d+)", run)})
    bad = []
    frozen = True
    try:
        with open(a.archive, encoding="utf-8") as f:
            arch = f.read().split("\n")
        bad = [n for n in pointers if n > len(arch) or not arch[n - 1].startswith("## ")]
        if a.frozen_mark:
            frozen = len(arch) > 1 and a.frozen_mark in arch[1]
    except OSError as e:
        problems.append("the archive cannot be read (%s)" % e.__class__.__name__)
    if bad:
        problems.append("%d of %d pointers no longer land on an archive heading, first: L%d" % (len(bad), len(pointers), bad[0]))
    if not frozen:
        problems.append("the archive's frozen note is gone from its line 2")
    if a.verbose:
        print("book %d bytes of %d (%.0f%%) · %d pointers, %d bad · dated sections %d · frozen note %s"
              % (len(raw), a.cap, 100.0 * len(raw) / a.cap, len(pointers), len(bad), len(dated),
                 ("present" if frozen else "MISSING") if a.frozen_mark else "not checked"))
    if problems:
        print("BOOK CHECK: " + " · ".join(problems))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
