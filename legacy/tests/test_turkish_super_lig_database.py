import unittest
from football_manager.core.club_database import load_turkish_super_lig_database, get_club_record
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class TurkishSuperLigDatabaseTests(unittest.TestCase):
    def test_database_contains_eighteen_clubs_and_419_players(self):
        db = load_turkish_super_lig_database()
        self.assertEqual(db["club_count"], 18)
        self.assertEqual(db["player_count"], 419)
        self.assertEqual(sum(c["player_count"] for c in db["clubs"]), 419)

    def test_common_turkish_club_names_resolve(self):
        self.assertEqual(get_club_record("Galatasaray SK")["name"], "Galatasaray")
        self.assertEqual(get_club_record("Fenerbahce")["name"], "Fenerbahçe")
        self.assertEqual(get_club_record("Besiktas JK")["name"], "Beşiktaş")
        self.assertEqual(get_club_record("Istanbul Basaksehir")["name"], "Başakşehir")
        self.assertEqual(get_club_record("Goztepe")["name"], "Göztepe")

    def test_squad_loader_uses_real_galatasaray_players(self):
        state = GameState(current_club="Galatasaray")
        ensure_squad(state)
        self.assertTrue(state.squad)
        self.assertEqual(state.squad[0]["name"], "Victor Osimhen")
        self.assertTrue(state.squad[0]["id"].startswith("eafc26_"))

if __name__ == "__main__":
    unittest.main()
