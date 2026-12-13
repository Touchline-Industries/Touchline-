import unittest
from unittest.mock import patch
from football_manager.core.career import CareerService, OPENINGS
from football_manager.core.game_state import GameState

class CareerServiceTests(unittest.TestCase):
    def test_profile_validation(self):
        self.assertIsNotNone(CareerService.validate_profile('', 24, 'Saudi Arabia'))
        self.assertIsNotNone(CareerService.validate_profile('Alex', 15, 'Saudi Arabia'))
        self.assertIsNotNone(CareerService.validate_profile('Alex', 24, ''))
        self.assertIsNone(CareerService.validate_profile('Alex', 24, 'Saudi Arabia'))

    def test_application_is_recorded_and_cannot_be_repeated(self):
        state = GameState(manager_name='Alex', manager_age=24, manager_country='Saudi Arabia')
        opening = OPENINGS[0]
        CareerService.apply(state, opening)
        result = CareerService.apply(state, opening)
        self.assertEqual(result['status'], 'already_applied')
        self.assertEqual(len(state.applications), 1)

    def test_interview_invitation_can_be_accepted(self):
        state = GameState(manager_name='Alex', manager_age=24, manager_country='Saudi Arabia')
        opening = OPENINGS[0]
        state.applications.append({'job_id': opening.id, 'club': opening.club, 'role': opening.role, 'status': 'offer'})
        CareerService.accept_offer(state, opening)
        self.assertEqual(state.current_job_id, opening.id)
        self.assertEqual(state.current_club, opening.club)
        self.assertEqual(state.applications[0]['status'], 'accepted')

    def test_old_save_schema_migrates(self):
        state = GameState.from_dict({'manager_name': 'Alex', 'schema_version': 1})
        self.assertEqual(state.manager_name, 'Alex')
        self.assertEqual(state.schema_version, 11)
        self.assertEqual(state.manager_age, 0)

    def test_application_reply_is_delayed_then_call_then_offer(self):
        state = GameState(manager_name='Alex', manager_age=24, manager_country='Saudi Arabia')
        opening = OPENINGS[0]
        # First roll succeeds; second roll schedules a two-day response.
        with patch('football_manager.core.career.random.randint', side_effect=[1, 2]):
            result = CareerService.apply(state, opening)
        self.assertEqual(result['status'], 'pending')
        self.assertEqual(state.applications[0]['status'], 'pending')
        self.assertEqual(CareerService.advance_days(state, 1), [])
        self.assertEqual(state.pending_call_id, None)
        self.assertIn('call', CareerService.advance_days(state, 1))
        self.assertIsNotNone(state.pending_call_id)
        answered = CareerService.answer_call(state)
        self.assertEqual(answered['status'], 'offer')
        self.assertEqual(state.applications[0]['status'], 'offer')
        CareerService.accept_offer(state, opening)
        self.assertEqual(state.current_club, opening.club)
        self.assertIsNotNone(state.current_task)

    def test_task_completion_changes_reputation_and_experience(self):
        state = GameState(manager_name='Alex', manager_age=24, manager_country='Saudi Arabia')
        opening = OPENINGS[0]
        state.applications.append({'job_id': opening.id, 'club': opening.club, 'role': opening.role, 'status': 'offer'})
        CareerService.accept_offer(state, opening)
        old_rep, old_xp = state.reputation, state.experience
        result = CareerService.complete_task(state, 0)
        self.assertEqual(result['status'], 'completed')
        self.assertGreater(state.reputation, old_rep)
        self.assertGreater(state.experience, old_xp)
        self.assertEqual(state.tasks_completed, 1)
        self.assertEqual(state.day, 1, "Completing a task should automatically advance one day.")
        self.assertIsNone(state.current_task, "A fresh task should be held during cooldown.")
        self.assertEqual(state.task_cooldown_until_day, 3)
        CareerService.advance_days(state, 1)
        self.assertIsNone(state.current_task)
        CareerService.advance_days(state, 1)
        self.assertIsNotNone(state.current_task, "A new task should unlock when the cooldown expires.")

    def test_crisis_event_activates_temporary_window(self):
        state = GameState(manager_name='Alex', manager_age=24, manager_country='Saudi Arabia')
        with patch('football_manager.core.career.random.random', side_effect=[0.0, 0.0]):
            CareerService.advance_days(state, 1)
        self.assertGreaterEqual(state.crisis_until_day, state.day)
        self.assertTrue(any(e['kind'] == 'crisis' for e in state.events))

    def test_promotion_requires_progress_and_updates_role(self):
        state = GameState(current_job_id='job_001', current_job_title='Kit Manager', current_club='Oldham Athletic', reputation=20, experience=13, tasks_completed=5, qualifications=['Football Operations Certificate'])
        self.assertTrue(CareerService.promotion_available(state))
        result = CareerService.promote(state)
        self.assertEqual(result['status'], 'promoted')
        self.assertEqual(state.current_job_title, 'Head of Kit & Equipment')

if __name__ == '__main__':
    unittest.main()
