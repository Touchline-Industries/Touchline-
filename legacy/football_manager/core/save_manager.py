"""Small, versioned JSON save manager with atomic writes."""

import json
import re
from pathlib import Path
from typing import Any

from football_manager.core.game_state import GameState


class SaveManager:
    """Read and write campaign saves inside a designated directory."""

    def __init__(self, save_dir: Path) -> None:
        self.save_dir = Path(save_dir)
        self.save_dir.mkdir(parents=True, exist_ok=True)

    def _path_for(self, save_name: str) -> Path:
        """Validate a save name and return its JSON path."""
        cleaned = save_name.strip()
        if not cleaned or not re.fullmatch(r"[A-Za-z0-9_-]{1,40}", cleaned):
            raise ValueError("Save names may contain 1-40 letters, numbers, underscores, or hyphens.")
        return self.save_dir / f"{cleaned}.json"

    def save(self, save_name: str, state: GameState) -> Path:
        """Write a save safely, replacing the target only after a full write."""
        target = self._path_for(save_name)
        temporary = target.with_suffix(".json.tmp")
        try:
            with temporary.open("w", encoding="utf-8") as file:
                json.dump(state.to_dict(), file, indent=2, ensure_ascii=False)
                file.flush()
            temporary.replace(target)
        finally:
            if temporary.exists():
                temporary.unlink()
        return target

    def load(self, save_name: str) -> GameState:
        """Load a save and validate its schema."""
        path = self._path_for(save_name)
        if not path.is_file():
            raise FileNotFoundError(f"Save file not found: {path.name}")
        with path.open("r", encoding="utf-8") as file:
            payload: Any = json.load(file)
        return GameState.from_dict(payload)

    def list_saves(self) -> list[str]:
        """Return save names without their .json suffix."""
        return sorted(path.stem for path in self.save_dir.glob("*.json") if path.is_file())
