import unittest
from football_manager.core.club_database import load_bundesliga_database, get_club_record, get_club_squad
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class BundesligaDatabaseTests(unittest.TestCase):
    def test_database_contains_eighteen_clubs_and_515_players(self):
        db = load_bundesliga_database()
        self.assertEqual(db['club_count'], 18)
        self.assertEqual(db['player_count'], 515)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 515)

    def test_source_short_names_resolve_to_real_club_names(self):
        self.assertEqual(get_club_record('Frankfurt')['name'], 'Eintracht Frankfurt')
        self.assertEqual(get_club_record("M'gladbach")['name'], 'Borussia Mönchengladbach')
        self.assertEqual(get_club_record('Leverkusen')['name'], 'Bayer 04 Leverkusen')

    def test_squad_loader_uses_real_bundesliga_players(self):
        state = GameState(current_club='FC Bayern München')
        ensure_squad(state)
        self.assertEqual(len(state.squad), 25)
        self.assertEqual(state.squad[0]['name'], 'Harry Kane')
        self.assertTrue(state.squad[0]['id'].startswith('eafc26_'))

if __name__ == '__main__':
    unittest.main()
