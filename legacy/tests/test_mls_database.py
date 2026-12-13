import unittest
from football_manager.core.club_database import load_mls_database, get_club_record, get_club_squad
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class MLSDatabaseTests(unittest.TestCase):
    def test_database_contains_thirty_clubs_and_770_players(self):
        db = load_mls_database()
        self.assertEqual(db['club_count'], 30)
        self.assertEqual(db['player_count'], 770)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 770)

    def test_common_mls_club_names_resolve(self):
        self.assertEqual(get_club_record('Inter Miami CF')['name'], 'Inter Miami CF')
        self.assertEqual(get_club_record('NY Red Bulls')['name'], 'New York Red Bulls')
        self.assertEqual(get_club_record('Seattle Sounders')['name'], 'Seattle Sounders FC')
        self.assertEqual(get_club_record('Sporting KC')['name'], 'Sporting Kansas City')

    def test_inter_miami_squad_uses_real_players(self):
        state = GameState(current_club='Inter Miami CF')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))
        self.assertIn('Lionel Messi', [p['name'] for p in state.squad])

if __name__ == '__main__':
    unittest.main()
