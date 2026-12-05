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

MIT licensed. Maintained by [iSimplifyMe](https://isimplifyme.com). Issues and pull requests welcome; so is "this is wrong, here is why."
