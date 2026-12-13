import unittest
from football_manager.core.club_database import load_serie_b_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class SerieBDatabaseTests(unittest.TestCase):
    def test_database_contains_20_clubs_and_428_players(self):
        db = load_serie_b_database()
        self.assertEqual(db['league'], 'Serie B')
        self.assertEqual(db['club_count'], 20)
        self.assertEqual(db['player_count'], 428)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 428)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record('Palermo FC')['name'], 'Palermo')
        self.assertEqual(get_club_record('UC Sampdoria')['name'], 'Sampdoria')
        self.assertEqual(get_club_record('FC Südtirol')['name'], 'Südtirol')

    def test_squad_loads_real_players(self):
        state = GameState(current_club='Palermo')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))

if __name__ == '__main__':
    unittest.main()
