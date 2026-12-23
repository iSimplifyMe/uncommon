# A misplaced `cloudflared` flag exits 0, and the job that runs your tunnel reports success

You put one flag on the wrong side of `run` in the command that starts a Cloudflare Tunnel. `cloudflared` prints its help text and exits with code 0. The scheduled task, launchd job or systemd unit that runs it records a clean exit. The tunnel is down and the thing whose job is to notice says everything is fine.

## The trap

`cloudflared tunnel run` has two places for flags. Its own help gives the grammar:

```
cloudflared tunnel [tunnel command options] run [subcommand options] [TUNNEL]
```

`--logfile` is a tunnel command option, so it goes before `run`. Cloudflare's [run parameters](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/configure-tunnels/cloudflared-parameters/run-parameters/) page writes it `cloudflared tunnel --logfile <PATH> run <UUID or NAME>`. Put it after `run`, where it reads just as naturally:

```
$ cloudflared tunnel --config /etc/cloudflared/config.yml run --logfile /var/log/cloudflared.log
Incorrect Usage: flag provided but not defined: -logfile

NAME:
  cloudflared tunnel run - Proxy a local web server by running the given tunnel

USAGE:
  cloudflared tunnel [tunnel command options] run [subcommand options] [TUNNEL]
...
$ echo $?
0
```

Three things keep it quiet:

1. **The exit code is 0.** A config file that does not exist exits 1. A flag that does not exist exits 0.
2. **The message goes to stdout.** Nothing is written to stderr, so a job that keeps only the error stream has an empty file.
3. **The log file is never made.** Parsing failed before logging began, so the log you asked for cannot contradict the green status.

## What we measured

`demo.sh` runs four commands and starts no tunnel. On macOS, with 2026.2.0 from Homebrew and with 2026.12.2, the newest release on 2026-12-22:

| Command | Exit | stdout lines | stderr lines | Log file made |
|---|---|---|---|---|
| `tunnel --config X run --logfile L` (flag after `run`) | **0** | 70 / 72 | 0 | no |
| `tunnel run --no-such-flag` | **0** | 70 / 72 | 0 | n/a |
| `cloudflared --no-such-flag` | **0** | 54 | 0 | n/a |
| `tunnel --config X --logfile L run` (right order, X missing) | 1 | 0 | 1 | yes |

The two line counts are the two versions. The Windows build 2026.5.2 did the same when this caught us in July. `CLOUDFLARED=/path/to/cloudflared ./demo.sh` tests another build.

## The fix

- **Check which side of `run` a flag belongs on.** `cloudflared tunnel run --help` prints two lists, "TUNNEL COMMAND OPTIONS" and "SUBCOMMAND OPTIONS". `--config`, `--logfile`, `--loglevel` and `--metrics` are in the first.
- **Ask Cloudflare about the tunnel, not the job.** `GET /accounts/{account_id}/cfd_tunnel/{tunnel_id}` returns a `status` of `inactive`, `degraded`, `healthy` or `down`. The [API reference](https://developers.cloudflare.com/api/resources/zero_trust/subresources/tunnels/subresources/cloudflared/methods/get/) defines `down` as "tunnel can not serve traffic as it has no connections to the Cloudflare Edge". Alert on anything that is not `healthy`. This check works whatever starts the tunnel, a Windows scheduled task included.
- **Where the job runs a shell, do not let the exit code of a keep-alive service vouch for it.** `must-stay-up.sh` wraps a command that should never end by itself. If the command ends for any reason, exit code 0 included, the wrapper exits 1 and says why on stderr. It exits 0 only when the wrapper itself is told to stop, and then it stops the command.

  ```sh
  ./must-stay-up.sh cloudflared tunnel --config /etc/cloudflared/config.yml run --logfile /var/log/cloudflared.log
  # must-stay-up: 'cloudflared' ended by itself (exit code 0). A service that should stay up has no successful exit.
  # exit code 1
  ```

- **Test the job the way it will really start.** Ours had been started once by hand, with a working command. That process kept the tunnel up until the first restart of the machine, and only then did the scheduled command run for the first time.

## Why the usual check misses it

We had three checks and each one watched something else. The scheduler showed last result 0. The uptime probe on the public hostname got the same 302 every time, because the sign-in page in front of the tunnel is served at Cloudflare's edge whether the tunnel is up or not. A heartbeat fired whenever the local app's port was listening, and the app never stopped.

The tunnel was down for 53 days.
