# A secret with a trailing newline works until the day it doesn't

You save an API key to a file (`aws ... --output text > key.txt`, `echo "$KEY" > key.txt`, a paste from a dashboard into an editor), load the file into a secret store, and the integration works. The stored value is the key plus `\n`. Nothing tells you, because the first program that used it was a Node service calling `fetch`.

## The trap

`fetch` cleans a header value before it sends it: leading and trailing whitespace, newlines included, is removed. The Fetch standard calls this [normalizing the value](https://fetch.spec.whatwg.org/#concept-header-value-normalize). So `Authorization: Bearer abc\n` goes out as `Bearer abc`, and the receiver accepts it. The newline is still in your secret store, waiting for one of three things:

1. **Another client sends it.** Node's own `http.request`, Python's `urllib` and `requests` all refuse a header value that holds a newline, so the call throws. Loud, but it happens in production, on the day someone ports the caller.
2. **The value is used as something other than a header.** An HMAC signature, a Basic-auth string, a URL, a hash compare. Now the newline is part of the secret and nothing matches. This is the quiet one: a 401 with a key that is "correct" everywhere you look.
3. **The receiver holds the newline and the sender does not.** The receiver compares what arrives with its own stored copy, byte for byte, and refuses every request.

The shell hides it too. `KEY=$(cat key.txt)` drops trailing newlines, so the value looks clean in every test you run by hand, while a tool that reads the file or stdin stores every byte.

## What each client does

Run on Node 26, Python 3.14 with requests 2.33, and curl 8.14 against a local server that compares the header byte for byte. `demo/run.sh` repeats it on your versions.

| Client | value + `\n` | value + `\r\n` | value + one space |
|---|---|---|---|
| Node `fetch` | sent clean, accepted | sent clean, accepted | sent clean, accepted |
| `curl -H` | sent clean, accepted | sent clean, accepted | sent with the space, refused |
| Node `http.request` | throws `ERR_INVALID_CHAR` | throws | sent with the space, refused |
| Python `urllib` | throws `ValueError` | throws | sent with the space, refused |
| Python `requests` | throws | throws | sent with the space, refused |

Two clients forgive the newline and three refuse it. None of them tells you the stored value is wrong.

## The fix

- **Write the value without a newline.** `printf %s "$KEY" > key.txt`, never `echo`. In Python, `sys.stdout.write(value)`, never `print`. Any command that prints a key ends the line, so `some-cli get-key > key.txt` saves key plus `\n`: strip it where you write it.
- **Check a stored secret by length and digest, never by eye and never by "the service works".**

  ```sh
  printf 's3cret-value\n' | python3 check_secret.py
  # bytes: 13
  # sha256: c83816b5d3e6...
  # PROBLEM: ends with a newline (0x0a)
  # clean value would be: 12 bytes, sha256 bf496b76b91b...
  ```

  It reads stdin, prints the byte length and the first 12 hex digits of the SHA-256, and says whether the value starts or ends with whitespace or holds a control character. It never prints the value. Run it on every place that holds the secret and compare the two lines.
- **When a key works in one service and gets a 401 in another, compare lengths first.** A length that is one more than the issuer's is this bug.

## Why the usual check misses it

The usual check is "does the integration work". With `fetch` as the sender, it does, for as long as nothing changes. We hit this three times in five months, in three different products, before the length-and-digest check became the rule. The third time the stored secret was 65 bytes where the issuer's was 64, and nothing had failed yet, because the caller used `fetch`.
