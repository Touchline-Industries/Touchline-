import unittest
from football_manager.core.game_modes import GAME_MODES, get_game_mode
from football_manager.core.career import CareerService, OPENINGS
from football_manager.core.game_state import GameState

class GameModeTests(unittest.TestCase):
    def test_three_modes_exist_and_scale_difficulty(self):
        self.assertEqual(set(GAME_MODES), {"balanced", "challenging", "hardcore"})
        self.assertGreater(GAME_MODES["balanced"].hiring_multiplier, GAME_MODES["challenging"].hiring_multiplier)
        self.assertGreater(GAME_MODES["challenging"].hiring_multiplier, GAME_MODES["hardcore"].hiring_multiplier)
    def test_unknown_mode_falls_back_to_balanced(self):
        self.assertEqual(get_game_mode("unknown").key, "balanced")
    def test_mode_is_saved(self):
        state = GameState(manager_name="Alex", game_mode="hardcore")
        restored = GameState.from_dict(state.to_dict())
        self.assertEqual(restored.game_mode, "hardcore")
    def test_first_vacancies_use_target_countries(self):
        self.assertTrue({job.location for job in OPENINGS}.issubset({"England", "Spain", "Italy", "Germany", "France"}))

class MatchEngineTests(unittest.TestCase):
    def test_manager_can_play_match_and_record_table_points(self):
        import random
        from football_manager.core.matches import MatchEngine
        from football_manager.core.game_state import GameState
        state = GameState(current_job_id='manager', current_job_title='First-Team Manager', current_club='Oldham Athletic')
        random.seed(7)
        result = MatchEngine.play(state, 'York City', 60, 'balanced', True)
        self.assertEqual(result['status'], 'played')
        self.assertEqual(state.matches_played, 1)
        self.assertIn(result['result'], ('W', 'D', 'L'))
        self.assertIn(state.league_points, (0, 1, 3))

    def test_match_management_is_locked_for_entry_level_roles(self):
        from football_manager.core.matches import MatchEngine
        from football_manager.core.game_state import GameState
        state = GameState(current_job_id='job_1', current_job_title='Kit Manager', current_club='Oldham Athletic')
        result = MatchEngine.play(state, 'York City')
        self.assertEqual(result['status'], 'locked')

if __name__ == "__main__": unittest.main()
