import unittest

from football_manager.core.game_state import GameState
from football_manager.core.career import CareerService
from football_manager.core.save_manager import SaveManager
from football_manager.core.world_calendar import WorldCalendar
from football_manager.core.youth_academy import (
    YouthAcademyService, FOCUS_ATTRIBUTES, INTENSITIES, can_manage_academy,
)


class YouthAcademyTests(unittest.TestCase):
    def make_state(self, role="Youth Coach"):
        state = GameState(
            manager_name="Alex Coach", manager_age=27, manager_country="England",
            current_job_id="job_youth", current_job_title=role,
            current_club="York City", current_date="2026-07-01",
        )
        return state

    def test_youth_coach_receives_stable_eighteen_player_academy(self):
        state = self.make_state()
        self.assertTrue(YouthAcademyService.ensure(state))
        first = [dict(p) for p in state.youth_squad]
        self.assertEqual(len(first), 18)
        self.assertEqual(len({p["id"] for p in first}), 18)
        self.assertTrue(all(p["name"].startswith("Academy Prospect") for p in first))
        self.assertTrue(all(15 <= p["age"] <= 18 for p in first))
        YouthAcademyService.ensure(state)
        self.assertEqual(len(state.youth_squad), 18)
        self.assertEqual(state.youth_squad[0]["id"], first[0]["id"])

    def test_non_academy_roles_do_not_receive_a_managed_youth_squad(self):
        state = self.make_state("Kit Manager")
        self.assertFalse(YouthAcademyService.ensure(state))
        self.assertEqual(state.youth_squad, [])
        self.assertFalse(can_manage_academy(state))

    def test_academy_promotion_roles_keep_access(self):
        for role in ("Youth Coach", "Lead Youth Coach", "Academy Manager"):
            self.assertTrue(can_manage_academy(self.make_state(role)))

    def test_accepting_a_youth_coach_offer_initialises_the_academy(self):
        from football_manager.core.career import OPENING_BY_ID
        state = GameState(manager_name="Alex", manager_age=25, manager_country="England")
        opening = OPENING_BY_ID["job_002"]
        state.applications.append({"job_id": opening.id, "club": opening.club,
                                   "role": opening.role, "status": "offer"})
        CareerService.accept_offer(state, opening)
        self.assertEqual(state.current_job_title, "Youth Coach")
        self.assertEqual(len(state.youth_squad), 18)
        self.assertEqual(state.youth_team_name, "York City U18")

    def test_training_focus_and_intensity_validation(self):
        state = self.make_state()
        YouthAcademyService.ensure(state)
        self.assertEqual(YouthAcademyService.set_team_focus(state, "finishing")["status"], "updated")
        self.assertEqual(YouthAcademyService.set_intensity(state, "intense")["status"], "updated")
        self.assertEqual(YouthAcademyService.set_team_focus(state, "magic")["status"], "invalid")
        self.assertEqual(YouthAcademyService.set_intensity(state, "extreme")["status"], "invalid")
        self.assertEqual(set(FOCUS_ATTRIBUTES), {"technical", "tactical", "physical", "finishing", "defending", "goalkeeping"})
        self.assertEqual(INTENSITIES, ("light", "balanced", "intense"))

    def test_first_team_session_trains_roster_and_sets_cooldown(self):
        state = self.make_state()
        YouthAcademyService.ensure(state)
        result = YouthAcademyService.conduct_training(state, seed=7)
        self.assertEqual(result["status"], "completed")
        self.assertGreater(result["players_trained"], 0)
        self.assertEqual(state.youth_training["last_session_day"], 0)
        self.assertEqual(state.youth_training["cooldown_until_day"], 2)
        self.assertTrue(all(p["training_sessions"] == 1 for p in state.youth_squad))
        blocked = YouthAcademyService.conduct_training(state, seed=8)
        self.assertEqual(blocked["status"], "cooldown")
        self.assertEqual(blocked["days"], 2)

    def test_calendar_recovers_squad_and_unlocks_next_session(self):
        state = self.make_state()
        YouthAcademyService.ensure(state)
        YouthAcademyService.conduct_training(state, seed=8)
        CareerService.advance_days(state, 1)
        self.assertEqual(state.day, 1)
        self.assertEqual(YouthAcademyService.conduct_training(state)["status"], "cooldown")
        CareerService.advance_days(state, 1)
        self.assertEqual(YouthAcademyService.conduct_training(state, seed=8)["status"], "completed")

    def test_individual_development_plan_is_saved_on_player(self):
        state = self.make_state()
        YouthAcademyService.ensure(state)
        player = state.youth_squad[0]
        result = YouthAcademyService.set_individual_focus(state, player["id"], "defending")
        self.assertEqual(result["status"], "updated")
        self.assertEqual(player["individual_focus"], "defending")

    def test_training_advances_player_development_over_repeated_sessions(self):
        state = self.make_state()
        YouthAcademyService.ensure(state)
        player = state.youth_squad[0]
        before = dict(player["attributes"])
        # Keep the calendar and training cooldown in step for an extended block.
        for _ in range(14):
            YouthAcademyService.conduct_training(state, seed=19)
            CareerService.advance_days(state, 2)
        self.assertGreater(player["training_sessions"], 0)
        self.assertTrue(any(player["attributes"][key] >= before[key] for key in before))
        self.assertGreater(player["development_xp"], 0)

    def test_promotion_requires_readiness_and_age(self):
        state = self.make_state()
        YouthAcademyService.ensure(state)
        player = state.youth_squad[0]
        player["age"] = 15
        player["overall"] = 70
        self.assertEqual(YouthAcademyService.recommend_promotion(state, player["id"])["status"], "too_young")
        player["age"] = 17
        player["overall"] = 44
        self.assertEqual(YouthAcademyService.recommend_promotion(state, player["id"])["status"], "not_ready")

    def test_promotion_decision_appears_in_calendar_and_is_resolved(self):
        state = self.make_state()
        YouthAcademyService.ensure(state)
        player = next(p for p in state.youth_squad if p["age"] >= 16)
        player["overall"] = max(55, int(player["overall"]))
        player["potential"] = max(75, int(player["potential"]))
        result = YouthAcademyService.recommend_promotion(state, player["id"])
        self.assertEqual(result["status"], "submitted")
        entries = WorldCalendar.entries(state)
        self.assertTrue(any("ACADEMY" in item for item in entries["2026-07-03"]))
        outcomes = CareerService.advance_days(state, 2)
        self.assertIn("academy_promotion", outcomes)
        proposal = state.youth_promotions[0]
        self.assertIn(proposal["status"], ("approved", "declined"))
        self.assertTrue(any(mail.get("kind") == "academy" for mail in state.inbox))
        if proposal["status"] == "approved":
            self.assertEqual(player["status"], "promoted")
            self.assertTrue(any(p.get("id") == f"senior_{player['id']}" for p in state.squad))

    def test_current_schema_round_trip_keeps_academy(self):
        state = self.make_state()
        YouthAcademyService.ensure(state)
        state.youth_squad[0]["individual_focus"] = "finishing"
        payload = state.to_dict()
        loaded = GameState.from_dict(payload)
        self.assertEqual(loaded.schema_version, 11)
        self.assertEqual(len(loaded.youth_squad), 18)
        self.assertEqual(loaded.youth_squad[0]["individual_focus"], "finishing")

    def test_legacy_seven_save_migrates_with_empty_youth_fields(self):
        loaded = GameState.from_dict({"manager_name": "Old save", "schema_version": 7})
        self.assertEqual(loaded.schema_version, 11)
        self.assertEqual(loaded.youth_squad, [])
        self.assertEqual(loaded.youth_training, {})


if __name__ == "__main__":
    unittest.main()
