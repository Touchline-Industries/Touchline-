import unittest
from football_manager.core.club_database import load_swiss_super_league_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class SwissSuperLeagueDatabaseTests(unittest.TestCase):
    def test_database_contains_12_clubs_and_321_players(self):
        db = load_swiss_super_league_database()
        self.assertEqual(db["league"], "Swiss Super League")
        self.assertEqual(db["country"], "Switzerland")
        self.assertEqual(db["club_count"], 12)
        self.assertEqual(db["player_count"], 321)
        self.assertEqual(sum(c["player_count"] for c in db["clubs"]), 321)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record("BSC Young Boys")["name"], "BSC Young Boys")
        self.assertEqual(get_club_record("FC Basel 1893")["name"], "FC Basel 1893")
        self.assertEqual(get_club_record("Servette FC")["name"], "Servette FC")

    def test_squad_loads_real_players(self):
        state = GameState(current_club="BSC Young Boys")
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p["id"].startswith("eafc26_") for p in state.squad))

if __name__ == "__main__":
    unittest.main()
