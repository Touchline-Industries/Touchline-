import unittest

from football_manager.core.game_state import GameState
from football_manager.core.career import CareerService
from football_manager.core.world_calendar import WorldCalendar
from football_manager.core.youth_academy import YouthAcademyService
from football_manager.core.youth_scouting import YouthScoutingService, MAX_ACADEMY_SIZE


class YouthScoutingTests(unittest.TestCase):
    def make_state(self):
        state = GameState(
            manager_name="Academy Coach", manager_age=29, manager_country="England",
            current_job_id="job_youth", current_job_title="Youth Coach",
            current_club="York City", current_date="2026-07-01",
        )
        YouthAcademyService.ensure(state)
        return state

    def test_commission_report_deducts_budget_and_creates_delayed_assignment(self):
        state = self.make_state()
        before = state.youth_budget
        result = YouthScoutingService.commission_report(state, "local", seed=11)
        self.assertEqual(result["status"], "submitted")
        assignment = state.youth_scout_assignments[-1]
        self.assertEqual(state.youth_budget, before - 450)
        self.assertEqual(assignment["response_day"], state.day + 4)
        self.assertEqual(len(assignment["prospects"]), 3)
        self.assertTrue(all("_true_potential" in p for p in assignment["prospects"]))
        self.assertFalse(YouthScoutingService.prospects(state))

    def test_report_arrives_through_shared_calendar_and_inbox(self):
        state = self.make_state()
        YouthScoutingService.commission_report(state, "national", seed=12)
        marker = WorldCalendar.entries(state)
        self.assertTrue(any("Scouting report" in x for x in marker["2026-07-07"]))
        CareerService.advance_days(state, 6)
        self.assertEqual(state.youth_scout_assignments[-1]["status"], "completed")
        self.assertEqual(len(YouthScoutingService.prospects(state)), 3)
        self.assertTrue(any(m.get("kind") == "youth_scouting" for m in state.inbox))

    def test_region_cost_and_delay_are_different(self):
        local = self.make_state()
        international = self.make_state()
        YouthScoutingService.commission_report(local, "local", seed=15)
        YouthScoutingService.commission_report(international, "international", seed=15)
        self.assertEqual(local.youth_scout_assignments[0]["cost"], 450)
        self.assertEqual(international.youth_scout_assignments[0]["cost"], 1150)
        self.assertEqual(local.youth_scout_assignments[0]["response_day"], 4)
        self.assertEqual(international.youth_scout_assignments[0]["response_day"], 8)

    def test_scouting_cooldown_and_concurrent_assignment_limit(self):
        state = self.make_state()
        self.assertEqual(YouthScoutingService.commission_report(state, "local")["status"], "submitted")
        self.assertEqual(YouthScoutingService.commission_report(state, "national")["status"], "cooldown")
        state.day = 3
        self.assertEqual(YouthScoutingService.commission_report(state, "national")["status"], "submitted")
        state.day = 4
        self.assertEqual(YouthScoutingService.commission_report(state, "international")["status"], "scouts_busy")

    def test_insufficient_budget_and_non_academy_roles_are_rejected(self):
        state = self.make_state()
        state.youth_budget = 100
        self.assertEqual(YouthScoutingService.commission_report(state, "local")["status"], "insufficient_budget")
        state.current_job_title = "Kit Manager"
        self.assertEqual(YouthScoutingService.commission_report(state, "local")["status"], "locked")

    def test_trial_decision_is_delayed_and_creates_full_academy_player_when_accepted(self):
        state = self.make_state()
        YouthScoutingService.commission_report(state, "national", seed=18)
        CareerService.advance_days(state, 6)
        candidate = YouthScoutingService.prospects(state)[0]
        candidate["overall"] = 70
        candidate["scout_confidence"] = 100
        state.reputation = 50
        result = YouthScoutingService.invite_to_trial(state, candidate["id"])
        self.assertEqual(result["status"], "submitted")
        self.assertEqual(candidate["status"], "trial_pending")
        trial = state.youth_trial_invites[-1]
        self.assertEqual(trial["response_day"], state.day + 3)
        self.assertTrue(any("Trial decision" in x for x in WorldCalendar.entries(state)["2026-07-10"]))
        CareerService.advance_days(state, 3)
        self.assertIn(trial["status"], ("accepted", "declined"))
        if trial["status"] == "accepted":
            new_player = next(p for p in state.youth_squad if p.get("id") == candidate.get("signed_player_id"))
            self.assertEqual(new_player["status"], "academy")
            self.assertGreaterEqual(new_player["potential"], new_player["overall"] + 5)
            self.assertTrue(new_player["career_history"])
            self.assertNotIn("_true_potential", candidate)

    def test_player_can_be_passed_over(self):
        state = self.make_state()
        YouthScoutingService.commission_report(state, "local", seed=27)
        CareerService.advance_days(state, 4)
        candidate = YouthScoutingService.prospects(state)[0]
        result = YouthScoutingService.pass_on_prospect(state, candidate["id"])
        self.assertEqual(result["status"], "passed_over")
        self.assertEqual(candidate["status"], "passed_over")
        self.assertEqual(YouthScoutingService.invite_to_trial(state, candidate["id"])["status"], "unavailable")

    def test_academy_registration_limit_prevents_trials(self):
        state = self.make_state()
        YouthScoutingService.commission_report(state, "local", seed=29)
        CareerService.advance_days(state, 4)
        for i in range(MAX_ACADEMY_SIZE - len(state.youth_squad)):
            source = state.youth_squad[0]
            clone = dict(source)
            clone["id"] = f"extra_{i}"
            clone["career_history"] = []
            state.youth_squad.append(clone)
        candidate = YouthScoutingService.prospects(state)[0]
        self.assertEqual(YouthScoutingService.invite_to_trial(state, candidate["id"])["status"], "squad_full")

    def test_scouting_assignments_reports_and_player_history_survive_save_round_trip(self):
        state = self.make_state()
        YouthScoutingService.commission_report(state, "local", seed=32)
        CareerService.advance_days(state, 4)
        candidate = YouthScoutingService.prospects(state)[0]
        YouthScoutingService.invite_to_trial(state, candidate["id"])
        loaded = GameState.from_dict(state.to_dict())
        self.assertEqual(loaded.schema_version, 11)
        self.assertEqual(len(loaded.youth_scout_reports), 1)
        self.assertEqual(len(loaded.youth_trial_invites), 1)
        self.assertIn("career_history", loaded.youth_squad[0])

    def test_player_history_records_training_and_matches(self):
        state = self.make_state()
        player = state.youth_squad[0]
        YouthAcademyService.conduct_training(state, seed=4)
        self.assertTrue(any(x.get("kind") == "training" for x in player["career_history"]))
        from football_manager.core.youth_competition import YouthCompetitionService
        YouthCompetitionService.ensure_schedule(state)
        first_fixture = min(state.youth_fixtures, key=lambda f: f["date"])
        state.current_date = first_fixture["date"]
        state.day = 4
        YouthCompetitionService.process_current_day(state)
        selected_ids = set(state.youth_team_sheet.get("starters", []))
        selected = next(p for p in state.youth_squad if p["id"] in selected_ids)
        self.assertTrue(any(x.get("kind") == "youth_match" for x in selected["career_history"]))


if __name__ == "__main__":
    unittest.main()
