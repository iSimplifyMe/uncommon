#!/usr/bin/python3
"""policy.py on|off COMMAND [ARGS ...]

Run COMMAND with the download of iCloud-only ("dataless") files allowed (on) or refused (off).
The setting is the process I/O policy IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES of setiopolicy_np(3);
a new process inherits it from its parent, so it holds for everything COMMAND starts.
Needs /usr/bin/python3, which comes with Apple's Command Line Tools (xcode-select --install).
"""
import ctypes, os, sys

IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS = 3, 0
value = {"off": 1, "on": 2}.get(sys.argv[1] if len(sys.argv) > 2 else "")
if value is None:
    sys.exit(__doc__)
libc = ctypes.CDLL(None, use_errno=True)
if libc.setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS, value) != 0:
    sys.exit("setiopolicy_np: " + os.strerror(ctypes.get_errno()))
try:
    os.execvp(sys.argv[2], sys.argv[2:])
except OSError as e:
    sys.exit("policy.py: cannot run %s: %s" % (sys.argv[2], e.strerror))
