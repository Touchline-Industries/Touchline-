import unittest
from football_manager.core.club_database import load_scottish_premiership_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class ScottishPremiershipDatabaseTests(unittest.TestCase):
    def test_database_contains_12_clubs_and_309_players(self):
        db = load_scottish_premiership_database()
        self.assertEqual(db["league"], "Scottish Premiership")
        self.assertEqual(db["club_count"], 12)
        self.assertEqual(db["player_count"], 309)
        self.assertEqual(sum(c["player_count"] for c in db["clubs"]), 309)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record("Celtic FC")["name"], "Celtic")
        self.assertEqual(get_club_record("Rangers FC")["name"], "Rangers")
        self.assertEqual(get_club_record("Heart of Midlothian")["name"], "Hearts")

    def test_squad_loads_real_players(self):
        state = GameState(current_club="Celtic")
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p["id"].startswith("eafc26_") for p in state.squad))

if __name__ == "__main__":
    unittest.main()
