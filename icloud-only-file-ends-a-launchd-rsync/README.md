# A launchd job cannot read a file that is in iCloud only, and macOS `rsync` ends the whole run there

A backup job that launchd starts has copied a folder in iCloud Drive every hour for months. One morning every run ends early with:

```
rsync(22383): error: …/package 2.json: mmap: Resource deadlock avoided
```

and exit code 20. Files that are on this disk and perfectly readable are no longer backed up, because the run ends before it gets to them. Run the same command from Terminal and it works.

## The trap

The file is in iCloud only: a placeholder with no content on this disk. `ls -lO` shows the flag `dataless`, and it uses 0 blocks. Reading it makes macOS download it, but only for a process that is allowed to ask. `man setiopolicy_np` on macOS 27.3:

> IOPOL_MATERIALIZE_DATALESS_FILES_DEFAULT … For IOPOL_SCOPE_PROCESS, all accesses will follow the system default policy (IOPOL_MATERIALIZE_DATALESS_FILES_OFF).
>
> New processes inherit the policy of their parent process.

`getiopolicy_np` shows the difference: 2 (on) in a shell in our Terminal, 1 (off) in a job started with `launchctl submit`. With "off" the read fails with `EDEADLK`, which prints as "Resource deadlock avoided". Nothing in that message says iCloud.

The second half is rsync's. The rsync that ships with macOS (openrsync) treats that error as the end of the run, not of the file. What it had finished by then stays; the rest is not copied, and how much that is changes from run to run.

Placeholders appear without you: a file that another Mac added and this one has not fetched yet, an iCloud duplicate (`name 2.ext`), or anything "Optimize Mac Storage" set aside.

## What we measured

`demo.sh` makes a small folder in your iCloud Drive, makes one of its three files iCloud-only with `brctl evict`, and copies the folder three ways. On macOS 27.3:

```
   a.txt  flags: -                      blocks on disk: 8
   m.txt  flags: compressed,dataless    blocks on disk: 0
   z.txt  flags: -                      blocks on disk: 8

downloads refused (what a launchd job gets)  exit 20  copied: 1 of 3 · z.txt copied: no
      rsync(61134): error: m.txt: mmap: Resource deadlock avoided
refused, iCloud-only files left out          exit 0   copied: 2 of 3 · z.txt copied: yes
downloads allowed                            exit 0   copied: 3 of 3 · z.txt copied: yes
   after that run, m.txt  blocks on disk: 8
```

`z.txt` is on this disk and readable, and the first run never copies it. Whether `a.txt` makes it varies: in nine runs here the first line said `copied: 1 of 3` three times and `0 of 3` six times. In a folder of 30 small files ahead of the first placeholder, 5 or 6 arrived. The demo imitates launchd with `policy.py off`. We also ran the first and the last case as real launchd jobs (`launchctl submit`): exit 20 with `z.txt` not copied, and exit 0 with all three.

## The fix

Pick one.

**Leave them out, and ask for them.** Before each run, list what is in iCloud only and exclude it:

```sh
find "$SRC" -flags +dataless -print -prune | cut -c$(( ${#SRC} + 1 ))- > skip
rsync -a --exclude-from=skip "$SRC/" "$DST/"
```

(`$SRC` without a trailing slash.) Each line is then a path anchored at the source root. If a name holds `*`, `?` or `[`, put a backslash in front of those characters and of any backslash in it; in a rule without a wildcard a backslash is taken as it stands. Then ask iCloud to fetch what you left out, so that the next run has it:

```sh
find "$SRC" -flags +dataless -print -prune | while IFS= read -r p; do brctl download "$p"; done
```

`brctl download` works from a launchd job. In our check the file was on disk two seconds later.

**Or let the job download.** `policy.py on COMMAND` switches the policy on for COMMAND and everything it starts (it needs `/usr/bin/python3`, which comes with Apple's Command Line Tools). The job then fetches whatever it reads, which is what you want for a small folder and not for one where macOS has set gigabytes aside to save space.

## Why the usual advice misses it

The command is correct and has worked for months, and it works again when you try it by hand, because your Terminal may download and the job may not. The error names a deadlock. And the exit code is 20, not the 23 that scripts expect for "some files were not transferred".

333 iCloud duplicates in one work folder stopped an hourly mirror of 450,000 files for seven hours. Finding every iCloud-only file in that tree with `find -flags +dataless` takes 13 seconds.
