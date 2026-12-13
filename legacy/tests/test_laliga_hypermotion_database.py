import unittest
from football_manager.core.club_database import load_laliga_hypermotion_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class LaLigaHypermotionDatabaseTests(unittest.TestCase):
    def test_database_contains_22_clubs_and_462_players(self):
        db = load_laliga_hypermotion_database()
        self.assertEqual(db['league'], 'LaLiga Hypermotion')
        self.assertEqual(db['club_count'], 22)
        self.assertEqual(db['player_count'], 462)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 462)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record('UD Las Palmas')['name'], 'UD Las Palmas')
        self.assertEqual(get_club_record('Real Sporting')['name'], 'R. Sporting')
        self.assertEqual(get_club_record('Deportivo La Coruña')['name'], 'RC Deportivo')

    def test_squad_loads_real_players(self):
        state = GameState(current_club='UD Las Palmas')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))

if __name__ == '__main__':
    unittest.main()
