import unittest
from football_manager.core.club_database import load_belgian_pro_league_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class BelgianProLeagueDatabaseTests(unittest.TestCase):
    def test_database_contains_16_clubs_and_427_players(self):
        db = load_belgian_pro_league_database()
        self.assertEqual(db['league'], 'Belgian Pro League')
        self.assertEqual(db['club_count'], 16)
        self.assertEqual(db['player_count'], 427)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 427)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record('Club Brugge')['name'], 'Club Brugge')
        self.assertEqual(get_club_record('RSC Anderlecht')['name'], 'RSC Anderlecht')
        self.assertEqual(get_club_record('KRC Genk')['name'], 'KRC Genk')

    def test_squad_loads_real_players(self):
        state = GameState(current_club='Club Brugge')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))

if __name__ == '__main__':
    unittest.main()
