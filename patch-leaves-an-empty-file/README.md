# `patch` deletes a file's content and leaves the file

You apply a patch that removes a file. `patch` prints `patching file 'notes/old.md'` and exits 0. The file is still there, zero bytes long. On macOS that is what `/usr/bin/patch` does by default, and nothing in its output says so.

## The trap

A diff says "this file is gone" in one of two ways: `/dev/null` as the new name (what `git diff` writes), or every line removed and the missing side dated the Epoch (what `diff -ruN` writes for a file that exists only in the old tree). GNU patch reads either as an order to delete. Its manual:

> When given such a patch, patch normally creates a new file or removes the old file. However, when conforming to POSIX […], patch does not remove the old file, but leaves it empty.

([Creating and Removing Files](https://www.gnu.org/software/diffutils/manual/html_node/Creating-and-Removing.html), GNU diffutils manual.)

Apple's patch does the second thing without being asked. A patch that deletes a file removes it only with `-E` (`--remove-empty-files`).

## What each tool does

`demo.sh` builds five small cases in a temp folder and applies each three ways. On macOS 27.3 (`patch 2.0-12u11-Apple`, `git 2.54.0`) it printed:

| The patch | `patch` | `patch -E` | `git apply` |
|---|---|---|---|
| deletes a file (`+++ /dev/null`, git style) | **left, 0 bytes**, exit 0 | removed | removed |
| deletes a file (`diff -u file /dev/null`) | **left, 0 bytes**, exit 0 | removed | removed |
| tree diff, file only on the old side (`diff -ruN`) | **left, 0 bytes**, exit 0 | removed | **left, 0 bytes**, exit 0 |
| undo (`-R`) of a patch that created the file | removed | removed | removed |
| empties a file on purpose (it should stay) | left, 0 bytes | **removed** | left, 0 bytes |

Three things to read from it:

1. In all three delete cases plain `patch` kept the file, and every run exited 0.
2. `-E` fixes that and overshoots: it removes any file that ends up empty, so a patch that empties `pkg/__init__.py` on purpose loses the file.
3. `git apply` tells "deleted" from "emptied", and it works outside a repository. It missed the tree diff here: Apple's `diff` dates the missing side without a time zone (`1969-12-31 18:00:00` on this Mac), and `git apply` knows the Epoch only with one. With ` -0600` added to that line by hand, it removed the file.

The same demo with GNU patch 2.8 on Debian 13: plain `patch` removed the file in the first three rows and kept the emptied one in the last. With `--posix` it left the 0-byte file, as its manual says.

`./demo.sh` shows your own tools. `PATCH=/path/to/gpatch ./demo.sh` tests another patch.

## Why it bites

An empty file is not a missing file. `test -e` is true and a glob still matches it. A loader that walks the folder opens it: Python's `json.load` stops on `Expecting value: line 1 column 1 (char 0)`. The check people run after `patch` is the exit code and the `patching file` lines. Both look right.

## The fix

- **A patch that may delete files, on a tree where no file is empty on purpose:** `patch -E -p1 -i change.patch`. Apple's patch and GNU patch both take `-E`.
- **A patch made by git:** `git apply change.patch`. It removes what the patch deletes and keeps what the patch empties.
- **Either way, look afterwards:**

  ```sh
  python3 patch_leftovers.py change.patch
  # LEFT EMPTY          notes/old.md   (0 bytes: patch emptied it and kept it)
  # emptied on purpose  pkg/__init__.py   (the patch keeps this file; patch -E would remove it)
  ```

  It reads a unified diff, which is what `git diff` and `diff -u` write, and says of every file the patch deletes whether it is removed, left empty, or not touched yet. It exits 1 when a file is left empty, and also when a file the patch only empties is gone, which is what `-E` does to it. Run it before the patch and you get the list of files the patch is about to delete. `-p0` works as in `patch`. `-d /path/to/tree` names the tree to look in. A context diff (`diff -c`) is refused with exit 2.

## Why the usual check misses it

The usual advice is "check that patch exited 0 and printed no rejects". This failure has neither. The content really is gone, so a grep for the old text finds nothing and the delete looks done. Only something that lists files notices.

It caught us twice in one evening. Two batches of patches each retired one note from a folder that a loader indexes. Both runs exited 0. Both notes were still there, at 0 bytes.
