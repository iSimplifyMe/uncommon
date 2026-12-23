#!/usr/bin/env python3
"""What do Python clients do with a header value that ends in a newline or a space?

    python3 clients.py http://127.0.0.1:PORT/
"""
import sys
import urllib.error
import urllib.request

url = sys.argv[1]
cases = {
    "clean": "s3cret-value",
    "value + \\n": "s3cret-value\n",
    "value + \\r\\n": "s3cret-value\r\n",
    "value + space": "s3cret-value ",
}


def one_line(e):
    return "%s: %s" % (type(e).__name__, " ".join(str(e).split())[:60])


for name, value in cases.items():
    try:
        req = urllib.request.Request(url, headers={"X-Secret": value})
        try:
            with urllib.request.urlopen(req, timeout=5) as r:
                print("python urllib     | %-14s | HTTP %s | %s" % (name, r.status, r.read().decode().strip()))
        except urllib.error.HTTPError as e:
            print("python urllib     | %-14s | HTTP %s | %s" % (name, e.code, e.read().decode().strip()))
    except Exception as e:  # noqa: BLE001  (the point is to show what each client raises)
        print("python urllib     | %-14s | THROWS %s" % (name, one_line(e)))

try:
    import requests
except ImportError:
    requests = None
    print("python requests   | (not installed, skipped)")

if requests:
    for name, value in cases.items():
        try:
            r = requests.get(url, headers={"X-Secret": value}, timeout=5)
            print("python requests   | %-14s | HTTP %s | %s" % (name, r.status_code, r.text.strip()))
        except Exception as e:  # noqa: BLE001
            print("python requests   | %-14s | THROWS %s" % (name, one_line(e)))
