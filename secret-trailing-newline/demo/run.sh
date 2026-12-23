#!/bin/sh
# Start the local compare server, send it the same secret four ways from each client, stop the server.
#   ./run.sh            (needs python3; uses node and curl when they are installed)
set -eu
cd "$(dirname "$0")"

PORT=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1]); s.close()')
URL="http://127.0.0.1:$PORT/"
python3 server.py "$PORT" &
SERVER=$!
trap 'kill "$SERVER" 2>/dev/null || true' EXIT INT TERM
sleep 1

if command -v node >/dev/null 2>&1; then node clients.mjs "$URL"; else echo "node               | (not installed, skipped)"; fi
python3 clients.py "$URL"

if command -v curl >/dev/null 2>&1; then
  NL='
'
  CR=$(printf '\r')
  send() { # $1 = label, $2 = value
    printf 'curl -H           | %-14s | ' "$1"
    curl -s -m 5 -w ' [HTTP %{http_code}]' -H "X-Secret: $2" "$URL" | tr '\n' ' '
    echo
  }
  send 'clean' 's3cret-value'
  send 'value + \n' "s3cret-value$NL"
  send 'value + \r\n' "s3cret-value$CR$NL"
  send 'value + space' 's3cret-value '
fi

echo
echo "How the newline gets in, and how the shell hides it:"
TMP=$(mktemp -d)
echo 's3cret-value' > "$TMP/echo.txt"
printf %s 's3cret-value' > "$TMP/printf.txt"
echo "  echo   > file : $(wc -c < "$TMP/echo.txt" | tr -d ' ') bytes"
echo "  printf > file : $(wc -c < "$TMP/printf.txt" | tr -d ' ') bytes"
V=$(cat "$TMP/echo.txt")
echo "  \$(cat file)   : $(printf %s "$V" | wc -c | tr -d ' ') bytes   <- the shell dropped the newline, so a test by hand looks clean"
rm -rf "$TMP"
