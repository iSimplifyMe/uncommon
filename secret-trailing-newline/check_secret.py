#!/usr/bin/env python3
"""Check a secret's shape without ever printing it.

    python3 check_secret.py < key.txt
    some-cli get-key | python3 check_secret.py

Prints the byte length and the first 12 hex digits of the SHA-256, then one PROBLEM
line for each thing that should not be in a secret: a trailing newline, a carriage
return, leading or trailing whitespace, any control character. Exit 0 when clean,
1 when there is a problem, 2 when stdin is empty.

Compare the `bytes` and `sha256` lines between every place that holds the secret.
"""
import hashlib
import sys


def main():
    data = sys.stdin.buffer.read()
    if not data:
        print("PROBLEM: nothing on stdin")
        return 2
    print("bytes: %d" % len(data))
    print("sha256: %s..." % hashlib.sha256(data).hexdigest()[:12])
    problems = []
    if data.endswith(b"\r\n"):
        problems.append("ends with a carriage return and newline (0x0d 0x0a)")
    elif data.endswith(b"\n"):
        problems.append("ends with a newline (0x0a)")
    elif data.endswith(b"\r"):
        problems.append("ends with a carriage return (0x0d)")
    if data[:1] in (b" ", b"\t") or data.rstrip(b"\r\n")[-1:] in (b" ", b"\t"):
        problems.append("starts or ends with a space or tab")
    inner = data.rstrip(b"\r\n")
    control = sum(1 for b in inner if b < 0x20 or b == 0x7F)
    if control:
        problems.append("holds %d control character(s) inside the value" % control)
    if data.startswith(b"\xef\xbb\xbf"):
        problems.append("starts with a byte-order mark (the file was saved by an editor as UTF-8 with BOM)")
    for p in problems:
        print("PROBLEM: " + p)
    if not problems:
        print("ok: no surrounding whitespace, no control characters")
    stripped = data.strip()
    if problems and stripped != data:
        print("clean value would be: %d bytes, sha256 %s..." % (len(stripped), hashlib.sha256(stripped).hexdigest()[:12]))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
