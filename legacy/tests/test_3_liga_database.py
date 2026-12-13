import unittest
from football_manager.core.club_database import load_3_liga_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class ThirdLigaDatabaseTests(unittest.TestCase):
    def test_database_contains_20_clubs_and_523_players(self):
        db = load_3_liga_database()
        self.assertEqual(db['league'], '3. Liga')
        self.assertEqual(db['club_count'], 20)
        self.assertEqual(db['player_count'], 523)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 523)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record('1860 München')['name'], '1860 München')
        self.assertEqual(get_club_record('Hansa Rostock')['name'], 'FC Hansa Rostock')
        self.assertEqual(get_club_record('Alemannia Aachen')['name'], 'Aleman. Aachen')

    def test_hansa_squad_loads_real_players(self):
        state = GameState(current_club='FC Hansa Rostock')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))

if __name__ == '__main__':
    unittest.main()
