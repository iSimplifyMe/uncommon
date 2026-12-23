#!/bin/sh
# must-stay-up.sh COMMAND [ARGS...]
# For a service that should never end by itself (a tunnel, an agent, a queue worker).
# The command's own exit code is not trusted: if it ends for any reason, exit code 0 included,
# this wrapper exits 1 and says so on stderr. It exits 0 only when the wrapper itself was told
# to stop (TERM, INT, HUP or QUIT), and then it stops the command with TERM.
#
#   must-stay-up.sh cloudflared tunnel --config /etc/cloudflared/config.yml run
#
# Point your launchd job, systemd unit or cron @reboot line at this instead of the bare command.
[ $# -ge 1 ] || { echo "usage: must-stay-up.sh COMMAND [ARGS...]" >&2; exit 2; }

stopping=0
child=
trap 'stopping=1; [ -z "$child" ] || kill -TERM "$child" 2>/dev/null' TERM INT HUP QUIT
"$@" &
child=$!
[ "$stopping" = 0 ] || kill -TERM "$child" 2>/dev/null   # told to stop before the pid was known

wait "$child"; code=$?
if [ "$stopping" = 1 ]; then
  wait "$child" 2>/dev/null   # the first wait returns when the signal arrives; this one waits for the command to finish
  exit 0
fi
echo "must-stay-up: '$1' ended by itself (exit code $code). A service that should stay up has no successful exit." >&2
exit 1
