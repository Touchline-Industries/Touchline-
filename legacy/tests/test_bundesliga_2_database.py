import unittest
from football_manager.core.club_database import load_bundesliga_2_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class Bundesliga2DatabaseTests(unittest.TestCase):
    def test_database_contains_18_clubs_and_508_players(self):
        db = load_bundesliga_2_database()
        self.assertEqual(db['league'], '2. Bundesliga')
        self.assertEqual(db['club_count'], 18)
        self.assertEqual(db['player_count'], 508)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 508)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record('FC Schalke 04')['name'], 'FC Schalke 04')
        self.assertEqual(get_club_record('Fortuna Düsseldorf')['name'], 'Fortuna Düsseldorf')
        self.assertEqual(get_club_record('Eintracht Braunschweig')['name'], 'Eintracht Braunschweig')

    def test_schalke_squad_loads_real_players(self):
        state = GameState(current_club='FC Schalke 04')
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p['id'].startswith('eafc26_') for p in state.squad))

if __name__ == '__main__':
    unittest.main()
