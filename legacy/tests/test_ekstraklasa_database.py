import unittest
from football_manager.core.club_database import load_ekstraklasa_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class EkstraklasaDatabaseTests(unittest.TestCase):
    def test_database_contains_18_clubs_and_459_players(self):
        db = load_ekstraklasa_database()
        self.assertEqual(db["league"], "Ekstraklasa")
        self.assertEqual(db["club_count"], 18)
        self.assertEqual(db["player_count"], 459)
        self.assertEqual(sum(c["player_count"] for c in db["clubs"]), 459)

    def test_club_names_resolve(self):
        self.assertEqual(get_club_record("Legia Warszawa")["name"], "Legia Warszawa")
        self.assertEqual(get_club_record("Lech Poznań")["name"], "Lech Poznań")
        self.assertEqual(get_club_record("Raków")["name"], "Raków")

    def test_squad_loads_real_players(self):
        state = GameState(current_club="Legia Warszawa")
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertTrue(all(p["id"].startswith("eafc26_") for p in state.squad))

if __name__ == "__main__":
    unittest.main()
