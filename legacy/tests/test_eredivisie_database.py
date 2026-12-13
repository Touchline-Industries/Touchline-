import unittest
from football_manager.core.club_database import load_eredivisie_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class EredivisieDatabaseTests(unittest.TestCase):
    def test_database_contains_eighteen_clubs_and_458_players(self):
        db = load_eredivisie_database()
        self.assertEqual(db["club_count"], 18)
        self.assertEqual(db["player_count"], 458)
        self.assertEqual(sum(c["player_count"] for c in db["clubs"]), 458)

    def test_common_names_resolve_to_source_clubs(self):
        self.assertEqual(get_club_record("AZ Alkmaar")["name"], "AZ")
        self.assertEqual(get_club_record("PSV Eindhoven")["name"], "PSV")
        self.assertEqual(get_club_record("NEC Nijmegen")["name"], "N.E.C. Nijmegen")

    def test_squad_loader_uses_real_eredivisie_players(self):
        state = GameState(current_club="PSV")
        ensure_squad(state)
        self.assertEqual(len(state.squad), 24)
        self.assertEqual(state.squad[0]["name"], "Ivan Perišić")
        self.assertTrue(state.squad[0]["id"].startswith("eafc26_"))

if __name__ == "__main__":
    unittest.main()
