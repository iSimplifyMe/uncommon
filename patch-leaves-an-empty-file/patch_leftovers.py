#!/usr/bin/env python3
"""patch_leftovers.py: which files does this patch delete, and is any of them still there?

  python3 patch_leftovers.py change.patch              paths minus one leading folder, like patch -p1
  python3 patch_leftovers.py -p0 change.patch
  python3 patch_leftovers.py -d /path/to/tree change.patch

It reads unified diffs: what `git diff` and `diff -u` write. For a context diff (`diff -c`) it says so
and exits 2. -d names the tree to look in; the patch file is found from where you are (patch -d looks
for it inside the tree).

Before you apply the patch: the list of files it will delete.
After you apply it:
  LEFT EMPTY   a file the patch deletes, emptied and kept by patch
  GONE         a file the patch only empties, and it is no longer there (patch -E removes those)

Exit code: 0 nothing wrong, 1 at least one LEFT EMPTY or GONE, 2 the patch could not be read. Reads only.
"""
import argparse
import os
import re
import sys

HUNK = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")
EPOCH = ("1970-01-01", "1969-12-31")  # a missing file is dated the Epoch, which is either day in local time
SIMPLE = {"a": 7, "b": 8, "t": 9, "n": 10, "v": 11, "f": 12, "r": 13, '"': 34, "\\": 92}


def unquote(text):
    """git writes a name with unusual bytes as "caf\\303\\251.md". Return (name, what follows the closing quote)."""
    out = bytearray()
    i = 1
    while i < len(text):
        c = text[i]
        if c == '"':
            return out.decode("utf-8", "surrogateescape"), text[i + 1:]
        if c == "\\" and i + 1 < len(text):
            nxt = text[i + 1]
            m = re.match(r"[0-7]{1,3}", text[i + 1:])
            if m:
                out.append(int(m.group(0), 8) & 0xFF)
                i += 1 + len(m.group(0))
                continue
            if nxt in SIMPLE:
                out.append(SIMPLE[nxt])
                i += 2
                continue
        out += c.encode("utf-8", "surrogateescape")
        i += 1
    return out.decode("utf-8", "surrogateescape"), ""


def name_and_stamp(line):
    rest = line[4:].rstrip("\r\n")
    if rest.startswith('"'):
        name, tail = unquote(rest)
        return name, tail.strip()
    name, _, stamp = rest.partition("\t")
    return name.strip(), stamp.strip()


def strip(path, n):
    parts = path.split("/")
    return "/".join(parts[n:]) if len(parts) > n else parts[-1]


def shown(text):
    return text.encode("utf-8", "surrogateescape").decode("utf-8", "replace")


def is_context_diff(lines):
    for i in range(len(lines) - 2):
        if lines[i].startswith("*** ") and lines[i + 1].startswith("--- ") and lines[i + 2].startswith("***************"):
            return True
    return False


def read_patch(lines):
    """Yield (old name, new name, new-side stamp, True when every hunk leaves nothing) for each file in the patch."""
    i = 0
    while i < len(lines) - 1:
        if lines[i].startswith("--- ") and lines[i + 1].startswith("+++ "):
            old, _ = name_and_stamp(lines[i])
            new, stamp = name_and_stamp(lines[i + 1])
            i += 2
            hunks, all_empty = 0, True
            while i < len(lines) and not (lines[i].startswith("--- ") and i + 1 < len(lines) and lines[i + 1].startswith("+++ ")):
                m = HUNK.match(lines[i])
                if m:
                    hunks += 1
                    count = int(m.group(2)) if m.group(2) is not None else 1
                    if count != 0:
                        all_empty = False
                i += 1
            yield old, new, stamp, (hunks > 0 and all_empty)
        else:
            i += 1


def main():
    ap = argparse.ArgumentParser(description="List the files a patch deletes and say whether each is still there.")
    ap.add_argument("patch")
    ap.add_argument("-p", type=int, default=1, dest="strip", help="leading path parts to drop, as patch -p (default 1)")
    ap.add_argument("-d", default=".", dest="tree", help="the folder the patch applies to (default: here)")
    a = ap.parse_args()

    try:
        with open(a.patch, "rb") as f:
            lines = f.read().decode("utf-8", "surrogateescape").splitlines(keepends=True)
    except OSError as e:
        print(f"patch_leftovers: cannot read {a.patch}: {e.strerror}", file=sys.stderr)
        return 2
    if is_context_diff(lines):
        print("patch_leftovers: this is a context diff. Only unified diffs are read (make it with diff -u or git diff).", file=sys.stderr)
        return 2

    wrong = 0
    seen = 0
    for old, new, stamp, nothing_left in read_patch(lines):
        if not nothing_left:
            continue
        deletes = new == "/dev/null" or stamp.startswith(EPOCH)
        rel = strip(old, a.strip)
        target = os.path.join(a.tree, rel)
        exists = os.path.lexists(target)
        seen += 1
        if deletes:
            if not exists:
                print(f"removed             {shown(rel)}")
            elif os.path.getsize(target) == 0:
                print(f"LEFT EMPTY          {shown(rel)}   (0 bytes: patch emptied it and kept it)")
                wrong += 1
            else:
                print(f"to be deleted       {shown(rel)}   (still has content: the patch is not applied yet)")
        elif not exists:
            print(f"GONE                {shown(rel)}   (the patch only empties this file, and it is not there: patch -E removes it)")
            wrong += 1
        else:
            print(f"emptied on purpose  {shown(rel)}   (the patch keeps this file; patch -E would remove it)")
    if seen == 0:
        print("this patch deletes no file and empties none")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
