import unittest
from football_manager.core.club_database import load_ligue_2_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class Ligue2DatabaseTests(unittest.TestCase):
    def test_database_contains_18_clubs_and_438_players(self):
        db = load_ligue_2_database()
        self.assertEqual(db['league'], 'Ligue 2')
        self.assertEqual(db['club_count'], 18)
        self.assertEqual(db['player_count'], 438)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 438)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record('AS Saint-Étienne')['name'], 'AS Saint-Étienne')
        self.assertEqual(get_club_record('Stade de Reims')['name'], 'Stade de Reims')
        self.assertEqual(get_club_record('Montpellier')['name'], 'Montpellier')

    def test_ligue_2_squad_loads_real_players(self):
        state = GameState(current_club='AS Saint-Étienne')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))

if __name__ == '__main__':
    unittest.main()
