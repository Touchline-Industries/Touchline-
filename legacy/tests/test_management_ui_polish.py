import ast
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = (ROOT / "football_manager" / "engine3d" / "app.py").read_text(encoding="utf-8")
CONFIG = (ROOT / "football_manager" / "config.py").read_text(encoding="utf-8")

class ManagementUIPolishTests(unittest.TestCase):
    def test_live_engine_source_parses(self):
        ast.parse(APP)

    def test_release_version_is_consistent(self):
        self.assertIn('APP_VERSION = "0.11.3"', CONFIG)
        self.assertIn("Touchline 0.9.1 | Football Career", APP)

    def test_management_shell_has_club_identity_and_grouped_navigation(self):
        for token in ("TOUCHLINE", "CAREER MODE", "CLUB", "SQUAD", "MATCHES", "CAREER", "Overview", "Player pathways", "Youth team"):
            self.assertIn(token, APP)
            self.assertIn(token, APP)

    def test_academy_profile_has_player_identity_and_development_detail(self):
        for token in ("PLAYER PROFILE", "POT", "TECHNICAL", "PHYSICAL", "MENTAL",
                      "PATHWAY PROGRESS", "RECOMMEND SENIOR PROMOTION"):
            self.assertIn(token, APP)

    def test_global_directgui_typography_is_larger(self):
        self.assertIn("text_scale=max(.024, scale * 1.72)", APP)
        self.assertIn("text_scale=max(.027, scale * 1.70)", APP)

    def test_overview_uses_management_dashboard_panels(self):
        for token in ("CLUB OVERVIEW  /  FIRST TEAM", "LEAGUE POINTS", "MATCH RECORD",
                      "RECENT RESULTS", "FOOTBALL WIRE"):
            self.assertIn(token, APP)

if __name__ == "__main__":
    unittest.main()
