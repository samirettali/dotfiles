#!/usr/bin/env python3
"""Usage limits of Claude Code, Codex and Antigravity, from every machine.

`ai-usage claude` is Claude Code's statusLine command. Claude Code hands it the
limits of its last API response, and it publishes them.
`ai-usage codex` publishes the limits of the Codex account of this machine, for
a machine whose account differs from the Mac's.
`ai-usage watch` runs on the Mac. It follows what the machines publish, asks
Codex and Antigravity for the Mac's own accounts, and hands it all to Sketchybar.

Machines publish to an ntfy topic that only the tailnet reaches.
"""

from __future__ import annotations

import datetime
import json
import os
import re
import select
import socket
import subprocess
import sys
import tempfile
import threading
import time
import urllib.request

TOPIC_URL = "https://ntfy.samirettali.com/ai-usage"
PAGES = {
    "claude": "https://claude.ai/settings/usage",
    "codex": "https://chatgpt.com/codex/settings/usage",
    "agy": "https://antigravity.google/g1-activity",
}
# Cheapest first. The most expensive account of an agent comes first in the bar.
PLANS = {
    "claude": ["free", "pro", "max_5x", "max_20x"],
    "codex": ["free", "go", "plus", "prolite", "pro", "promax"],
}

HOME = os.path.expanduser("~")
CLAUDE_STATE = os.path.join(os.environ.get("CLAUDE_CONFIG_DIR", HOME), ".claude.json")
SENT_DIR = os.path.join(HOME, ".cache/ai-usage")
SESSIONS_DIR = os.path.join(SENT_DIR, "sessions")
STORE = os.path.join(HOME, ".cache/sketchybar/ai-usage.json")

CLAUDE_WINDOWS = {"five_hour": 5 * 3600, "seven_day": 7 * 86400}
CACHE_TTL = {"5m": 300, "1h": 3600}
# An idle session runs the statusLine again with the limits it last saw.
MAX_AGE = 300
POLL_SECONDS = 300
# ntfy sends a keepalive every 45 seconds.
STREAM_TIMEOUT = 100
RECONNECT_SECONDS = 5
FORGET_SECONDS = 30 * 86400


def log(message: str) -> None:
    print(message, file=sys.stderr, flush=True)


def read_json(path: str) -> dict:
    try:
        with open(path) as handle:
            document = json.load(handle)
    except (OSError, ValueError):
        return {}
    return document if isinstance(document, dict) else {}


def write_json(path: str, document: object) -> None:
    directory = os.path.dirname(path)
    os.makedirs(directory, exist_ok=True)
    fd, temp = tempfile.mkstemp(dir=directory, prefix=".ai-usage.")
    with os.fdopen(fd, "w") as handle:
        json.dump(document, handle, separators=(",", ":"))
    os.replace(temp, path)


def epoch(value: object) -> int | None:
    if isinstance(value, (int, float)):
        return int(value)
    if isinstance(value, str):
        try:
            return int(datetime.datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp())
        except ValueError:
            return None
    return None


def window(seconds: int, percent: float, resets_at: object) -> dict:
    at = epoch(resets_at)
    # Codex moves a reset by a second between two answers.
    return {"seconds": seconds, "percent": percent, "resets_at": at and round(at / 60) * 60}


# Claude


def claude_plan(oauth: dict) -> str:
    # The tier tells the two Max plans apart: "default_claude_max_20x".
    tier = re.search(r"max_\d+x", oauth.get("organizationRateLimitTier") or "")
    return tier.group() if tier else (oauth.get("organizationType") or "").removeprefix("claude_")


