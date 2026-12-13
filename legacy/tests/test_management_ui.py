import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LAPTOP = (ROOT / "football_manager" / "ui" / "pages" / "laptop.py").read_text(encoding="utf-8")
ENGINE_APP = (ROOT / "football_manager" / "engine3d" / "app.py").read_text(encoding="utf-8")
STYLES = (ROOT / "football_manager" / "ui" / "styles.py").read_text(encoding="utf-8")

class ManagementUITests(unittest.TestCase):
    def test_management_navigation_has_expected_sections(self):
        for label in ("Overview", "Squad & team", "Tactics", "Fixtures", "Match centre", "Recruitment", "Inbox", "Football news", "Assignments"):
            self.assertIn(label, LAPTOP)

    def test_overview_dashboard_shows_club_and_match_context(self):
        for token in ("def _overview_view", "def _refresh_overview", "RECENT RESULTS", "CLUB & WORLD NEWS", "NEXT FIXTURE", "RECENT FORM"):
            self.assertIn(token, LAPTOP)

    def test_navigation_maps_to_correct_workspace_pages(self):
        self.assertIn("page_order = [0, 6, 7, 5, 8, 1, 2, 3, 4]", LAPTOP)

    def test_youth_academy_has_a_real_laptop_navigation_route(self):
        self.assertIn('("academy", "Academy")', ENGINE_APP)
        self.assertIn('elif tab=="academy": self._draw_academy()', ENGINE_APP)
        for token in ("def _draw_academy", "def run_youth_training", "def recommend_youth_player",
                      '"youth_matches":"Youth league"', 'elif tab=="youth_matches": self._draw_youth_matches()',
                      "def _draw_youth_matches", "def _draw_youth_team_sheet", "EDIT STARTING XI"):
            self.assertIn(token, ENGINE_APP)

    def test_youth_pathways_workspace_is_reachable_and_has_all_actions(self):
        for token in ('"youth_pathways":"Player pathways"',
                      'elif tab=="youth_pathways": self._draw_youth_pathways()',
                      'def _draw_youth_pathways', 'PLAYER PATHWAYS  →',
                      'REQUEST FIRST-TEAM TRAINING', 'PROPOSE SIX-WEEK LOAN',
                      'def offer_youth_contract', 'def cycle_youth_pathway'):
            self.assertIn(token, ENGINE_APP)

    def test_new_management_theme_has_clear_hierarchy(self):
        for token in ("#fmHero", "#fmMetric", "#fmPanel", "#6dbb83", "font-size: 31px"):
            self.assertIn(token, STYLES)

    def test_youth_scouting_and_history_workspaces_are_reachable(self):
        self.assertIn('("youth_scouting", "Scouting network")', ENGINE_APP)
        self.assertIn('("youth_history", "Player history")', ENGINE_APP)
        self.assertIn('def _draw_youth_scouting(self):', ENGINE_APP)
        self.assertIn('def _draw_youth_history(self):', ENGINE_APP)
        self.assertIn('INVITE TO THREE-DAY TRIAL', ENGINE_APP)
        self.assertIn('YOUTH_SCOUT_REGIONS["international"]', ENGINE_APP)
        self.assertIn('PLAYER CAREER TIMELINE', ENGINE_APP)
        self.assertIn('players[:24]', ENGINE_APP)
        self.assertIn('page_size = 8', ENGINE_APP)
        self.assertIn('def change_youth_scout_page(self, delta):', ENGINE_APP)

if __name__ == "__main__":
    unittest.main()
