import unittest
from football_manager.core.club_database import load_chinese_super_league_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class ChineseSuperLeagueDatabaseTests(unittest.TestCase):
    def test_database_contains_16_clubs_and_444_players(self):
        db = load_chinese_super_league_database()
        self.assertEqual(db['league'], 'Chinese Super League')
        self.assertEqual(db['club_count'], 16)
        self.assertEqual(db['player_count'], 444)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 444)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record('Shanghai Port FC')['name'], 'Shanghai Port FC')
        self.assertEqual(get_club_record('Beijing FC')['name'], 'Beijing FC')
        self.assertEqual(get_club_record('Chengdu FC')['name'], 'Chengdu FC')

    def test_squad_loads_real_players(self):
        state = GameState(current_club='Shanghai Port FC')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))

if __name__ == '__main__':
    unittest.main()
