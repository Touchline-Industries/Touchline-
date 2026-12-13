"""Difficulty presets for career progression and world simulation."""
from dataclasses import dataclass

@dataclass(frozen=True)
class GameMode:
    key: str
    name: str
    description: str
    hiring_multiplier: float
    reputation_gain_multiplier: float
    board_patience_multiplier: float
    crisis_frequency_multiplier: float

GAME_MODES = {
    "balanced": GameMode("balanced", "Balanced", "A fair climb with meaningful setbacks and regular opportunities.", 1.0, 1.0, 1.0, 1.0),
    "challenging": GameMode("challenging", "Challenging", "Fewer easy openings, slower reputation growth, and less patient boards.", 0.78, 0.82, 0.82, 1.12),
    "hardcore": GameMode("hardcore", "Hardcore", "A demanding long-term career. Jobs are scarce, progress is slow, and mistakes can derail your career.", 0.48, 0.58, 0.58, 1.30),
}

def get_game_mode(key: str) -> GameMode:
    return GAME_MODES.get(key, GAME_MODES["balanced"])
