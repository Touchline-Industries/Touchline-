import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SOURCE=(ROOT/"football_manager/ui/pages/laptop.py").read_text(encoding="utf-8")
class TaskMinigameTests(unittest.TestCase):
    def test_role_specific_timed_typing_challenges_exist(self):
        for kind in ("kit","logistics","scouting","analysis","coaching"):
            self.assertIn(f'"{kind}": [', SOURCE)
        self.assertIn("Mohamed Salah", SOURCE)
        self.assertIn("Virgil van Dijk", SOURCE)
        self.assertIn("self._mini_timer.start()", SOURCE)
        self.assertIn("SequenceMatcher", SOURCE)
        self.assertIn("WPM", SOURCE)
    def test_manager_proposal_ui_is_present(self):
        self.assertIn("Contact manager with team-sheet proposal", SOURCE)
        self.assertIn("CareerService.recommend_team_sheet", SOURCE)
if __name__ == "__main__": unittest.main()
