#!/usr/bin/env python3
"""Print every section title of a long Markdown runbook, with the bold lead of each bullet.

    python3 extract_leads.py RUNBOOK.md > leads.txt

A section starts at a `## ` heading. A lead is the bold text that opens a bullet or a
numbered item: `- **Like this.** and then the story`. Sections without any lead print
their first three non-empty lines instead, so nothing is skipped silently.

Output, one block per section:
    #12 L168 [3KB] <section title>
      · <lead>
      · <lead>
The last line (on stderr) gives the totals, so you can see what share of the file you
are about to read.
"""
import re
import sys

LEAD = re.compile(r"^\s*(?:[-*]|\d+\.)\s+\*\*(.+?)\*\*")


def main(argv):
    if len(argv) != 1 or argv[0] in ("-h", "--help"):
        print(__doc__.strip())
        return 0 if argv else 2
    with open(argv[0], encoding="utf-8") as f:
        lines = f.read().split("\n")
    starts = [i for i, l in enumerate(lines) if l.startswith("## ")]
    out_bytes = leads = 0
    for k, s in enumerate(starts):
        e = starts[k + 1] if k + 1 < len(starts) else len(lines)
        body = lines[s + 1:e]
        size = sum(len(l.encode("utf-8")) + 1 for l in body)
        rows = ["#%d L%d [%dKB] %s" % (k + 1, s + 1, size // 1024, lines[s][3:].strip()[:230])]
        found = [m.group(1).strip() for m in (LEAD.match(l) for l in body) if m]
        if found:
            leads += len(found)
            rows += ["  · " + x[:170] for x in found]
        else:
            rows += ["  ~ " + l.strip()[:220] for l in [l for l in body if l.strip()][:3]]
        text = "\n".join(rows)
        out_bytes += len(text.encode("utf-8")) + 1
        print(text)
    total = sum(len(l.encode("utf-8")) + 1 for l in lines)
    print("%d sections · %d leads · %d bytes of %d (%.0f%%)"
          % (len(starts), leads, out_bytes, total, 100.0 * out_bytes / max(total, 1)), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
