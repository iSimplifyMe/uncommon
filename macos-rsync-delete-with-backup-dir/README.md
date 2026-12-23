# On macOS, `rsync --delete` removes nothing when `--backup-dir` is set

You keep a mirror with the classic pair:

```sh
rsync -a --delete --backup --backup-dir=.deleted-2026-12-22 src/ dst/
```

Files that change or disappear at the source are meant to move into the dated folder, and the mirror stays equal to the source. On a current Mac the deleted files never leave the mirror. The run exits 0 and prints nothing about it, even with `-v`.

## The trap

`/usr/bin/rsync` on macOS is not rsync any more:

```
$ /usr/bin/rsync --version
openrsync: protocol version 29
rsync version 2.6.9 compatible
```

The rsync 3.x manual promises the behaviour your script was written for. `--backup`: "preexisting destination files are renamed as each file is transferred or deleted". `--backup-dir=DIR`: "This implies the --backup option, and tells rsync to store all backups in the specified directory on the receiving side." ([rsync(1)](https://download.samba.org/pub/rsync/rsync.1), version 3.5.2.)

openrsync's own README says it "accepts only a subset of rsync's command-line arguments" ([openrsync](https://github.com/kristapsdz/openrsync)). Its man page on macOS says of `--backup-dir`: "When combined with the --backup flag, openrsync will store backups of files being replaced in the designated backup directory on the receiving side." Files being replaced: no line of that page mentions a backup of a deleted file. Both flags are accepted, so nothing warns you that they mean less.

## What we measured

`demo.sh` builds a source and a mirror in a temp folder, deletes two files and changes one at the source, and syncs again. On macOS 27.3:

| Flags (after `-a`) | The two deleted files | Old copy of the changed file | Exit |
|---|---|---|---|
| `--delete` | removed | not kept | 0 |
| `--delete --backup --backup-dir=DIR` | **still in the mirror** | in DIR | 0 |
| `--delete --backup-dir=DIR` | removed | **not kept** | 0 |
| `--delete --backup` | renamed to `name~` | kept as `keep~` | 23 |
| `--delete-after --backup --backup-dir=DIR` | **still in the mirror** | in DIR | 0 |

That is two traps:

1. **With the pair, deletion stops.** Nothing is moved to DIR and nothing is removed. `-v` prints no `deleting` line, and a dry run with the same flags lists no deletions either.
2. **`--backup-dir` alone keeps no backups.** In rsync 3.x it implies `--backup`. Here it does not, so a script that relied on that keeps no old versions at all.

The fourth row ends with exit code 23 and `fchownat: Operation not permitted` for each renamed file on this Mac, and the renamed files come out with no permission bits, dated 1969.

The same demo on rsync 3.2.7 (Ubuntu 22.04) prints "moved to the backup dir" and "in the backup dir" for rows 2, 3 and 5, exit 0 on every row, and two `deleting` lines where macOS printed none. `RSYNC=/path/to/rsync ./demo.sh` runs it against another rsync.

## The fix

Make the delete its own pass. A dry run of plain `--delete`, without the backup flags, does list what it would remove:

```sh
rsync -a -n -v -8 --delete src/ dst/ | sed -n 's/^deleting //p'
```

Keep the `-8`. Without it, a name with an accent or an emoji is printed as `\#ooo` codes and matches no file.

`mirror.sh SRC DST` does the whole job:

1. finds every path that changed between file and folder and sets the old one aside, because openrsync replaces a file with a folder without keeping the file, and stops on the reverse;
2. copies with `--backup --backup-dir`, so old versions of changed files go to `DST/.deleted-YYYY-MM-DD/`;
3. takes the `deleting` lines from a dry run of plain `--delete`, with the dated folders excluded so they are not listed themselves;
4. moves those files into the dated folder and removes the folders they leave empty.

It refuses when more entries than `MAXDEL` (default 5000) would be set aside: the empty folder an unmounted disk leaves behind looks like "everything was deleted". It counts what it moved against what was listed and exits 1 when they differ, which is what a name with a line break in it causes. It was tested on openrsync and on rsync 3.2.7, with names that hold a space, a tab, a quote, a backslash, accents in both Unicode forms, an emoji, Japanese and a leading dash. Afterwards `diff -r -x '.deleted-*' src dst` was clean.

## Why the usual check misses it

A mirror with too many files still looks like a good backup. Every run exits 0, the changed files are right, and a spot check of any file that still exists at the source passes. You notice on the day the mirror has to be equal: a restore brings back everything you ever deleted, or the disk fills.

On the mirror where we found it, 168 files that the source no longer had were still there.
