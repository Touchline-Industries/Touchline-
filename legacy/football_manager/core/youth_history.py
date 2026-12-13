"""Per-player academy timeline helpers."""
from __future__ import annotations
from copy import deepcopy
from typing import Any


def record_player_history(player: dict[str, Any], state: Any, kind: str, title: str,
                          detail: str, metrics: dict[str, Any] | None = None) -> dict[str, Any]:
    """Append a compact, serializable career event to a youth player's timeline."""
    history = player.setdefault("career_history", [])
    if not isinstance(history, list):
        history = []
        player["career_history"] = history
    event = {
        "day": int(getattr(state, "day", 0)),
        "date": str(getattr(state, "current_date", "")),
        "kind": str(kind),
        "title": str(title),
        "detail": str(detail),
    }
    if metrics:
        event["metrics"] = deepcopy(metrics)
    history.append(event)
    player["career_history"] = history[-120:]
    return event
