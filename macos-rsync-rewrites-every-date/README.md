# On macOS, an rsync run that copies nothing still writes to every file in the mirror

You run the same mirror command every hour:

```sh
rsync -a src/ dst/
```

Nothing changed at the source, so the run should only look. On a current Mac it also writes: it sets the attributes of every file in the mirror again (dates, and with `-a` owner and mode). On a local disk you never notice. On a network share, or in an encrypted disk image on one, that is the whole cost of the pass.

## The trap

`/usr/bin/rsync` on macOS is openrsync:

```
$ /usr/bin/rsync --version
openrsync: protocol version 29
rsync version 2.6.9 compatible
```

Its own manual page says of `-t, --times`: "Set destination file and directory modification time to match the source when it is updated or created." (`man rsync`, macOS 27.3.) In practice it also does so for a file it finds up to date. You can see it on the mirror: after a run that copied nothing, every file's change time is the time of that run, and its access time is the same second.

## What we measured

`demo.sh` makes 2,000 files and a mirror, then counts the files in the mirror whose inode change time moved during each step. On macOS 27.3:

```
step                                           files written to in the mirror
rsync -a again, nothing changed                  2000 of 2000
the same as a dry run (-n)                          0 of 2000
3 files changed: dry run, then --files-from         3 of 2000
rsync -a once more, nothing changed              2000 of 2000
```

The same script on rsync 3.5.2 (Alpine Linux) prints 0, 0, 3 and 0. `RSYNC=/path/to/rsync ./demo.sh` runs it against another rsync.

## The fix

A dry run writes nothing and still knows what differs. So make two steps of it. The idea, for files only:

```sh
rsync -a -n -8 --out-format='%n' src/ dst/ | grep -v '/$' | sed 's#^#./#' > list
rsync -a --files-from=list src/ dst/
```

Use `quick-mirror.sh SRC DST` instead of those two lines. It is the same idea with the details that bit us:

- the dry run needs `-8`. Without it a name with a curly quote, a long dash, an emoji or most non-Latin letters is printed as `\#ooo` codes, the line names nothing, and that file is never copied;
- a folder goes on the list **without its trailing slash**. With the slash, rsync also rewrites the files directly inside it;
- every path gets `./` in front, so a top-level name that starts with `#` or `;` is not read as a comment;
- a folder that already exists in the mirror is listed only because its own date differs, and a list-driven run never sets that date. It is dropped from the list;
- a listed file that is gone when the copy starts makes this rsync skip part of the list, so the script filters the list and copies again ([the folder next door](../macos-rsync-files-from-stops-at-a-missing-file/) has that trap on its own);
- a dangling link stays off the list: rsync follows a listed path, fails on it, and skips what sorts after it. The script says how many it left out;
- a scan that ends with exit 23 and nothing but `No such file or directory` lines is a good scan: files went away under it, and the list is whole for everything else. Any other scan error (an unreadable folder, say) stops the script before it copies anything.

Five things a list cannot carry: a change of permissions only, a folder's own date, a link whose target changed (the dry run does not list it), a dangling link, and a name with a line break in it (the dry run prints it as `\#012` even with `-8`). Run a plain `rsync -a` once a week for those, and accept that this one pass rewrites everything once.

The script never deletes. If you need deletions, [that is its own trap on macOS](../macos-rsync-delete-with-backup-dir/).

## Why the usual advice misses it

The usual advice is "install rsync 3 from Homebrew", which works where you can. The cause stays invisible otherwise: the run exits 0, prints nothing, and copies nothing. We found it by sampling the receiving process, which spent a third or more of its time setting attributes (`utimensat`, then `fchownat` and `fchmodat`), and by reading the change time of a file nobody had touched.

A tree of 409,000 files, mirrored into an encrypted disk image on a NAS: a pass that copied nothing took 111 and 124 minutes. With the two steps the hourly pass takes 16 to 31 minutes, and nearly all of that is the scan: reading the mirror's file index off the NAS.
