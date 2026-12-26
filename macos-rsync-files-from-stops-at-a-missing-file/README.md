# On macOS, `rsync --files-from` skips everything that sorts after a listed file that is gone

You build a list of paths and hand it to rsync:

```sh
rsync -a --files-from=list src/ dst/
```

Between the moment the list was made and the moment rsync reads it, one file was deleted. You expect one error line for that file and everything else copied.

## The trap

On a current Mac (`/usr/bin/rsync` is openrsync, protocol 29), every listed path that sorts after the missing one is skipped as well. The only sign is the same single error line and exit code 23.

## What we measured

`demo.sh` lists six files that exist and one that does not. On macOS 27.3 (`openrsync: protocol version 29`):

```
all six listed files exist               exit 0   arrived: a1.txt a2.txt a3.txt z1.txt z2.txt z3.txt
m-gone.txt does not exist, listed LAST   exit 23  arrived: a1.txt a2.txt a3.txt
      rsync(65359): error: m-gone.txt: stat: No such file or directory
0-gone.txt does not exist, listed LAST   exit 23  arrived:
      rsync(65371): error: 0-gone.txt: stat: No such file or directory
the last list through copy-list.sh       exit 0   arrived: a1.txt a2.txt a3.txt z1.txt z2.txt z3.txt
      copy-list: 1 run(s), 1 listed path(s) gone, 0 dangling link(s) left out, exit 0
```

The missing name stands last in the list both times. What decides is where it **sorts**, by the bytes of the whole path (so capitals come before small letters, and `b.txt` before `b/x.txt`): `m-gone.txt` sorts after the `a` files, so those arrive and the `z` files do not; `0-gone.txt` sorts first, and nothing arrives. With two missing paths, only the first is reported.

A dangling link sets off the same trap although its path exists: rsync follows a listed path, and the link leads nowhere.

The same script on rsync 3.5.2 (Alpine Linux) copies all six files in both cases, with exit 23 and a `link_stat ... failed` line for the missing one. `RSYNC=/path/to/rsync ./demo.sh` runs it against another rsync.

## Two errors that look alike

A file that goes away a moment **later**, while the copy is already running, gives a different line and costs only itself:

```
rsync(84993): error: big/b2.txt: open (2) in /…/src: No such file or directory
```

Both cases end in exit 23, and both lines end in `No such file or directory`. `stat:` means part of the list was never looked at. `open (2)` means one file was lost and the rest is fine. A script that waves both through, because "a file went away, that is normal", calls a short copy complete.

## The fix

Do not trust a list across a gap in time, and do not accept the exit code on its own. `copy-list.sh SRC DST LIST`:

1. drops every listed path that no longer exists, and counts dangling links apart (it leaves them out and says so; a plain `rsync -a` of the folder copies such a link);
2. runs the copy;
3. if rsync still reports only `No such file or directory`, does both again, up to five times. A file that is already copied is skipped.

It also puts `./` in front of every path, because a listed name that starts with `#` or `;` is otherwise read as a comment and silently not copied, and it drops a carriage return at the end of a line.

## Why the usual advice misses it

On rsync 3 the list survives a missing entry, so scripts and answers written there say "exit 23 means some files could not be transferred" and move on. And a test will not catch it if every file it deletes happens to sort at the end of the list: stopping there and carrying on look the same. Ours did exactly that.

One hourly pass of ours listed 2,816 items. One of them was deleted before the copy read the list. 210 items were copied, the log showed one error line, and the pass was reported complete.
