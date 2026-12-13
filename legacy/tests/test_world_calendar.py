import unittest
from datetime import date, timedelta

from football_manager.core.career import CareerService
from football_manager.core.game_state import GameState
from football_manager.core.world_calendar import WorldCalendar
from football_manager.core.matches import MatchEngine


class WorldCalendarTests(unittest.TestCase):
    def make_state(self):
        return GameState(
            manager_name="Alex", manager_age=24, manager_country="England",
            current_job_id="job_001", current_job_title="Kit Manager",
            current_club="Oldham Athletic", current_date="2026-07-01",
        )

    def test_schedule_is_generated_for_employed_career(self):
        state = self.make_state()
        fixtures = WorldCalendar.ensure_schedule(state)
        self.assertEqual(len(fixtures), 12)
        self.assertEqual(fixtures[0]["date"], "2026-07-05")
        self.assertTrue(all(f.get("played") is False for f in fixtures))

    def test_current_date_triggers_fixture_simulation(self):
        state = self.make_state()
        state.fixtures = [{
            "id": "fixture_test", "date": "2026-07-02", "opponent": "York City",
            "opponent_rating": 60, "home": True, "played": False,
        }]
        outcomes = CareerService.advance_days(state, 1)
        self.assertIn("match", outcomes)
        self.assertTrue(state.fixtures[0]["played"])
        self.assertEqual(state.fixtures[0]["played_date"], "2026-07-02")
        self.assertEqual(state.matches_played, 1)
        self.assertEqual(len(state.matches), 1)
        self.assertEqual(state.fixtures[0]["match_report"]["status"], "played")
        self.assertIn("xg_for", state.fixtures[0]["match_report"])

    def test_advancing_multiple_days_processes_every_fixture_due_in_range(self):
        state = self.make_state()
        state.fixtures = [
            {"id": "fixture_one", "date": "2026-07-02", "opponent": "York City", "home": True, "played": False},
            {"id": "fixture_two", "date": "2026-07-04", "opponent": "FC Schalke 04", "home": False, "played": False},
        ]
        outcomes = CareerService.advance_days(state, 4)
        self.assertEqual(outcomes.count("match"), 2)
        self.assertEqual(state.matches_played, 2)
        played_ids = {item["id"] for item in state.fixtures if item["played"]}
        self.assertEqual(played_ids, {"fixture_one", "fixture_two"})
        self.assertEqual(state.current_date, "2026-07-05")

    def test_completing_a_task_advances_calendar_and_simulates_due_fixture(self):
        state = self.make_state()
        state.current_task = {"id": "task_test", "kind": "kit", "title": "Kit check", "completed": False}
        state.fixtures = [{
            "id": "fixture_on_task_day", "date": "2026-07-02", "opponent": "York City",
            "opponent_rating": 60, "home": True, "played": False,
        }]
        result = CareerService.complete_task(state, 0)
        self.assertEqual(result["status"], "completed")
        self.assertEqual(state.current_date, "2026-07-02")
        self.assertTrue(state.fixtures[0]["played"])
        self.assertEqual(state.matches_played, 1)

    def test_fixture_is_never_simulated_twice(self):
        state = self.make_state()
        state.fixtures = [{
            "id": "fixture_test", "date": "2026-07-02", "opponent": "York City",
            "opponent_rating": 60, "home": True, "played": False,
        }]
        CareerService.advance_days(state, 1)
        first_record = dict(state.fixtures[0])
        CareerService.advance_days(state, 1)
        self.assertEqual(state.matches_played, 1)
        self.assertEqual(state.fixtures[0]["score_for"], first_record["score_for"])

    def test_calendar_entries_include_upcoming_and_played_results(self):
        state = self.make_state()
        state.fixtures = [{
            "id": "fixture_a", "date": "2026-07-05", "opponent": "York City",
            "home": True, "played": False,
        }]
        entries = WorldCalendar.entries(state)
        self.assertIn("FIXTURE", entries["2026-07-05"][0])
        state.fixtures[0].update({"played": True, "result": "2-1"})
        entries = WorldCalendar.entries(state)
        self.assertIn("RESULT", entries["2026-07-05"][0])
        self.assertIn("2-1", entries["2026-07-05"][0])

    def test_no_schedule_for_unemployed_career(self):
        state = GameState(manager_name="Alex", current_date="2026-07-01")
        self.assertEqual(WorldCalendar.ensure_schedule(state), [])

    def test_senior_manager_calendar_fixture_uses_saved_tactic(self):
        state = self.make_state()
        state.current_job_title = "Head Coach"
        state.selected_tactic = "press"
        fixture = {"date": "2026-07-01", "opponent": "York City", "home": True, "played": False}
        result = MatchEngine.simulate_calendar_fixture(state, fixture)
        self.assertEqual(result["status"], "played")
        self.assertEqual(fixture["tactic"], "press")
        self.assertEqual(state.matches[-1]["tactic"], "press")

    def test_legacy_schema_five_saves_migrate(self):
        state = GameState.from_dict({"manager_name": "Alex", "schema_version": 5})
        self.assertEqual(state.schema_version, 11)
        self.assertEqual(state.selected_tactic, "balanced")


if __name__ == "__main__":
    unittest.main()
