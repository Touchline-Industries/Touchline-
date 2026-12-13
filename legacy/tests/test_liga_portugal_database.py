import unittest
from football_manager.core.club_database import load_liga_portugal_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class LigaPortugalDatabaseTests(unittest.TestCase):
    def test_database_contains_eighteen_clubs_and_387_players(self):
        db = load_liga_portugal_database()
        self.assertEqual(db["club_count"], 18)
        self.assertEqual(db["player_count"], 387)
        self.assertEqual(sum(c["player_count"] for c in db["clubs"]), 387)

    def test_common_portuguese_club_names_resolve(self):
        self.assertEqual(get_club_record("Sporting Lisbon")["name"], "Sporting CP")
        self.assertEqual(get_club_record("Benfica")["name"], "SL Benfica")
        self.assertEqual(get_club_record("Porto")["name"], "FC Porto")
        self.assertEqual(get_club_record("Braga")["name"], "SC Braga")
        self.assertEqual(get_club_record("Vitoria Guimaraes")["name"], "Vitória SC")

    def test_squad_loader_uses_real_sporting_players(self):
        state = GameState(current_club="Sporting CP")
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertEqual(state.squad[0]["name"], "Morten Hjulmand")
        self.assertTrue(state.squad[0]["id"].startswith("eafc26_"))

if __name__ == "__main__":
    unittest.main()
