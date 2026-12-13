import unittest
from football_manager.core.club_database import load_la_liga_database, get_club_record, get_club_squad
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class LaLigaDatabaseTests(unittest.TestCase):
    def test_database_contains_twenty_clubs_and_500_players(self):
        db = load_la_liga_database()
        self.assertEqual(db["club_count"], 20)
        self.assertEqual(db["player_count"], 500)
        self.assertEqual(sum(c["player_count"] for c in db["clubs"]), 500)

    def test_club_lookup_handles_source_aliases(self):
        self.assertEqual(get_club_record("R. Oviedo")["name"], "Real Oviedo")
        self.assertEqual(get_club_record("Celta")["name"], "Celta de Vigo")

    def test_squad_loader_uses_real_players_for_la_liga_club(self):
        state = GameState(current_club="Real Madrid")
        ensure_squad(state)
        self.assertEqual(len(state.squad), 26)
        self.assertEqual(state.squad[0]["name"], "Kylian Mbappé")
        self.assertTrue(state.squad[0]["id"].startswith("eafc26_"))

if __name__ == "__main__":
    unittest.main()
