import unittest
from football_manager.core.club_database import load_premier_league_database, get_club_record, get_club_squad
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class PremierLeagueDatabaseTests(unittest.TestCase):
    def test_database_contains_twenty_clubs_and_540_players(self):
        db = load_premier_league_database()
        self.assertEqual(db['club_count'], 20)
        self.assertEqual(db['player_count'], 540)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 540)

    def test_club_lookup_handles_common_aliases(self):
        self.assertEqual(get_club_record('Man Utd')['name'], 'Manchester United')
        self.assertEqual(get_club_record('Spurs')['name'], 'Tottenham Hotspur')

    def test_squad_loader_uses_real_players_for_premier_league_club(self):
        state = GameState(current_club='Liverpool')
        ensure_squad(state)
        self.assertEqual(len(state.squad), 28)
        self.assertEqual(state.squad[0]['name'], 'Mohamed Salah')
        self.assertTrue(state.squad[0]['id'].startswith('eafc26_'))

    def test_old_generic_placeholder_squad_is_upgraded(self):
        state = GameState(current_club='Arsenal', squad=[{'id':'squad_01','name':'Squad Player 01','position':'GK','overall':60}])
        ensure_squad(state)
        self.assertEqual(len(state.squad), 24)
        self.assertNotIn('Squad Player 01', [p['name'] for p in state.squad])

    def test_user_edited_roster_is_preserved(self):
        custom = [{'id':'custom_1','name':'My Created Player','position':'ST','overall':70}]
        state = GameState(current_club='Arsenal', squad=custom)
        ensure_squad(state)
        self.assertEqual(state.squad[0]['name'], 'My Created Player')

if __name__ == '__main__':
    unittest.main()
