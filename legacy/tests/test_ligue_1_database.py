import unittest
from football_manager.core.club_database import load_ligue_1_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class Ligue1DatabaseTests(unittest.TestCase):
    def test_database_contains_eighteen_clubs_and_457_players(self):
        db = load_ligue_1_database()
        self.assertEqual(db["club_count"], 18)
        self.assertEqual(db["player_count"], 457)
        self.assertEqual(sum(c["player_count"] for c in db["clubs"]), 457)

    def test_source_names_resolve_to_real_clubs(self):
        self.assertEqual(get_club_record("Paris SG")["name"], "Paris Saint-Germain")
        self.assertEqual(get_club_record("OM")["name"], "Olympique de Marseille")
        self.assertEqual(get_club_record("OL")["name"], "Olympique Lyonnais")

    def test_squad_loader_uses_real_ligue_1_players(self):
        state = GameState(current_club="Paris Saint-Germain")
        ensure_squad(state)
        self.assertEqual(len(state.squad), 23)
        self.assertEqual(state.squad[0]["name"], "Ousmane Dembélé")
        self.assertTrue(state.squad[0]["id"].startswith("eafc26_"))

if __name__ == "__main__":
    unittest.main()
