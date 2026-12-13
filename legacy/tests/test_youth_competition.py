import unittest
from datetime import date, timedelta

from football_manager.core.game_state import GameState
from football_manager.core.career import CareerService
from football_manager.core.world_calendar import WorldCalendar
from football_manager.core.youth_academy import YouthAcademyService
from football_manager.core.youth_competition import YouthCompetitionService


class YouthCompetitionTests(unittest.TestCase):
    def make_state(self):
        state = GameState(
            manager_name="Academy Coach", manager_age=31, manager_country="England",
            current_job_id="job_youth", current_job_title="Youth Coach",
            current_club="York City", current_date="2026-07-01",
        )
        YouthAcademyService.ensure(state)
        YouthCompetitionService.ensure_schedule(state)
        return state

    def test_double_round_robin_creates_56_fixtures_over_14_rounds(self):
        state = self.make_state()
        self.assertEqual(len(state.youth_fixtures), 56)
        self.assertEqual({f["round"] for f in state.youth_fixtures}, set(range(1, 15)))
        for round_number in range(1, 15):
            round_fixtures = [f for f in state.youth_fixtures if f["round"] == round_number]
            self.assertEqual(len(round_fixtures), 4)
            self.assertEqual(sum(bool(f["is_user_match"]) for f in round_fixtures), 1)

    def test_each_team_has_one_fixture_per_round(self):
        state = self.make_state()
        for round_number in range(1, 15):
            fixtures = [f for f in state.youth_fixtures if f["round"] == round_number]
            participants = [f["home_id"] for f in fixtures] + [f["away_id"] for f in fixtures]
            self.assertEqual(len(participants), 8)
            self.assertEqual(len(set(participants)), 8)

    def test_balanced_starting_eleven_is_created(self):
        state = self.make_state()
        starters = state.youth_team_sheet["starters"]
        self.assertEqual(len(starters), 11)
        selected = [p for p in state.youth_squad if p["id"] in starters]
        self.assertEqual(sum(1 for p in selected if p["position"] == "GK"), 1)

    def test_coach_can_swap_players_without_selection_being_overwritten(self):
        state = self.make_state()
        original = list(state.youth_team_sheet["starters"])
        removable = next(p["id"] for p in state.youth_squad
                         if p["id"] in original and p["position"] != "GK")
        result = YouthCompetitionService.toggle_starter(state, removable)
        self.assertEqual(result["status"], "updated")
        YouthCompetitionService.ensure(state)
        self.assertEqual(len(state.youth_team_sheet["starters"]), 10)
        replacement = next(p["id"] for p in state.youth_squad
                           if p["id"] not in state.youth_team_sheet["starters"] and p["id"] != removable)
        self.assertEqual(YouthCompetitionService.toggle_starter(state, replacement)["status"], "updated")
        self.assertEqual(len(state.youth_team_sheet["starters"]), 11)

    def test_injured_player_cannot_be_selected(self):
        state = self.make_state()
        player = state.youth_squad[0]
        player["injury_days"] = 4
        player_id = player["id"]
        if player_id in state.youth_team_sheet["starters"]:
            state.youth_team_sheet["starters"].remove(player_id)
        result = YouthCompetitionService.toggle_starter(state, player_id)
        self.assertEqual(result["status"], "injured")

    def test_youth_team_tactics_cycle_and_persist(self):
        state = self.make_state()
        self.assertEqual(state.youth_team_sheet["formation"], "4-3-3")
        self.assertEqual(YouthCompetitionService.cycle_tactic(state, "formation")["value"], "4-2-3-1")
        self.assertEqual(YouthCompetitionService.cycle_tactic(state, "mentality")["value"], "Attacking")
        self.assertEqual(YouthCompetitionService.cycle_tactic(state, "style")["value"], "Possession")
        self.assertEqual(state.youth_team_sheet["formation"], "4-2-3-1")
        self.assertEqual(YouthCompetitionService.cycle_tactic(state, "unknown")["status"], "invalid")

    def test_matchday_simulates_all_four_games_and_updates_table(self):
        state = self.make_state()
        first_date = min(f["date"] for f in state.youth_fixtures)
        state.current_date = first_date
        state.day = (date.fromisoformat(first_date) - date(2026, 7, 1)).days + 4
        results = YouthCompetitionService.process_current_day(state)
        self.assertEqual(len(results), 4)
        self.assertEqual(sum(1 for r in results if r.get("is_user_match")), 1)
        self.assertEqual(sum(1 for f in state.youth_fixtures if f["played"] and f["date"] == first_date), 4)
        self.assertEqual(sum(int(row["played"]) for row in state.youth_standings), 8)
        self.assertEqual(len(state.youth_matches), 1)
        report = state.youth_last_match_report
        self.assertIn("possession_for", report)
        self.assertIn("xg_for", report)
        self.assertEqual(len(report["player_ratings"]), 11)
        self.assertEqual(report["tactics"]["formation"], state.youth_team_sheet["formation"])

    def test_user_players_receive_match_stats_and_development(self):
        state = self.make_state()
        first_date = min(f["date"] for f in state.youth_fixtures)
        state.current_date = first_date
        state.day = (date.fromisoformat(first_date) - date(2026, 7, 1)).days + 4
        before = {p["id"]: (p["youth_appearances"], p["development_xp"], p["fitness"])
                  for p in state.youth_squad}
        YouthCompetitionService.process_current_day(state)
        selected = [p for p in state.youth_squad if p["id"] in state.youth_team_sheet["starters"]]
        self.assertTrue(all(p["youth_appearances"] == before[p["id"]][0] + 1 for p in selected))
        self.assertTrue(all(p["development_xp"] >= before[p["id"]][1] for p in selected))
        self.assertTrue(all(p["fitness"] <= before[p["id"]][2] for p in selected))

    def test_fixture_is_not_simulated_twice(self):
        state = self.make_state()
        first_date = min(f["date"] for f in state.youth_fixtures)
        state.current_date = first_date
        state.day = 4
        first = YouthCompetitionService.process_current_day(state)
        second = YouthCompetitionService.process_current_day(state)
        self.assertEqual(len(first), 4)
        self.assertEqual(second, [])

    def test_main_calendar_includes_youth_fixture(self):
        state = self.make_state()
        markers = WorldCalendar.entries(state)
        user_fixture = next(f for f in state.youth_fixtures if f["is_user_match"])
        self.assertTrue(any("YOUTH FIXTURE" in marker for marker in markers[user_fixture["date"]]))

    def test_career_clock_processes_youth_matchday(self):
        state = self.make_state()
        first_date = min(f["date"] for f in state.youth_fixtures)
        state.current_date = (date.fromisoformat(first_date) - timedelta(days=1)).isoformat()
        state.day = 3
        results = CareerService.advance_days(state, 1)
        self.assertIn("youth_match", results)
        self.assertEqual(len(state.youth_matches), 1)

    def test_promotion_recommendation_captures_youth_performance(self):
        state = self.make_state()
        player = state.youth_squad[0]
        player["age"] = 17
        player["overall"] = 60
        player["youth_appearances"] = 8
        player["youth_average_rating"] = 8.1
        player["youth_goals"] = 5
        result = YouthAcademyService.recommend_promotion(state, player["id"])
        self.assertEqual(result["status"], "submitted")
        proposal = state.youth_promotions[-1]
        self.assertEqual(proposal["youth_appearances"], 8)
        self.assertEqual(proposal["youth_average_rating"], 8.1)

    def test_save_round_trip_preserves_youth_competition_data(self):
        state = self.make_state()
        payload = state.to_dict()
        loaded = GameState.from_dict(payload)
        self.assertEqual(len(loaded.youth_fixtures), 56)
        self.assertEqual(len(loaded.youth_standings), 8)
        self.assertEqual(loaded.youth_team_sheet["starters"], state.youth_team_sheet["starters"])
        self.assertEqual(loaded.schema_version, 11)


    def test_full_season_completes_all_56_fixtures_and_keeps_final_table(self):
        state = self.make_state()
        dates = sorted({f["date"] for f in state.youth_fixtures})
        total = 0
        for match_date in dates:
            state.current_date = match_date
            state.day += 7
            total += len(YouthCompetitionService.process_current_day(state))
        self.assertEqual(total, 56)
        self.assertTrue(state.youth_competition_completed)
        self.assertEqual(len(state.youth_matches), 14)
        self.assertTrue(all(row["played"] == 14 for row in state.youth_standings))
        final_table = [(r["team_id"], r["points"]) for r in state.youth_standings]
        self.assertEqual(YouthCompetitionService.process_current_day(state), [])
        self.assertEqual([(r["team_id"], r["points"]) for r in state.youth_standings], final_table)

    def test_next_season_requires_completed_league_and_resets_table(self):
        state = self.make_state()
        blocked = YouthCompetitionService.start_next_season(state)
        self.assertEqual(blocked["status"], "in_progress")
        dates = sorted({f["date"] for f in state.youth_fixtures})
        for match_date in dates:
            state.current_date = match_date
            state.day += 7
            YouthCompetitionService.process_current_day(state)
        started = YouthCompetitionService.start_next_season(state)
        self.assertEqual(started["status"], "started")
        self.assertEqual(state.youth_competition_season_number, 2)
        self.assertEqual(len(state.youth_fixtures), 56)
        self.assertTrue(all(row["played"] == 0 and row["points"] == 0 for row in state.youth_standings))

    def test_selected_injured_starter_is_replaced_without_discarding_other_choices(self):
        state = self.make_state()
        original = list(state.youth_team_sheet["starters"])
        injured_id = original[0]
        next(p for p in state.youth_squad if p["id"] == injured_id)["injury_days"] = 5
        fixture = next(f for f in state.youth_fixtures if f["is_user_match"])
        report = YouthCompetitionService.simulate_fixture(state, fixture)
        self.assertEqual(report["status"], "played")
        user_report = fixture["match_report"]
        self.assertEqual(len(user_report["player_ratings"]), 11)
        self.assertEqual(len(state.youth_team_sheet["starters"]), 11)
        self.assertNotIn(injured_id, state.youth_team_sheet["starters"])

    def test_match_performance_is_saved_for_senior_promotion_decision(self):
        state = self.make_state()
        player = state.youth_squad[0]
        player["age"] = 17
        player["overall"] = 60
        player["potential"] = 82
        player["youth_appearances"] = 9
        player["youth_average_rating"] = 8.2
        player["youth_goals"] = 6
        YouthAcademyService.recommend_promotion(state, player["id"])
        state.day += 2
        YouthAcademyService.process_day(state)
        proposal = state.youth_promotions[-1]
        self.assertGreaterEqual(proposal["trust_chance"], 60)


    def test_starting_eleven_cannot_remove_its_only_goalkeeper(self):
        state = self.make_state()
        goalkeeper = next(p for p in state.youth_squad if p["position"] == "GK")
        self.assertIn(goalkeeper["id"], state.youth_team_sheet["starters"])
        result = YouthCompetitionService.toggle_starter(state, goalkeeper["id"])
        self.assertEqual(result["status"], "goalkeeper_required")
        self.assertIn(goalkeeper["id"], state.youth_team_sheet["starters"])


    def test_youth_match_report_is_added_to_inbox(self):
        state = self.make_state()
        first_date = min(f["date"] for f in state.youth_fixtures)
        state.current_date = first_date
        state.day = 4
        YouthCompetitionService.process_current_day(state)
        mail = next(m for m in state.inbox if m.get("kind") == "youth_match_report")
        self.assertIn("xG", mail["body"])
        self.assertEqual(len(mail["match_report"]["player_ratings"]), 11)

    def test_calendar_changes_youth_fixture_to_result_after_matchday(self):
        state = self.make_state()
        fixture = next(f for f in state.youth_fixtures if f["is_user_match"])
        state.current_date = fixture["date"]
        state.day = 4
        YouthCompetitionService.process_current_day(state)
        markers = WorldCalendar.entries(state)
        self.assertTrue(any("YOUTH RESULT" in marker for marker in markers[fixture["date"]]))


if __name__ == "__main__":
    unittest.main()
