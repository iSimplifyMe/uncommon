# uncommon

Things we hit while running a fleet of about ninety repos, a hundred and fifty hostnames, two WordPress hosts and a handful of AWS and Cloudflare accounts with one operator and an AI chief of staff. Each folder is one thing: what broke or what was missing, why the usual advice did not cover it, and the fix with the code we actually ran.

If something isn't common, it's probably because it just hasn't been common yet.

| Folder | What it gives you |
|---|---|
| [`call-claude-launcher/`](call-claude-launcher/) | A one-click macOS launcher for a terminal AI session, with a Dock icon, and the macOS automation-permission trap that silently breaks the obvious AppleScript version. |
| [`dangling-cloudfront-cnames/`](dangling-cloudfront-cnames/) | Find DNS records that still point at CloudFront distributions you deleted, even when a Cloudflare proxy hides the usual NXDOMAIN signal. |
| [`secret-trailing-newline/`](secret-trailing-newline/) | Why a secret saved with a trailing newline works for months and then fails: `fetch` strips it, other clients refuse it, and a compare never matches. A demo you can run and a checker that never prints the value. |
| [`org-secret-fallback/`](org-secret-fallback/) | Deleting a repository's static keys does not stop the workflows you forgot to move: they fall back to the organization secret of the same name. A script that finds every reference on every branch. |
| [`agent-runbook-that-grew/`](agent-runbook-that-grew/) | The runbook every AI agent session read first and added to reached 1.45 MB in four weeks. How to cut it to 24 KB, keep the old file as a frozen archive, and stop it growing back. |
| [`patch-leaves-an-empty-file/`](patch-leaves-an-empty-file/) | On macOS, `patch` empties a file that a patch deletes and leaves it behind at 0 bytes, with exit 0. What `-E` and `git apply` do instead, a demo for your own tools, and a checker that lists the leftovers. |
| [`cloudflared-usage-error-exits-0/`](cloudflared-usage-error-exits-0/) | A `cloudflared` flag on the wrong side of `run` prints help to stdout and exits 0, so the job that runs your tunnel reports success while the tunnel is down. A demo, and a wrapper for services that should never exit. |
| [`macos-rsync-delete-with-backup-dir/`](macos-rsync-delete-with-backup-dir/) | macOS's `rsync` is openrsync: next to `--backup --backup-dir`, `--delete` removes nothing and says nothing. A demo table, and a mirror script that does the delete pass itself. |
| [`macos-rsync-rewrites-every-date/`](macos-rsync-rewrites-every-date/) | macOS's `rsync` sets the attributes of every file it finds up to date, so a run that copies nothing still writes to the whole mirror: 2 hours for 409,000 files on a network image. A demo, and a mirror script that lists with a dry run and copies only the list. |
| [`macos-rsync-files-from-stops-at-a-missing-file/`](macos-rsync-files-from-stops-at-a-missing-file/) | On macOS, `rsync --files-from` skips every listed path that sorts after one that no longer exists, with one error line and exit 23. A demo you can point at any rsync, and a copy script that survives it. |
| [`icloud-only-file-ends-a-launchd-rsync/`](icloud-only-file-ends-a-launchd-rsync/) | A job that launchd starts cannot read a file that is in iCloud only ("Resource deadlock avoided"), and macOS's `rsync` ends the whole run there. A demo you can run, two fixes, and a helper that sets the download policy. |

MIT licensed. Maintained by [iSimplifyMe](https://isimplifyme.com). Issues and pull requests welcome; so is "this is wrong, here is why."
