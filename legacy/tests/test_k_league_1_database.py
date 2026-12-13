import unittest
from football_manager.core.club_database import load_k_league_1_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class KLeague1DatabaseTests(unittest.TestCase):
    def test_database_contains_12_clubs_and_416_players(self):
        db = load_k_league_1_database()
        self.assertEqual(db['league'], 'K League 1')
        self.assertEqual(db['country'], 'South Korea')
        self.assertEqual(db['club_count'], 12)
        self.assertEqual(db['player_count'], 416)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 416)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record('Ulsan HD FC')['name'], 'Ulsan HD FC')
        self.assertEqual(get_club_record('FC Seoul')['name'], 'FC Seoul')
        self.assertEqual(get_club_record('Jeonbuk Hyundai')['name'], 'Jeonbuk Hyundai')

    def test_squad_loads_real_players(self):
        state = GameState(current_club='Ulsan HD FC')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))

if __name__ == '__main__':
    unittest.main()
