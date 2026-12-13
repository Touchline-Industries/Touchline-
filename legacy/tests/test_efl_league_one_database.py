import unittest
from football_manager.core.club_database import load_efl_league_one_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class EFLLeagueOneDatabaseTests(unittest.TestCase):
    def test_database_contains_24_clubs_and_650_players(self):
        db = load_efl_league_one_database()
        self.assertEqual(db['club_count'], 24)
        self.assertEqual(db['player_count'], 650)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 650)

    def test_common_league_one_names_resolve(self):
        self.assertEqual(get_club_record('Bolton')['name'], 'Bolton Wanderers')
        self.assertEqual(get_club_record('Doncaster')['name'], 'Doncaster Rovers')
        self.assertEqual(get_club_record('Huddersfield')['name'], 'Huddersfield Town')
        self.assertEqual(get_club_record('Wycombe')['name'], 'Wycombe Wanderers')

    def test_cardiff_squad_loads_real_players(self):
        state = GameState(current_club='Cardiff City')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))
        self.assertIn('Gabriel Osho', [p['name'] for p in state.squad])

if __name__ == '__main__':
    unittest.main()
