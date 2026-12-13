import unittest
from football_manager.core.club_database import load_efl_league_two_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class EFLLeagueTwoDatabaseTests(unittest.TestCase):
    def test_database_contains_24_clubs_and_605_players(self):
        db = load_efl_league_two_database()
        self.assertEqual(db['club_count'], 24)
        self.assertEqual(db['player_count'], 605)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 605)

    def test_common_league_two_names_resolve(self):
        self.assertEqual(get_club_record('MK Dons')['name'], 'Milton Keynes Dons')
        self.assertEqual(get_club_record('Accrington')['name'], 'Accrington Stanley')
        self.assertEqual(get_club_record('Cambridge Utd')['name'], 'Cambridge United')
        self.assertEqual(get_club_record('Shrewsbury')['name'], 'Shrewsbury Town')

    def test_notts_county_squad_loads_real_players(self):
        state = GameState(current_club='Notts County')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))
        self.assertIn('Alassana Jatta', [p['name'] for p in state.squad])

if __name__ == '__main__':
    unittest.main()
