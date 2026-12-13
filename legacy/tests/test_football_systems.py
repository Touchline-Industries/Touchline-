import unittest
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad, FORMATIONS, validate_team_sheet, set_formation
from football_manager.core.tactics import validate_tactics, tactical_effects, TACTICAL_DEFAULTS
from football_manager.core.match_simulation import MatchSimulationEngine
from football_manager.core.matches import MatchEngine

class FootballSystemsTests(unittest.TestCase):
    def setUp(self):
        self.state=GameState(manager_name="Test Manager",current_job_id="job",current_job_title="First-Team Manager",current_club="Test FC")
        ensure_squad(self.state); self.state.tactics=dict(TACTICAL_DEFAULTS)

    def test_every_supported_formation_builds_valid_starting_eleven(self):
        for formation in FORMATIONS:
            set_formation(self.state,formation)
            result=validate_team_sheet(self.state)
            self.assertTrue(result["valid"],(formation,result))
            self.assertEqual(result["starter_count"],11)

    def test_team_sheet_rejects_duplicate_starter(self):
        self.state.team_sheet["starters"][1]=self.state.team_sheet["starters"][0]
        self.assertFalse(validate_team_sheet(self.state)["valid"])

    def test_tactics_are_validated_and_unknown_values_fall_back(self):
        tactics=validate_tactics({"pressing":"ultra_magic","tempo":"very_quick","offside_trap":True})
        self.assertEqual(tactics["pressing"],TACTICAL_DEFAULTS["pressing"])
        self.assertEqual(tactics["tempo"],"very_quick")
        self.assertTrue(tactics["offside_trap"])

    def test_tactical_matchups_change_effects(self):
        direct=validate_tactics({"passing_directness":"very_direct"})
        opponent=validate_tactics({"defensive_line":"very_high"})
        self.assertGreater(tactical_effects(direct,opponent)["attack"],tactical_effects(direct,{})["attack"])

    def test_match_simulation_produces_detailed_report_and_player_ratings(self):
        report=MatchSimulationEngine.simulate(self.state,"Opposition FC",62,True,seed=12)
        self.assertEqual(report["status"],"played")
        for key in ("possession","xg_for","xg_against","shots","pass_accuracy","events","player_ratings","substitutions"):
            self.assertIn(key,report)
        self.assertGreaterEqual(len(report["player_ratings"]),11)
        self.assertTrue(all(0 < p["minutes"] <= 90 for p in report["player_ratings"]))

    def test_match_engine_updates_career_record_from_detailed_simulation(self):
        result=MatchEngine.play(self.state,"Opposition FC",62,"balanced",True)
        self.assertEqual(result["status"],"played")
        self.assertEqual(self.state.matches_played,1)
        self.assertEqual(self.state.matches[0]["formation"],"4-3-3")
        self.assertIn("report",result)

if __name__=="__main__": unittest.main()
