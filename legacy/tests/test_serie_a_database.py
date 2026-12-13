import unittest
from football_manager.core.club_database import load_serie_a_database, get_club_record, get_club_squad
from football_manager.core.game_state import GameState
from football_manager.core.squad import ensure_squad

class SerieADatabaseTests(unittest.TestCase):
    def test_database_contains_twenty_clubs_and_531_players(self):
        db = load_serie_a_database()
        self.assertEqual(db['club_count'], 20)
        self.assertEqual(db['player_count'], 531)
        self.assertEqual(sum(c['player_count'] for c in db['clubs']), 531)

    def test_ea_fc_licensing_aliases_resolve_to_real_clubs(self):
        self.assertEqual(get_club_record('Bergamo Calcio')['name'], 'Atalanta')
        self.assertEqual(get_club_record('Latium')['name'], 'Lazio')
        self.assertEqual(get_club_record('Lombardia FC')['name'], 'Inter')
        self.assertEqual(get_club_record('Milano FC')['name'], 'AC Milan')

    def test_squad_loader_uses_real_players_for_serie_a_club(self):
        state = GameState(current_club='Juventus')
        ensure_squad(state)
        self.assertEqual(len(state.squad), 26)
        self.assertTrue(state.squad[0]['id'].startswith('eafc26_'))
        self.assertNotIn('Squad Player', state.squad[0]['name'])

if __name__ == '__main__':
    unittest.main()
