import unittest
from datetime import date, timedelta

from football_manager.core.career import CareerService
from football_manager.core.game_state import GameState
from football_manager.core.save_manager import SaveManager
from football_manager.core.world_calendar import WorldCalendar
from football_manager.core.youth_academy import YouthAcademyService
from football_manager.core.youth_pathways import PATHWAYS, YouthPathwayService


class YouthPathwayTests(unittest.TestCase):
    def make_state(self):
        state = GameState(
            manager_name="Academy Coach", manager_age=30, manager_country="England",
            current_job_id="job_youth", current_job_title="Youth Coach",
            current_club="York City", current_date="2026-07-01",
        )
        YouthAcademyService.ensure(state)
        player = state.youth_squad[0]
        player.update(age=17, overall=90, potential=95, morale=100, youth_match_form=4)
        return state, player

    def test_pathway_catalog_and_assignment_are_persistent(self):
        state, player = self.make_state()
        result = YouthPathwayService.set_pathway(state, player["id"], "first_team_bridge")
        self.assertEqual(result["status"], "updated")
        summary = YouthPathwayService.summary(state, player["id"])
        self.assertEqual(summary["pathway"], "first_team_bridge")
        self.assertEqual(summary["label"], PATHWAYS["first_team_bridge"]["label"])
        loaded = GameState.from_dict(state.to_dict())
        self.assertEqual(loaded.youth_squad[0]["development_pathway"], "first_team_bridge")
        self.assertEqual(loaded.schema_version, 11)

    def test_first_team_training_request_is_delayed_and_starts_five_day_block(self):
        state, player = self.make_state()
        result = YouthPathwayService.request_first_team_invite(state, player["id"])
        self.assertEqual(result["status"], "submitted")
        self.assertEqual(YouthPathwayService.request_first_team_invite(state, player["id"])["status"], "pending")
        markers = WorldCalendar.entries(state)
        self.assertTrue(any("SENIOR TRAINING DECISION" in x for x in markers["2026-07-03"]))
        CareerService.advance_days(state, 2)
        invite = state.youth_training_invites[-1]
        self.assertEqual(invite["status"], "accepted")
        self.assertTrue(player["first_team_training_active"])
        self.assertEqual(player["first_team_training_until_day"], 7)
        xp_before = player["development_xp"]
        CareerService.advance_days(state, 5)
        self.assertGreater(player["development_xp"], xp_before)
        CareerService.advance_days(state, 1)
        self.assertFalse(player["first_team_training_active"])
        self.assertTrue(any(mail.get("kind") == "academy_pathway" for mail in state.inbox))
        self.assertTrue(any(event.get("title") == "First-team training block completed"
                            for event in player.get("career_history", [])))

    def test_first_team_invite_rejects_underage_and_blocks_parallel_loan(self):
        state, player = self.make_state()
        player["age"] = 15
        self.assertEqual(YouthPathwayService.request_first_team_invite(state, player["id"])["status"], "too_young")
        player["age"] = 17
        self.assertEqual(YouthPathwayService.request_first_team_invite(state, player["id"])["status"], "submitted")
        self.assertEqual(YouthPathwayService.request_loan(state, player["id"])["status"], "training_pending")

    def test_loan_runs_weekly_reports_and_returns_player_to_academy(self):
        state, player = self.make_state()
        result = YouthPathwayService.request_loan(state, player["id"], 28)
        self.assertEqual(result["status"], "submitted")
        loan = state.youth_loans[-1]
        markers = WorldCalendar.entries(state)
        self.assertTrue(any("LOAN DECISION" in x for x in markers["2026-07-04"]))
        CareerService.advance_days(state, 3)
        self.assertEqual(loan["status"], "active")
        self.assertEqual(player["status"], "loaned")
        self.assertEqual(loan["end_day"], 31)
        CareerService.advance_days(state, 28)
        self.assertEqual(loan["status"], "completed")
        self.assertEqual(player["status"], "academy")
        self.assertEqual(player["completed_loans"], 1)
        self.assertGreaterEqual(len(loan["reports"]), 3)
        self.assertTrue(any(mail.get("subject", "").startswith("Loan report:") for mail in state.inbox))
        self.assertTrue(any(event.get("kind") == "loan_return" for event in player.get("career_history", [])))

    def test_loan_rejects_underage_and_prevents_duplicate_active_loans(self):
        state, player = self.make_state()
        player["age"] = 15
        self.assertEqual(YouthPathwayService.request_loan(state, player["id"])["status"], "too_young")
        player["age"] = 17
        self.assertEqual(YouthPathwayService.request_loan(state, player["id"])["status"], "submitted")
        self.assertEqual(YouthPathwayService.request_loan(state, player["id"])["status"], "already_loaned")

    def test_contract_offer_acceptance_creates_term_and_weekly_payroll(self):
        state, player = self.make_state()
        result = YouthPathwayService.offer_contract(state, player["id"], "scholarship", 180)
        self.assertEqual(result["status"], "submitted")
        offer = state.youth_contract_offers[-1]
        markers = WorldCalendar.entries(state)
        self.assertTrue(any("CONTRACT DECISION" in x for x in markers["2026-07-04"]))
        CareerService.advance_days(state, 3)
        self.assertEqual(offer["status"], "accepted")
        contract = player["contract"]
        self.assertEqual(contract["status"], "active")
        budget_after_signing = state.youth_budget
        CareerService.advance_days(state, 7)
        self.assertEqual(contract["wage_last_paid_day"], 10)
        self.assertLess(state.youth_budget, budget_after_signing)

    def test_active_contract_expiry_is_added_to_main_calendar(self):
        state, player = self.make_state()
        self.assertEqual(YouthPathwayService.offer_contract(state, player["id"], "scholarship", 90)["status"], "submitted")
        CareerService.advance_days(state, 3)
        contract = player["contract"]
        markers = WorldCalendar.entries(state)
        expiry = (date.fromisoformat(state.current_date)
                  + timedelta(days=contract["end_day"]-state.day)).isoformat()
        self.assertTrue(any("Contract expiry" in x for x in markers[expiry]))

    def test_contract_requires_age_and_sufficient_budget(self):
        state, player = self.make_state()
        player["age"] = 15
        self.assertEqual(YouthPathwayService.offer_contract(state, player["id"])["status"], "too_young")
        player["age"] = 17
        state.youth_budget = 0
        self.assertEqual(YouthPathwayService.offer_contract(state, player["id"])["status"], "insufficient_budget")

    def test_loaned_or_promoted_players_cannot_receive_new_academy_actions(self):
        state, player = self.make_state()
        player["status"] = "loaned"
        self.assertEqual(YouthPathwayService.request_loan(state, player["id"])["status"], "unavailable")
        self.assertEqual(YouthPathwayService.request_first_team_invite(state, player["id"])["status"], "unavailable")
        self.assertEqual(YouthPathwayService.offer_contract(state, player["id"])["status"], "unavailable")

    def test_specialist_pathway_tracks_role_attribute_progress(self):
        state, player = self.make_state()
        player["attributes"]["passing"] = 70
        player["attributes"]["first_touch"] = 68
        player["attributes"]["dribbling"] = 65
        YouthPathwayService.set_pathway(state, player["id"], "specialist", "technical")
        YouthPathwayService.refresh_pathways(state)
        summary = YouthPathwayService.summary(state, player["id"])
        self.assertEqual(summary["stage"], "milestone_reached")
        self.assertEqual(summary["progress"], 100)

    def test_pathway_requests_and_contracts_survive_save_round_trip(self):
        state, player = self.make_state()
        YouthPathwayService.set_pathway(state, player["id"], "loan_development")
        YouthPathwayService.request_loan(state, player["id"], 56)
        YouthPathwayService.offer_contract(state, state.youth_squad[1]["id"], "scholarship", 90)
        loaded = GameState.from_dict(state.to_dict())
        self.assertEqual(len(loaded.youth_loans), 1)
        self.assertEqual(len(loaded.youth_contract_offers), 1)
        self.assertEqual(loaded.youth_squad[0]["development_pathway"], "loan_development")
        self.assertEqual(loaded.schema_version, 11)

    def test_zero_academy_budget_is_not_reset_when_services_reinitialize(self):
        state, _ = self.make_state()
        state.youth_budget = 0
        YouthAcademyService.ensure(state)
        YouthPathwayService.ensure(state)
        self.assertEqual(state.youth_budget, 0)

    def test_loan_return_appears_on_main_calendar(self):
        state, player = self.make_state()
        self.assertEqual(YouthPathwayService.request_loan(state, player["id"], 28)["status"], "submitted")
        CareerService.advance_days(state, 3)
        markers = WorldCalendar.entries(state)
        loan = state.youth_loans[-1]
        return_date = (date.fromisoformat(state.current_date)
                       + timedelta(days=loan["end_day"]-state.day)).isoformat()
        self.assertTrue(any("Loan return" in item for item in markers[return_date]))

    def test_non_academy_staff_cannot_submit_pathway_actions(self):
        state, player = self.make_state()
        state.current_job_title = "First-Team Coach"
        self.assertEqual(YouthPathwayService.set_pathway(state, player["id"], "specialist")["status"], "locked")
        self.assertEqual(YouthPathwayService.request_first_team_invite(state, player["id"])["status"], "locked")
        self.assertEqual(YouthPathwayService.request_loan(state, player["id"])["status"], "locked")
        self.assertEqual(YouthPathwayService.offer_contract(state, player["id"])["status"], "locked")

    def test_legacy_schema_nine_save_migrates_pathway_fields(self):
        loaded = GameState.from_dict({"manager_name": "Older career", "schema_version": 9,
                                      "youth_squad": [{"id": "youth_001", "name": "Prospect"}]})
        YouthPathwayService.ensure(loaded)
        self.assertEqual(loaded.schema_version, 11)
        self.assertEqual(loaded.youth_training_invites, [])
        self.assertEqual(loaded.youth_loans, [])
        self.assertEqual(loaded.youth_contract_offers, [])
        self.assertEqual(loaded.youth_squad[0]["development_pathway"], "academy_graduate")


if __name__ == "__main__":
    unittest.main()
