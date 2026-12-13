"""Serializable top-level career state with backwards-compatible migrations."""
from dataclasses import asdict, dataclass, field
from typing import Any

SAVE_SCHEMA_VERSION = 11

@dataclass
class GameState:
    manager_name: str = ""
    manager_age: int = 0
    manager_country: str = ""
    game_mode: str = "balanced"
    current_job_id: str | None = None
    current_job_title: str = ""
    current_club: str = ""
    applications: list[dict[str, Any]] = field(default_factory=list)
    club_id: str | None = None
    season: str = "2026/27"
    current_date: str = "2026-07-01"
    day: int = 0
    reputation: int = 0
    popularity: int = 0
    experience: int = 0
    qualifications: list[str] = field(default_factory=list)
    contacts: list[str] = field(default_factory=list)
    inbox: list[dict[str, Any]] = field(default_factory=list)
    calls: list[dict[str, Any]] = field(default_factory=list)
    events: list[dict[str, Any]] = field(default_factory=list)
    news: list[dict[str, Any]] = field(default_factory=list)
    tasks_completed: int = 0
    current_task: dict[str, Any] | None = None
    task_cooldown_until_day: int = 0
    fixtures: list[dict[str, Any]] = field(default_factory=list)
    pending_call_id: str | None = None
    salary: int = 0
    morale: int = 50
    fatigue: int = 0
    crisis_until_day: int = -1
    matches: list[dict[str, Any]] = field(default_factory=list)
    matches_played: int = 0
    wins: int = 0
    draws: int = 0
    losses: int = 0
    league_points: int = 0
    selected_tactic: str = "balanced"
    manager_contact_log: list[dict[str, Any]] = field(default_factory=list)
    team_sheet_recommendations: list[dict[str, Any]] = field(default_factory=list)
    last_minigame_result: dict[str, Any] = field(default_factory=dict)
    goals_for: int = 0
    goals_against: int = 0
    squad: list[dict[str, Any]] = field(default_factory=list)
    team_sheet: dict[str, Any] = field(default_factory=dict)
    tactics: dict[str, Any] = field(default_factory=dict)
    tactical_familiarity: dict[str, float] = field(default_factory=dict)
    last_match_report: dict[str, Any] = field(default_factory=dict)
    youth_team_name: str = ""
    youth_squad: list[dict[str, Any]] = field(default_factory=list)
    youth_training: dict[str, Any] = field(default_factory=dict)
    youth_history: list[dict[str, Any]] = field(default_factory=list)
    youth_promotions: list[dict[str, Any]] = field(default_factory=list)
    youth_budget: int = 12000
    youth_fixtures: list[dict[str, Any]] = field(default_factory=list)
    youth_standings: list[dict[str, Any]] = field(default_factory=list)
    youth_team_sheet: dict[str, Any] = field(default_factory=dict)
    youth_matches: list[dict[str, Any]] = field(default_factory=list)
    youth_last_match_report: dict[str, Any] = field(default_factory=dict)
    youth_competition_season: str = ""
    youth_competition_season_number: int = 1
    youth_competition_completed: bool = False
    youth_training_invites: list[dict[str, Any]] = field(default_factory=list)
    youth_loans: list[dict[str, Any]] = field(default_factory=list)
    youth_contract_offers: list[dict[str, Any]] = field(default_factory=list)
    youth_pathway_history: list[dict[str, Any]] = field(default_factory=list)
    youth_scout_assignments: list[dict[str, Any]] = field(default_factory=list)
    youth_scout_reports: list[dict[str, Any]] = field(default_factory=list)
    youth_trial_invites: list[dict[str, Any]] = field(default_factory=list)
    youth_scouting_cooldown_until_day: int = 0
    youth_scouting_region: str = "local"
    schema_version: int = SAVE_SCHEMA_VERSION

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)

    @classmethod
    def from_dict(cls, payload: dict[str, Any]) -> "GameState":
        if not isinstance(payload, dict):
            raise TypeError("Save data must be a JSON object.")
        version = payload.get("schema_version", 1)
        if not isinstance(version, int) or version < 1 or version > SAVE_SCHEMA_VERSION:
            raise ValueError(f"Unsupported save schema version: {version}.")
        allowed = set(cls.__dataclass_fields__)
        filtered = {key: value for key, value in payload.items() if key in allowed}
        filtered["schema_version"] = SAVE_SCHEMA_VERSION
        return cls(**filtered)
