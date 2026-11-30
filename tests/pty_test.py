"""Cmd-P / Cmd-Shift-P through a real terminal.

Starts Neovim's TUI in a pseudo-terminal, types the CSI-u escape sequences
that iTerm2 is configured to send for Cmd-P and Cmd-Shift-P (see README), and
checks that the <D-p> and <D-S-p>/<D-P> mappings fire. This covers the Neovim
half of the shortcut; the iTerm2 key mapping itself needs a manual check.

Run it through tests/run.sh, which sets up throwaway XDG directories.
Standard library only.
"""

import fcntl
import os
import pty
import select
import signal
import struct
import sys
import tempfile
import termios
import time

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

CASES = [
    ("Cmd-P", b"\x1b[112;9u", "aaron.quickopen"),
    ("Cmd-Shift-P", b"\x1b[112;10u", "aaron.palette"),
]


def drain(fd, seconds):
    """Read (and discard) terminal output for a while so Neovim never blocks."""
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        ready, _, _ = select.select([fd], [], [], 0.05)
        if ready:
            try:
                if not os.read(fd, 65536):
                    return
            except OSError:
                return


def fires(sequence, module, marker):
    stub = f"lua require('{module}').open = function() vim.fn.writefile({{'fired'}}, '{marker}') end"
    pid, fd = pty.fork()
    if pid == 0:
        env = dict(os.environ, TERM="xterm-256color")
        os.execvpe("nvim", ["nvim", "-u", os.path.join(REPO, "init.lua"), "-c", stub], env)
    try:
        fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 100, 0, 0))
        drain(fd, 3.0)  # startup; terminal queries go unanswered and time out
        os.write(fd, sequence)
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline and not os.path.exists(marker):
            drain(fd, 0.1)
        return os.path.exists(marker)
    finally:
        try:
            os.write(fd, b"\x1b\x1b:qa!\r")
            drain(fd, 1.0)
        except OSError:
            pass
        try:
            os.kill(pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        os.waitpid(pid, 0)
        os.close(fd)


def main():
    failures = 0
    with tempfile.TemporaryDirectory() as tmp:
        for name, sequence, module in CASES:
            marker = os.path.join(tmp, module)
            if fires(sequence, module, marker):
                print(f"ok    {name}: {sequence!r} reached the mapping")
            else:
                failures += 1
                print(f"FAIL  {name}: {sequence!r} did not reach the mapping")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
