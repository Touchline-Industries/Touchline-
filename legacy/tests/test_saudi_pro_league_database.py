import unittest
from football_manager.core.club_database import load_saudi_pro_league_database, get_club_record, get_club_squad
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class SaudiProLeagueDatabaseTests(unittest.TestCase):
    def test_database_contains_eighteen_clubs_and_414_players(self):
        db = load_saudi_pro_league_database()
        self.assertEqual(db['club_count'], 18)
        self.assertEqual(db['player_count'], 414)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 414)

    def test_common_saudi_club_names_resolve(self):
        self.assertEqual(get_club_record('Al-Hilal')['name'], 'Al Hilal')
        self.assertEqual(get_club_record('Al Nassr FC')['name'], 'Al Nassr')
        self.assertEqual(get_club_record('Al-Ittihad')['name'], 'Al Ittihad')
        self.assertEqual(get_club_record('Al Ahli Saudi')['name'], 'Al Ahli')

    def test_squad_loader_uses_real_al_nassr_players(self):
        state = GameState(current_club='Al Nassr')
        ensure_squad(state)
        self.assertEqual(state.squad[0]['name'], 'Cristiano Ronaldo')
        self.assertTrue(state.squad[0]['id'].startswith('eafc26_'))
        self.assertGreaterEqual(len(state.squad), 20)

if __name__ == '__main__':
    unittest.main()