def claude_resets(state: dict, account: str) -> tuple[list[dict], int]:
    """The resets in Claude Code's copy of its usage endpoint's last answer.

    Claude Code rewrites the copy when it asks the endpoint, as `/usage` does.
    `cedar_ember` is the endpoint's own name for them.
    """
    cached = state.get("cachedUsageUtilization") or {}
    if cached.get("accountUuid") != account:
        return [], 0
    grants = ((cached.get("utilization") or {}).get("cedar_ember") or {}).get("grants") or []
    resets = []
    for grant in grants:
        if not grant.get("resets_left") or grant.get("paused"):
            continue
        name = "Full"
        if "seven_day" not in (grant.get("clears") or []):
            # "New model launch: one Fable reset for Max, ..."
            match = re.search(r"(\w+) reset\b", grant.get("label") or "")
            name = match.group(1) if match else "Partial"
        resets.append({"name": name, "left": grant["resets_left"], "expires_at": epoch(grant.get("ends_at"))})
    return resets, int((cached.get("fetchedAtMs") or 0) / 1000)


def api_time_grew(payload: dict, now: float) -> bool:
    """Whether a response came since this session's previous statusLine run.

    The session's total API time grows with every response, a subagent's too.
    """
    session = payload.get("session_id")
    total = (payload.get("cost") or {}).get("total_api_duration_ms")
    if not session or total is None:
        return False
    path = os.path.join(SESSIONS_DIR, f"{session}.json")
    previous = read_json(path).get("api_ms")
    if previous == total:
        return False
    write_json(path, {"api_ms": total})
    if previous is None:
        for entry in os.scandir(SESSIONS_DIR):
            if now - entry.stat().st_mtime > FORGET_SECONDS:
                os.unlink(entry.path)
        return False
    return total > previous


def claude_message(payload: dict, state: dict, now: float, answered: bool = False) -> dict | None:
    """What to publish for one statusLine run, or None when it says nothing new.

    The payload has no time for its limits. `answered` says that a response
    just came. Otherwise the prompt cache expires one TTL after the main
    conversation's last response, so the difference is when that came.
    """
    cache = payload.get("prompt_cache") or {}
    ttl = CACHE_TTL.get(cache.get("ttl"))
    oauth = state.get("oauthAccount") or {}
    account = oauth.get("accountUuid")
    at = cache["expires_at"] - ttl if ttl and cache.get("expires_at") else 0
    if answered:
        at = int(now)
    if not account or now - at > MAX_AGE:
        return None
    limits = payload.get("rate_limits") or {}
    windows = [
        window(seconds, limits[key].get("used_percentage") or 0, limits[key].get("resets_at"))
        for key, seconds in CLAUDE_WINDOWS.items()
        if isinstance(limits.get(key), dict)
    ]
    if not windows:
        return None
    resets, resets_read_at = claude_resets(state, account)
    return {
        "agent": "claude",
        "account": account,
        "email": oauth.get("emailAddress"),
        "plan": claude_plan(oauth),
        "at": at,
        "windows": windows,
        "resets": resets,
        "resets_read_at": resets_read_at,
    }


# Codex


