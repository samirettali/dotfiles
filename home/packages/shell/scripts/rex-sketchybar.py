#!/usr/bin/env python3
"""Push the Rex agents that wait for you into a sketchybar item.

`rex-sketchybar watch HOST...` keeps one `rex do rex-agents.lua --all` open per
host, `local` being this Mac's own server. `rex-sketchybar focus HOST SESSION
WINDOW BLOCK` is what a click on a popup row runs.

A finished agent counts until you have looked at it. The Rex server does not know
that: the app does, and writes it to its preferences, under
`Workspace.programActivitySeen`. Its `receipts` list has the block and the time of
each finished turn you saw. This format is not documented. If it changes, finished
agents stop counting and the log says so; blocked agents do not depend on it.
"""

from __future__ import annotations

import datetime
import json
import os
import plistlib
import queue
import select
import subprocess
import sys
import threading
import time

LOCAL = "local"
AGENTS_LUA = os.path.join(os.path.dirname(os.path.realpath(__file__)), "rex-agents.lua")
PREFERENCES = os.path.expanduser("~/Library/Preferences/com.superlogical.rex.plist")
# The event carries the counts. The rows go through this file, which the item
# reads when its popup opens, so IDs and paths need no encoding.
DETAIL_PATH = os.path.expanduser("~/.cache/sketchybar/rex-agents.json")

ATTENTION = {"blocked": "blocked", "error": "failed"}
# The app writes the receipt of an agent that finishes in front of you within
# 0.1 seconds. Waiting a second keeps that agent out of the bar.
SETTLE_SECONDS = 1
RECONNECT_SECONDS = 5
# rex-agents.lua prints every 30 seconds. After sleep the connection can be dead
# with nothing to say so.
SILENCE_SECONDS = 75
# How long a lost host keeps its last agents before the item calls it unreachable.
GRACE_SECONDS = 30


def log(message: str) -> None:
    print(message, file=sys.stderr, flush=True)


def rex(host: str, *args: str) -> list[str]:
    server = [] if host == LOCAL else ["-S", host]
    return [os.environ["REX"], *server, "--autostart=false", *args]


def parse_time(value: str) -> float:
    return datetime.datetime.fromisoformat(value).timestamp()


class Seen:
    """The finished turns the app has marked as seen."""

    def __init__(self) -> None:
        self.receipts: dict[str, list[float]] = {}
        self.oldest = 0.0
        self.readable = False
        self.load()

    def load(self) -> None:
        try:
            with open(PREFERENCES, "rb") as handle:
                entries = plistlib.load(handle)["Workspace.programActivitySeen"]["receipts"]
            receipts: dict[str, list[float]] = {}
            for entry in entries:
                seen_at = entry["date"].replace(tzinfo=datetime.timezone.utc).timestamp()
                receipts.setdefault(entry["block"], []).append(seen_at)
        except (OSError, KeyError, TypeError, AttributeError, ValueError, plistlib.InvalidFileException) as err:
            log(f"cannot read what Rex marked as seen: {err!r}")
            self.readable = False
            return
        self.receipts = receipts
        self.oldest = min((t for times in receipts.values() for t in times), default=0.0)
        self.readable = True

    def covers(self, block: str, finished_at: float) -> bool:
        # The app keeps the last 1000 receipts, so an older turn has lost its own.
        # Receipts are in milliseconds, the server's times in nanoseconds.
        if not self.readable or finished_at < self.oldest - 0.002:
            return True
        return any(abs(t - finished_at) < 0.002 for t in self.receipts.get(block, ()))


class Host:
    def __init__(self, name: str) -> None:
        self.name = name
        self.agents: list[dict] = []
        self.lost_at: float | None = None


def read_lines(process: subprocess.Popen, lines: queue.Queue) -> None:
    for line in process.stdout:
        lines.put(line)
    lines.put(None)


def read_errors(host: Host, process: subprocess.Popen, errors: list[str]) -> None:
    for line in process.stderr:
        if line.startswith("listening:"):
            continue
        errors.append(line.strip())
        # The reason a connection ended is logged once, by follow().
        if not line.startswith("Error:"):
            log(f"{host.name}: {line.strip()}")


