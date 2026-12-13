"""Unit tests for the initial save system."""

import tempfile
import unittest
from pathlib import Path

from football_manager.core.game_state import GameState
from football_manager.core.save_manager import SaveManager


class SaveManagerTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp_dir = tempfile.TemporaryDirectory()
        self.manager = SaveManager(Path(self.temp_dir.name))

    def tearDown(self) -> None:
        self.temp_dir.cleanup()

    def test_save_and_load_round_trip(self) -> None:
        original = GameState(
            manager_name="Alex Manager",
            club_id="club_001",
            season="2026/27",
            current_date="2026-07-01",
        )
        self.manager.save("career_one", original)
        loaded = self.manager.load("career_one")
        self.assertEqual(loaded, original)

    def test_save_name_rejects_path_traversal(self) -> None:
        with self.assertRaises(ValueError):
            self.manager.save("../outside", GameState())

    def test_missing_save_raises_clear_error(self) -> None:
        with self.assertRaises(FileNotFoundError):
            self.manager.load("missing")

    def test_list_saves(self) -> None:
        self.manager.save("second", GameState())
        self.manager.save("first", GameState())
        self.assertEqual(self.manager.list_saves(), ["first", "second"])


if __name__ == "__main__":
    unittest.main()
