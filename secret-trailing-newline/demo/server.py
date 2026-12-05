#!/usr/bin/env python3
"""A local server that compares one header with a secret, byte for byte,
and answers with exactly what arrived (as a repr). For the demo only."""
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

EXPECT = "s3cret-value"


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        got = self.headers.get("X-Secret")
        ok = got == EXPECT
        body = ("got=%r ok=%s\n" % (got, ok)).encode()
        self.send_response(200 if ok else 401)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
