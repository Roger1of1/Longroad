#!/usr/bin/env python3
"""Records the simulator's screen as a movie (2 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md, section 8): `xcrun simctl io <udid>
recordVideo`, from its "Recording started" on, for so many seconds or until this process is told to stop (SIGTERM), then ends it the way it wants to be
ended (SIGINT) and waits until the movie is written. A movie has a picture whenever the screen changed, so it says what forty screenshots cannot: whether
somebody ever stands still for three tenths of a second, and what the moment looks like in which one entry of a timeline takes over from another.

Writes MOVIE and MOVIE.json: when it began and ended by the Mac's clock, which is the simulator's too (seconds since 1970), and whether simctl said when it
began; recording.py finds the rest out from the pictures. Exit 0, or 1 when there is no movie; what simctl said is on stdout.

    record.py UDID MOVIE [--seconds S]
"""
from __future__ import annotations

import argparse
import json
import os
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path

STARTS_WITHIN = 15.0    # seconds until simctl says that it records; after that it is taken to have begun unsaid
WRITES_WITHIN = 120.0   # seconds until the movie is written, after it was told to end
LONGEST = 1800.0        # a recording nobody ends is ended after this


def record(command: list[str], movie: Path, seconds: float, asked: threading.Event, starts_within: float = STARTS_WITHIN,
           writes_within: float = WRITES_WITHIN) -> dict:
    """Runs `command`, which records into `movie`, for so many `seconds` from when it says that it records, or until `asked` is set."""
    made = time.time()
    began, said = threading.Event(), []
    child = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, start_new_session=True)
    started = [0.0]

    def listen() -> None:
        for line in child.stdout:
            if "recording started" in line.lower() and not began.is_set():
                started[0] = time.time()
                began.set()
                print("recording", flush=True)
            said.append(line.rstrip())

    listener = threading.Thread(target=listen, daemon=True)
    listener.start()
    while not began.wait(0.05) and child.poll() is None and not asked.is_set() and time.time() < made + starts_within:
        pass
    told = began.is_set()
    first = started[0] if told else time.time()
    if not told:
        print("recording, as far as one can tell", flush=True)
    while child.poll() is None and not asked.wait(0.05) and time.time() < first + seconds:
        pass
    ended = time.time()
    stopped = child.poll() is None
    if stopped:
        os.killpg(child.pid, signal.SIGINT)
    try:
        child.wait(timeout=writes_within)
    except subprocess.TimeoutExpired:
        os.killpg(child.pid, signal.SIGKILL)
        child.wait()
    listener.join(timeout=5)
    if not listener.is_alive():
        child.stdout.close()
    return {"started": first, "told": told, "ended": ended, "stopped": stopped, "status": child.returncode, "said": said[-5:],
            "bytes": movie.stat().st_size if movie.is_file() else 0}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("udid")
    parser.add_argument("movie", type=Path)
    parser.add_argument("--seconds", type=float, default=LONGEST)
    given = parser.parse_args()
    asked = threading.Event()
    # Said here, also where the shell that started this in the background has its children ignore ^C: simctl ends a movie by nothing else.
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, lambda *_: asked.set())
    command = ["xcrun", "simctl", "io", given.udid, "recordVideo", "--codec", "h264", "--force", str(given.movie)]
    try:
        found = record(command, given.movie, given.seconds, asked)
    except OSError as error:
        print(f"no recording: {error}")
        return 1
    given.movie.with_name(given.movie.name + ".json").write_text(json.dumps(found, indent=1) + "\n")
    print(f"{found['ended'] - found['started']:.1f} s recorded, {found['bytes'] / 1e6:.1f} MB"
          + ("" if found["bytes"] else f": no movie (exit {found['status']}; {' | '.join(found['said'])[:300]})"))
    return 0 if found["bytes"] else 1


if __name__ == "__main__":
    sys.exit(main())
