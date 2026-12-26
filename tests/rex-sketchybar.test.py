"""Which agents home/packages/shell/scripts/rex-sketchybar.py counts as waiting."""

import datetime
import importlib.util
import pathlib
import plistlib
import tempfile
import time
import unittest

SCRIPT = pathlib.Path(__file__).parent.parent / "home/packages/shell/scripts/rex-sketchybar.py"
spec = importlib.util.spec_from_file_location("rex_sketchybar", SCRIPT)
watcher = importlib.util.module_from_spec(spec)
spec.loader.exec_module(watcher)


def agent(block, state, updated_at="2026-12-20T10:00:00.123456789Z"):
    return {
        "session": "session:1",
        "window": "window:1",
        "block": block,
        "state": state,
        "updated_at": updated_at,
        "cwd": "/dev/app",
    }


class Pending(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        watcher.PREFERENCES = str(pathlib.Path(self.directory.name) / "rex.plist")
        watcher.log = lambda message: None
        self.write(
            [
                ("block:old", datetime.datetime(2026, 12, 1)),
                ("block:seen", datetime.datetime(2026, 12, 20, 10, 0, 0, 123000)),
            ]
        )

    def write(self, receipts):
        entries = [{"block": block, "date": date, "record": ""} for block, date in receipts]
        with open(watcher.PREFERENCES, "wb") as handle:
            plistlib.dump({"Workspace.programActivitySeen": {"receipts": entries}}, handle, fmt=plistlib.FMT_BINARY)

    def rows(self, *agents, name="vega", lost_for=None):
        host = watcher.Host(name)
        host.agents = list(agents)
        if lost_for is not None:
            host.lost_at = time.monotonic() - lost_for
        rows, _ = watcher.pending([host], watcher.Seen())
        return [(row["status"], row.get("block")) for row in rows]

    def test_blocked_and_failed_come_first_and_running_agents_do_not_count(self):
        rows = self.rows(agent("a", "working"), agent("b", "idle"), agent("c", "done"), agent("d", "error"), agent("e", "blocked"))
        self.assertEqual(rows, [("blocked", "e"), ("failed", "d"), ("done", "c")])

    def test_a_finished_agent_counts_until_it_is_seen(self):
        self.assertEqual(self.rows(agent("block:seen", "done")), [])
        # The same pane finished another turn after the one that was seen.
        self.assertEqual(self.rows(agent("block:seen", "done", "2026-12-20T11:00:00+01:00")), [("done", "block:seen")])

    def test_receipts_are_compared_in_utc(self):
        self.assertEqual(self.rows(agent("block:seen", "done", "2026-12-20T11:00:00.1234+01:00")), [])

    def test_a_turn_older_than_every_receipt_counts_as_seen(self):
        self.assertEqual(self.rows(agent("x", "done", "2026-11-30T01:00:00Z")), [])

    def test_unreadable_preferences_hide_finished_agents_only(self):
        pathlib.Path(watcher.PREFERENCES).write_bytes(b"not a plist")
        self.assertEqual(self.rows(agent("a", "done"), agent("b", "blocked")), [("blocked", "b")])

    def test_a_lost_host_is_unreachable_only_if_it_had_agents(self):
        self.assertEqual(self.rows(agent("a", "blocked"), lost_for=5), [("blocked", "a")])
        self.assertEqual(self.rows(agent("a", "idle"), lost_for=60), [("unreachable", None)])
        self.assertEqual(self.rows(lost_for=60), [])
        self.assertEqual(self.rows(agent("a", "blocked"), name="local", lost_for=5), [])


if __name__ == "__main__":
    unittest.main()