def follow(host: Host, changed: threading.Event) -> None:
    """Keep one connection to a host open, for ever."""
    last_error = None
    while True:
        process = subprocess.Popen(
            rex(host.name, "do", AGENTS_LUA, "--all"),
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        errors: list[str] = []
        threading.Thread(target=read_errors, args=(host, process, errors), daemon=True).start()
        lines: queue.Queue = queue.Queue()
        threading.Thread(target=read_lines, args=(process, lines), daemon=True).start()
        while True:
            try:
                line = lines.get(timeout=SILENCE_SECONDS)
            except queue.Empty:
                errors.append(f"nothing for {SILENCE_SECONDS} seconds")
                break
            if line is None:
                break
            try:
                message = json.loads(line)
            except json.JSONDecodeError:
                continue
            if host.lost_at is not None or last_error is not None:
                log(f"{host.name}: connected")
            last_error = None
            host.lost_at = None
            if "count" in message:
                # Lua encodes an empty list as an object.
                host.agents = list(message["agents"]) if message["count"] else []
                changed.set()
        process.kill()
        process.wait()
        error = errors[-1] if errors else "connection closed"
        if error != last_error:
            log(f"{host.name}: {error}")
            last_error = error
        if host.lost_at is None:
            host.lost_at = time.monotonic()
        changed.set()
        time.sleep(RECONNECT_SECONDS)


def watch_preferences(seen: Seen, changed: threading.Event) -> None:
    """Read the preferences again each time the app writes them."""
    events = select.kqueue()
    flags = select.KQ_NOTE_DELETE | select.KQ_NOTE_RENAME | select.KQ_NOTE_WRITE
    while True:
        try:
            handle = os.open(PREFERENCES, os.O_RDONLY)
        except OSError:
            time.sleep(RECONNECT_SECONDS)
            continue
        try:
            watch = select.kevent(handle, select.KQ_FILTER_VNODE, select.KQ_EV_ADD | select.KQ_EV_CLEAR, flags)
            events.control([watch], 0)
            # Read after the watch is on, so a write in between is not missed.
            seen.load()
            changed.set()
            events.control(None, 1)
        finally:
            os.close(handle)
        # macOS replaces the file on every write: let the new one land.
        time.sleep(0.1)


def pending(hosts: list[Host], seen: Seen) -> tuple[list[dict], float | None]:
    """The rows of the popup, and how long until a lost host becomes unreachable."""
    rows, wait = [], None
    for host in hosts:
        if host.lost_at is not None:
            if host.name == LOCAL:
                # This Mac's server is down, and its agents with it.
                continue
            left = host.lost_at + GRACE_SECONDS - time.monotonic()
            if left <= 0:
                # Worth a row only when agents were there: zero would be a lie.
                if host.agents:
                    rows.append({"status": "unreachable", "host": host.name})
                continue
            wait = left if wait is None else min(wait, left)
        for agent in host.agents:
            status = ATTENTION.get(agent["state"])
            if agent["state"] == "done" and not seen.covers(agent["block"], parse_time(agent["updated_at"])):
                status = "done"
            if status:
                rows.append(
                    {
                        "status": status,
                        "host": host.name,
                        "session": agent["session"],
                        "window": agent["window"],
                        "block": agent["block"],
                        "project": os.path.basename(agent["cwd"].rstrip("/")) or "?",
                    }
                )
    order = ("blocked", "failed", "done", "unreachable")
    rows.sort(key=lambda row: (order.index(row["status"]), row["host"] != LOCAL, row["host"], row.get("project", "")))
    return rows, wait


def publish(rows: list[dict]) -> bool:
    counts = {
        "blocked": sum(row["status"] in ("blocked", "failed") for row in rows),
        "done": sum(row["status"] == "done" for row in rows),
        "unreachable": sum(row["status"] == "unreachable" for row in rows),
    }
    try:
        os.makedirs(os.path.dirname(DETAIL_PATH), exist_ok=True)
        temporary = DETAIL_PATH + ".tmp"
        with open(temporary, "w") as handle:
            json.dump({"agents": rows}, handle)
        # In place before the trigger, so the rows never disagree with the counts.
        os.replace(temporary, DETAIL_PATH)
        subprocess.run(
            ["sketchybar", "--trigger", "rex_agents", *(f"{k}={v}" for k, v in counts.items())],
            capture_output=True,
            timeout=10,
            check=True,
        )
    except (OSError, subprocess.SubprocessError) as err:
        log(f"could not publish: {err}")
        return False
    return True


def watch(names: list[str]) -> None:
    changed = threading.Event()
    seen = Seen()
    hosts = [Host(name) for name in names]
    for host in hosts:
        threading.Thread(target=follow, args=(host, changed), daemon=True).start()
    threading.Thread(target=watch_preferences, args=(seen, changed), daemon=True).start()
    published, wait = None, None
    while True:
        changed.wait(wait)
        time.sleep(SETTLE_SECONDS)
        changed.clear()
        rows, wait = pending(hosts, seen)
        if rows != published:
            if publish(rows):
                published = rows
            else:
                wait = RECONNECT_SECONDS


def focus(host: str, session: str, window: str, block: str) -> None:
    """Open the block's tab in the app, then focus the block in it."""

    def run(*command: str) -> bool:
        result = subprocess.run(command, capture_output=True, text=True, timeout=15)
        if result.returncode != 0:
            log(f"focus: {result.stderr.strip()}")
        return result.returncode == 0

    # An action of the app, which accepts it only with Remote Control on.
    if run(*rex(host, "do", "session.select", f"session_id={session}", f"window_id={window}")):
        run("/usr/bin/open", "-a", "Rex")
    else:
        # The session without the tab is still better than nothing.
        script = f'tell application "Rex" to show (first session whose id ends with "{session}")'
        run("/usr/bin/osascript", "-e", script)
    # The app follows the server for the pane inside a tab, not for the tab.
    run(*rex(host, "focus", block, "-s", session))


def main() -> int:
    match sys.argv[1:]:
        case ["watch", *hosts] if hosts:
            watch(hosts)
        case ["focus", host, session, window, block]:
            focus(host, session, window, block)
        case _:
            log("usage: rex-sketchybar watch HOST... | focus HOST SESSION WINDOW BLOCK")
            return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
