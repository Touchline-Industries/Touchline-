import unittest
from football_manager.core.club_database import load_efl_championship_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class EFLChampionshipDatabaseTests(unittest.TestCase):
    def test_database_contains_24_clubs_and_650_players(self):
        db = load_efl_championship_database()
        self.assertEqual(db['club_count'], 24)
        self.assertEqual(db['player_count'], 650)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 650)

    def test_common_championship_names_resolve(self):
        self.assertEqual(get_club_record('QPR')['name'], 'Queens Park Rangers')
        self.assertEqual(get_club_record('West Brom')['name'], 'West Bromwich Albion')
        self.assertEqual(get_club_record('Sheffield Utd')['name'], 'Sheffield United')
        self.assertEqual(get_club_record('Ipswich')['name'], 'Ipswich Town')

    def test_sheffield_united_squad_loads_real_players(self):
        state = GameState(current_club='Sheffield United')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))
        self.assertIn('Gustavo Hamer', [p['name'] for p in state.squad])

if __name__ == '__main__':
    unittest.main()
