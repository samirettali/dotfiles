"""What home/packages/shell/scripts/ai-usage.py publishes and keeps."""

import importlib.util
import json
import pathlib
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).parent.parent / "home/packages/shell/scripts/ai-usage.py"
spec = importlib.util.spec_from_file_location("ai_usage", SCRIPT)
usage = importlib.util.module_from_spec(spec)
spec.loader.exec_module(usage)

NOW = 1_800_000_000
DAY = 86400


def payload(answered_at, percent=40):
    return {
        "prompt_cache": {"ttl": "1h", "expires_at": answered_at + 3600},
        "rate_limits": {"seven_day": {"used_percentage": percent, "resets_at": NOW + DAY}},
    }


def message(at, percent, account="main", agent="claude", plan="max_20x", resets=(), read_at=0):
    return {
        "agent": agent,
        "account": account,
        "plan": plan,
        "at": at,
        "windows": [usage.window(7 * DAY, percent, NOW + DAY)],
        "resets": list(resets),
        "resets_read_at": read_at,
    }


class Claude(unittest.TestCase):
    state = {"oauthAccount": {"accountUuid": "main"}}

    def test_time_is_the_responses(self):
        self.assertEqual(usage.claude_message(payload(NOW - 20), self.state, NOW)["at"], NOW - 20)

    def test_email_and_plan(self):
        def published(**fields):
            oauth = {"accountUuid": "main", "emailAddress": "me@example.com", **fields}
            sent = usage.claude_message(payload(NOW), {"oauthAccount": oauth}, NOW)
            return sent["email"], sent["plan"]

        max_plan = {"organizationType": "claude_max", "organizationRateLimitTier": "default_claude_max_5x"}
        self.assertEqual(published(**max_plan), ("me@example.com", "max_5x"))
        self.assertEqual(published(organizationType="claude_pro")[1], "pro")

    def test_an_idle_session_publishes_nothing(self):
        self.assertIsNone(usage.claude_message(payload(NOW - 301), self.state, NOW))

    def test_a_subagents_response_counts(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        usage.SESSIONS_DIR = directory.name

        def run(api_ms):
            return usage.api_time_grew({"session_id": "s", "cost": {"total_api_duration_ms": api_ms}}, NOW)

        self.assertEqual([run(100), run(100), run(250), run(250), run(0)], [False, False, True, False, False])
        self.assertEqual(usage.claude_message(payload(NOW - 900), self.state, NOW, answered=True)["at"], NOW)

    def test_no_response_yet(self):
        self.assertIsNone(usage.claude_message({"rate_limits": payload(NOW)["rate_limits"]}, self.state, NOW))

    def test_resets(self):
        def grant(**fields):
            return {"resets_left": 1, "paused": False, "label": "", "ends_at": "2027-03-09T07:59:00+00:00", **fields}

        state = {
            **self.state,
            "cachedUsageUtilization": {
                "accountUuid": "main",
                "fetchedAtMs": NOW * 1000,
                "utilization": {
                    "cedar_ember": {
                        "grants": [
                            grant(clears=["five_hour", "seven_day"]),
                            grant(clears=["five_hour"], label="New model launch: one Fable reset for Max"),
                            grant(clears=["seven_day"], resets_left=0),
                        ]
                    }
                },
            },
        }
        resets, read_at = usage.claude_resets(state, "main")
        self.assertEqual([r["name"] for r in resets], ["Full", "Fable"])
        self.assertEqual(read_at, NOW)
        self.assertEqual(usage.claude_resets(state, "other"), ([], 0))


class Polled(unittest.TestCase):
    def test_codex_unused_window_has_no_reset(self):
        result = {
            "accountId": "a",
            "rateLimits": {"primary": {"usedPercent": 0, "windowDurationMins": 43200, "resetsAt": NOW + 30 * DAY}},
        }
        self.assertEqual(
            usage.codex_message(result, {}, NOW)["windows"],
            [{"seconds": 30 * DAY, "percent": 0, "resets_at": None}],
        )

    def test_agy_groups(self):
        data = {
            "groups": [
                {
                    "name": "Gemini Models",
                    "buckets": [
                        {"window": "weekly", "remaining_fraction": 0.875, "reset_time": "2026-12-30T16:46:30Z"},
                        {"window": "5h"},
                    ],
                }
            ]
        }
        (only,) = usage.agy_messages(data, "me@example.com", NOW)
        self.assertEqual((only["group"], only["email"]), ("Gemini", "me@example.com"))
        self.assertEqual([w["percent"] for w in only["windows"]], [100, 12.5])


class Kept(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path = str(pathlib.Path(directory.name) / "usage.json")
        usage.subprocess = type("quiet", (), {"run": staticmethod(lambda *a, **k: None), "TimeoutExpired": TimeoutError})
        self.store = usage.Store(self.path)

    def sections(self):
        self.store.save(NOW)
        return json.loads(pathlib.Path(self.path).read_text())["sections"]

    def test_the_newest_response_wins(self):
        self.store.apply(message(NOW - 10, 60))
        self.store.apply(message(NOW - 60, 40))
        self.assertEqual(self.sections()[0]["windows"][0]["percent"], 60)
        self.store.apply(message(NOW, 5))
        self.assertEqual(self.sections()[0]["windows"][0]["percent"], 5)

    def test_the_most_expensive_plan_comes_first(self):
        self.store.apply(message(NOW, 0, account="a", agent="codex", plan="free"))
        self.store.apply(message(NOW, 0, account="b", agent="codex", plan="prolite"))
        self.store.apply(message(NOW, 0, account="c", plan=None))
        self.store.apply(message(NOW, 0, account="d", plan="max_5x"))
        self.store.apply(message(NOW, 0, account="e", plan="max_20x"))
        self.assertEqual([s["account"] for s in self.sections()], ["e", "d", "c", "b", "a"])

    def test_resets_have_their_own_time(self):
        reset = {"name": "Full", "left": 1, "expires_at": NOW + DAY}
        self.store.apply(message(NOW - 60, 40, resets=[reset], read_at=NOW - 60))
        self.store.apply(message(NOW, 60, read_at=NOW - 500))
        (only,) = self.sections()
        self.assertEqual((only["windows"][0]["percent"], only["resets"]), (60, [reset]))

    def test_survives_a_restart(self):
        self.store.apply(message(NOW, 60))
        self.sections()
        self.assertEqual(len(usage.Store(self.path).sections), 1)


if __name__ == "__main__":
    unittest.main()
