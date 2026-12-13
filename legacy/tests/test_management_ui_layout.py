import ast
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = (ROOT / "football_manager" / "engine3d" / "app.py").read_text(encoding="utf-8")
CONFIG = (ROOT / "football_manager" / "config.py").read_text(encoding="utf-8")

class ManagementUILayoutTests(unittest.TestCase):
    def test_engine_source_parses(self):
        ast.parse(APP)

    def test_release_version_is_current(self):
        self.assertIn('APP_VERSION = "0.11.3"', CONFIG)
        self.assertIn("Touchline 0.9.1 | Football Career", APP)

    def test_grouped_fifa_style_navigation_keeps_all_workspaces(self):
        for token in ('("overview", "Overview")', '("academy", "Academy")',
                      '("youth_xi", "Youth team")', '("youth_pathways", "Player pathways")',
                      '("youth_matches", "Youth league")', '("matchday", "Match centre")',
                      '("calendar", "Calendar")', '("vacancies", "Career roles")',
                      '("inbox", "Inbox")', '("task", "Assignments")'):
            self.assertIn(token, APP)

    def test_shell_has_brand_club_header_and_workspace_surface(self):
        for token in ("CAREER MODE", "CLUB", "MATCHES", "WORKSPACE", "TOUCHLINE  /  CLUB WORKSPACE"):
            self.assertIn(token, APP)

    def test_ui_has_accessible_minimum_typography(self):
        self.assertIn("text_scale=max(.024, scale * 1.72)", APP)
        self.assertIn("text_scale=max(.027, scale * 1.70)", APP)

if __name__ == "__main__":
    unittest.main()