def codex_limits() -> tuple[dict, dict]:
    """Ask the Codex CLI, which also refreshes its own token, for the limits and the account."""
    requests = [
        {"id": 1, "method": "initialize", "params": {"clientInfo": {"name": "ai-usage", "title": "ai-usage", "version": "1.0.0"}}},
        {"method": "initialized", "params": {}},
        {"id": 2, "method": "account/rateLimits/read", "params": {}},
        {"id": 3, "method": "account/read", "params": {}},
    ]
    process = subprocess.Popen(
        ["codex", "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL
    )
    try:
        process.stdin.write("".join(json.dumps({"jsonrpc": "2.0", **r}) + "\n" for r in requests).encode())
        process.stdin.flush()
        deadline = time.monotonic() + 20
        buffer = b""
        results = {}
        # The server never closes its stdout, so wait only until the deadline.
        while (remaining := deadline - time.monotonic()) > 0:
            if not select.select([process.stdout], [], [], remaining)[0]:
                break
            chunk = os.read(process.stdout.fileno(), 65536)
            if not chunk:
                break
            buffer += chunk
            *lines, buffer = buffer.split(b"\n")
            for line in lines:
                message = json.loads(line)
                if message.get("id") in (2, 3):
                    if "result" not in message:
                        raise ValueError(f"codex: {message.get('error')}")
                    results[message["id"]] = message["result"]
            if len(results) == 2:
                return results[2], results[3].get("account") or {}
        raise ValueError("codex app-server did not answer")
    finally:
        process.kill()
        process.wait()


def codex_message(result: dict, account: dict, now: float) -> dict:
    limits = result.get("rateLimits") or {}
    windows = []
    for key in ("primary", "secondary"):
        limit = limits.get(key)
        if limit:
            percent = limit.get("usedPercent") or 0
            # An unused window has not started: its reset moves with the clock.
            resets_at = limit.get("resetsAt") if percent else None
            windows.append(window((limit.get("windowDurationMins") or 0) * 60, percent, resets_at))
    credits = (result.get("rateLimitResetCredits") or {}).get("credits") or []
    return {
        "agent": "codex",
        "account": result.get("accountId") or "unknown",
        "email": account.get("email"),
        "plan": account.get("planType"),
        "at": int(now),
        "windows": sorted(windows, key=lambda w: w["seconds"]),
        "resets": [
            {"name": "Full", "left": 1, "expires_at": epoch(credit.get("expiresAt"))}
            for credit in credits
            if credit.get("status") == "available"
        ],
        "resets_read_at": int(now),
    }


# Antigravity


def agy_limits() -> tuple[dict, str | None]:
    """Ask the CLI. The endpoint behind it answers only to the CLI's own name."""
    with tempfile.TemporaryDirectory() as directory:
        path = os.path.join(directory, "agy.log")
        raw = subprocess.run(
            ["agy", "--log-file", path, "-p", "/usage", "--output-format", "json"],
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            timeout=40,
            check=True,
        )
        # Only the log names the account.
        try:
            with open(path, errors="replace") as handle:
                email = re.search(r"applyAuthResult: email=([^\s,]+@[^\s,]+)", handle.read())
        except OSError:
            email = None
    return json.loads(raw.stdout)["command"]["data"], email and email.group(1)


def agy_messages(data: dict, email: str | None, now: float) -> list[dict]:
    """One message per group of models, because each has its own limits."""
    messages = []
    for group in data.get("groups") or []:
        name = re.sub(r"\s+models$", "", group.get("name") or "", flags=re.IGNORECASE)
        windows = []
        for bucket in group.get("buckets") or []:
            seconds = {"5h": 5 * 3600, "weekly": 7 * 86400}.get(bucket.get("window"))
            if seconds:
                # The CLI leaves out a fraction of zero, a window all used.
                percent = round((1 - (bucket.get("remaining_fraction") or 0)) * 100, 2)
                windows.append(window(seconds, percent, bucket.get("reset_time") if percent else None))
        if name and windows:
            messages.append(
                {
                    "agent": "agy",
                    "account": "local",
                    "email": email,
                    "group": name,
                    "at": int(now),
                    "windows": sorted(windows, key=lambda w: w["seconds"]),
                    "resets": [],
                    "resets_read_at": int(now),
                }
            )
    return messages


# Publishing


def publish(message: dict) -> None:
    """Send a message unless this machine already sent the same limits."""
    path = os.path.join(SENT_DIR, f"{message['agent']}.json")
    sent = read_json(path)

    def content(m: dict) -> dict:
        return {k: v for k, v in m.items() if k not in ("at", "resets_read_at", "host")}

    if content(sent) == content(message):
        return
    if sent.get("account") == message["account"] and sent.get("at", 0) > message["at"]:
        return
    message = {**message, "host": socket.gethostname().split(".")[0]}
    request = urllib.request.Request(TOPIC_URL, data=json.dumps(message).encode(), method="POST")
    with urllib.request.urlopen(request, timeout=5):
        pass
    write_json(path, message)


# The Mac


class Store:
    """The newest limits of every account, on disk for Sketchybar."""

    def __init__(self, path: str = STORE) -> None:
        self.path = path
        self.lock = threading.Lock()
        sections = read_json(path).get("sections")
        self.sections = {self.key(s): s for s in sections} if isinstance(sections, list) else {}

    @staticmethod
    def key(message: dict) -> tuple:
        return message["agent"], message["account"], message.get("group") or ""

    def apply(self, message: dict) -> None:
        key = self.key(message)
        with self.lock:
            section = dict(self.sections.get(key) or {"at": 0, "resets_read_at": 0, "windows": [], "resets": []})
            newer = message["at"] > section["at"]
            if newer:
                section.update({k: v for k, v in message.items() if k not in ("resets", "resets_read_at")})
            # Claude's resets are read apart from its windows.
            if message["resets_read_at"] >= section["resets_read_at"]:
                section.update(resets=message["resets"], resets_read_at=message["resets_read_at"])
            if "agent" in section:
                section["url"] = PAGES[section["agent"]]
                self.sections[key] = section

    def save(self, now: float) -> None:
        """Order the accounts, the most expensive plan first, then write and notify."""

        def order(section: dict) -> tuple:
            plans = PLANS.get(section["agent"], [])
            plan = section.get("plan")
            cost = plans.index(plan) if plan in plans else -1
            return list(PAGES).index(section["agent"]), -cost, section["account"]

        with self.lock:
            for key, section in list(self.sections.items()):
                if now - section["at"] > FORGET_SECONDS:
                    del self.sections[key]
            write_json(self.path, {"sections": sorted(self.sections.values(), key=order)})
        try:
            subprocess.run(["sketchybar", "--trigger", "ai_usage"], capture_output=True, timeout=10)
        except (OSError, subprocess.TimeoutExpired) as error:
            log(f"sketchybar trigger failed: {error}")

    def polled(self, agent: str, messages: list[dict]) -> None:
        """Replace what this Mac's own login to an agent showed."""
        keys = {self.key(m) for m in messages}
        with self.lock:
            for key, section in list(self.sections.items()):
                if section["agent"] == agent and section.get("polled"):
                    if key not in keys and agent == "agy":
                        del self.sections[key]
                    else:
                        section["polled"] = False
        for message in messages:
            self.apply({**message, "polled": True})


def follow(store: Store) -> None:
    """Hold the topic's stream open, for ever."""
    while True:
        try:
            # ntfy replays the messages it kept, and the store drops the old ones.
            with urllib.request.urlopen(f"{TOPIC_URL}/json?since=all", timeout=STREAM_TIMEOUT) as stream:
                for line in stream:
                    event = json.loads(line)
                    if event.get("event") != "message":
                        continue
                    try:
                        store.apply(json.loads(event["message"]))
                    except (ValueError, KeyError, TypeError) as error:
                        log(f"skipped a message: {error!r}")
                        continue
                    store.save(time.time())
            log("the ntfy stream closed")
        except (OSError, ValueError) as error:
            log(f"ntfy unavailable: {error!r}")
        time.sleep(RECONNECT_SECONDS)


def poll(store: Store) -> None:
    for agent, read in (
        ("codex", lambda now: [codex_message(*codex_limits(), now)]),
        ("agy", lambda now: agy_messages(*agy_limits(), now)),
    ):
        try:
            messages = read(time.time())
            if not messages:
                raise ValueError("no limits in the answer")
            store.polled(agent, messages)
        except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError) as error:
            log(f"{agent}: {error!r}")
    store.save(time.time())


def watch() -> None:
    store = Store()
    threading.Thread(target=follow, args=(store,), daemon=True).start()
    while True:
        poll(store)
        # The wall clock runs through sleep, so a wake polls at once.
        next_poll = time.time() + POLL_SECONDS
        while time.time() < next_poll:
            time.sleep(10)


def main() -> int:
    command = sys.argv[1] if len(sys.argv) == 2 else ""
    if command == "claude":
        try:
            payload, now = json.load(sys.stdin), time.time()
            message = claude_message(payload, read_json(CLAUDE_STATE), now, api_time_grew(payload, now))
            if message:
                publish(message)
        except (OSError, ValueError, AttributeError, TypeError) as error:
            # Claude Code shows nothing of this, and the next run tries again.
            log(f"claude: {error!r}")
    elif command == "codex":
        publish(codex_message(*codex_limits(), time.time()))
    elif command == "watch":
        watch()
    else:
        print("usage: ai-usage claude|codex|watch", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
