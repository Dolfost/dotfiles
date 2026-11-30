"""Hold the abstract socket name of Hyprland's X display.

Hyprland's Xwayland listens only on the /tmp/.X11-unix/X<n> paths. An X server
started with -displayfd (xvfb-run --auto-display, so drawio-headless and
friends) probes displays by binding sockets, without reading /tmp/.X<n>-lock;
on a path that is taken it unlinks the file and binds again. It therefore
claims :0, deletes Hyprland's socket and removes its own on exit. No new X11
client can connect after that, and Steam's sandbox, which bind-mounted the old
inode, fails every Proton launch until Steam restarts.

An abstract name cannot be unlinked, so a bind on it makes that probe fail and
the X server moves on to the next display. The socket is bound and never
listens: a client that tries the abstract name first gets ECONNREFUSED and
falls back to the path, as it would with nothing bound.
"""
import os
import re
import signal
import socket
import sys

match = re.fullmatch(r":(\d+)(\.\d+)?", os.environ.get("DISPLAY", ""))
if not match:
    sys.exit("x11-display-guard: no local DISPLAY in the environment")

name = "\0/tmp/.X11-unix/X" + match.group(1)
guard = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
try:
    guard.bind(name)
except OSError as err:
    # Already bound: an X server that listens there itself needs no guard.
    print(f"x11-display-guard: {name[1:]} is taken ({err.strerror})")
    sys.exit(0)

signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
while True:
    signal.pause()
