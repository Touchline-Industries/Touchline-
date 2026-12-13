import unittest
from unittest.mock import patch
from football_manager.core.game_state import GameState
from football_manager.core.career import CareerService
from football_manager.core.squad import ensure_squad

class ManagerRecommendationTests(unittest.TestCase):
    def setUp(self):
        self.state = GameState(manager_name="Test Manager", current_job_id="job_1",
                               current_job_title="Assistant Manager", current_club="Northbridge FC")

    def test_manager_does_not_hear_proposals_without_a_poor_run(self):
        self.state.matches = [{"result":"W"},{"result":"D"},{"result":"W"}]
        result = CareerService.recommend_team_sheet(self.state, "4-3-3", "Use width")
        self.assertEqual(result["status"], "closed")
        self.assertEqual(self.state.team_sheet_recommendations, [])

    def test_manager_contact_opens_after_poor_run(self):
        self.state.matches = [{"result":"L"},{"result":"L"},{"result":"D"},{"result":"L"}]
        can_contact, _ = CareerService.manager_listening_window(self.state)
        self.assertTrue(can_contact)
        with patch("football_manager.core.career.random.randint", return_value=100):
            result = CareerService.recommend_team_sheet(self.state, "4-2-3-1", "Protect the centre")
        self.assertEqual(result["status"], "declined")
        self.assertEqual(self.state.team_sheet_recommendations[0]["formation"], "4-2-3-1")


    def test_heard_recommendation_stores_the_actual_starting_eleven(self):
        self.state.matches = [{"result":"L"},{"result":"L"},{"result":"L"}]
        self.state.reputation = 100; self.state.experience = 100; self.state.tasks_completed = 20
        ensure_squad(self.state)
        with patch("football_manager.core.career.random.randint", return_value=1):
            CareerService.recommend_team_sheet(self.state, "4-3-3", "Use the strongest available XI")
        proposal=self.state.team_sheet_recommendations[-1]
        self.assertEqual(len(proposal["starting_xi"]),11)
        self.assertTrue(proposal["captain"])

    def test_manager_may_agree_to_review_a_proposal(self):
        self.state.matches = [{"result":"L"},{"result":"L"},{"result":"L"}]
        self.state.reputation = 100
        self.state.experience = 100
        self.state.tasks_completed = 20
        with patch("football_manager.core.career.random.randint", return_value=1):
            result = CareerService.recommend_team_sheet(self.state, "3-5-2", "Overload the wide channels")
        self.assertEqual(result["status"], "heard")
        self.assertTrue(self.state.manager_contact_log)

if __name__ == "__main__": unittest.main()
