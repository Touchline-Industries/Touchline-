"""Career calendar and scheduled fixture processing.

The career date is the simulation clock. Every call to advance_days moves one
calendar day and processes every event scheduled for that date exactly once.
"""
from __future__ import annotations

from datetime import date, timedelta
from typing import Any


# These are the real clubs already used by the prototype's recruitment data.
# A small provisional schedule is used until the full league database arrives.
OPPONENTS = [
    "York City", "FC Schalke 04", "Real Zaragoza", "US Triestina Calcio",
    "FC Sochaux-Montbéliard", "Deportivo de La Coruña", "Rot-Weiss Essen",
    "Oldham Athletic",
]


class WorldCalendar:
    @staticmethod
    def ensure_schedule(state: Any, count: int = 12) -> list[dict]:
        """Ensure an employed career has a usable upcoming fixture schedule."""
        if not getattr(state, "current_job_id", None):
            return list(getattr(state, "fixtures", []) or [])
        fixtures = getattr(state, "fixtures", None)
        if fixtures is None:
            state.fixtures = []
            fixtures = state.fixtures
        # Normalize old/incomplete fixture objects without discarding results.
        for index, fixture in enumerate(fixtures):
            fixture.setdefault("id", f"fixture_{index + 1}")
            fixture.setdefault("played", False)
            fixture.setdefault("home", index % 2 == 0)
            fixture.setdefault("opponent_rating", 60)
        pending = [f for f in fixtures if not f.get("played")]
        if pending:
            # Academy fixtures share the same date but use their own league table
            # and match engine. Keep the two competition schedules independent.
            if getattr(state, "youth_squad", None):
                from football_manager.core.youth_competition import YouthCompetitionService
                YouthCompetitionService.ensure_schedule(state)
            return fixtures
        try:
            start = date.fromisoformat(state.current_date)
        except (TypeError, ValueError):
            start = date(2026, 7, 1)
        # Keep the prototype season deliberately compact and legible: 12
        # matchdays, normally one per week, with home/away balance.
        opponents = [name for name in OPPONENTS if name != state.current_club]
        if not opponents:
            opponents = OPPONENTS[:]
        base_index = len(fixtures)
        for i in range(count):
            round_no = i + 1
            opponent = opponents[(base_index + i) % len(opponents)]
            state.fixtures.append({
                "id": f"fixture_{base_index + round_no}",
                "date": (start + timedelta(days=4 + i * 7)).isoformat(),
                "opponent": opponent,
                "opponent_rating": 58 + ((base_index + i * 3) % 9),
                "home": (base_index + i) % 2 == 0,
                "played": False,
                "result": None,
            })
        if getattr(state, "youth_squad", None):
            from football_manager.core.youth_competition import YouthCompetitionService
            YouthCompetitionService.ensure_schedule(state)
        return state.fixtures

    @staticmethod
    def process_current_day(state: Any) -> list[dict]:
        """Simulate all fixtures due on or before the current career date."""
        if not getattr(state, "current_job_id", None):
            return []
        WorldCalendar.ensure_schedule(state)
        try:
            current = date.fromisoformat(state.current_date)
        except (TypeError, ValueError):
            return []

        from football_manager.core.matches import MatchEngine

        processed = []
        for fixture in state.fixtures:
            if fixture.get("played"):
                continue
            try:
                fixture_date = date.fromisoformat(fixture.get("date", ""))
            except (TypeError, ValueError):
                continue
            if fixture_date <= current:
                result = MatchEngine.simulate_calendar_fixture(state, fixture)
                if result.get("status") == "played":
                    processed.append(result)

        # Youth league matchdays are a separate competition. Each matchday
        # processes all four fixtures so the academy table remains complete.
        if getattr(state, "youth_squad", None):
            from football_manager.core.youth_competition import YouthCompetitionService
            youth_results = YouthCompetitionService.process_current_day(state)
            processed.extend(youth_results)
        return processed

    @staticmethod
    def entries(state: Any) -> dict[str, list[str]]:
        """Return all visible calendar markers grouped by ISO date."""
        entries: dict[str, list[str]] = {}
        for fixture in getattr(state, "fixtures", []) or []:
            event_date = fixture.get("date")
            if not event_date:
                continue
            opponent = fixture.get("opponent", "Unknown opponent")
            side = "vs" if fixture.get("home", True) else "at"
            if fixture.get("played"):
                result = fixture.get("result") or f"{fixture.get('score_for', 0)}-{fixture.get('score_against', 0)}"
                marker = f"RESULT  ·  {side} {opponent}  ·  {result}"
            else:
                marker = f"FIXTURE  ·  {side} {opponent}"
            entries.setdefault(event_date, []).append(marker)

        for application in getattr(state, "applications", []) or []:
            if application.get("status") == "pending":
                try:
                    delta = int(application.get("response_day", state.day)) - int(state.day)
                    due = (date.fromisoformat(state.current_date) + timedelta(days=delta)).isoformat()
                    entries.setdefault(due, []).append(f"RECRUITMENT  ·  Reply from {application.get('club', 'Club')}")
                except (TypeError, ValueError):
                    pass

        for proposal in getattr(state, "youth_promotions", []) or []:
            if proposal.get("status") == "pending":
                try:
                    delta = int(proposal.get("response_day", state.day)) - int(state.day)
                    due = (date.fromisoformat(state.current_date) + timedelta(days=delta)).isoformat()
                    entries.setdefault(due, []).append(f"ACADEMY  ·  Promotion decision for {proposal.get('player_name', 'prospect')}")
                except (TypeError, ValueError):
                    pass

        # Academy-to-senior opportunities are visible career appointments too.
        for field_name, label, date_key in (
            ("youth_training_invites", "SENIOR TRAINING DECISION", "response_day"),
            ("youth_loans", "LOAN DECISION", "response_day"),
            ("youth_contract_offers", "CONTRACT DECISION", "response_day"),
        ):
            for request in getattr(state, field_name, []) or []:
                if request.get("status") != "pending":
                    continue
                try:
                    delta = int(request.get(date_key, state.day)) - int(state.day)
                    due = (date.fromisoformat(state.current_date) + timedelta(days=delta)).isoformat()
                    entries.setdefault(due, []).append(
                        f"ACADEMY  ·  {label}: {request.get('player_name', 'prospect')}"
                    )
                except (TypeError, ValueError):
                    pass

        # Academy recruitment has its own due dates on the shared career clock.
        for assignment in getattr(state, "youth_scout_assignments", []) or []:
            if assignment.get("status") == "pending":
                try:
                    delta = int(assignment.get("response_day", state.day)) - int(state.day)
                    due = (date.fromisoformat(state.current_date) + timedelta(days=delta)).isoformat()
                    entries.setdefault(due, []).append(
                        f"ACADEMY  ·  Scouting report: {assignment.get('region_label', 'regional network')}"
                    )
                except (TypeError, ValueError):
                    pass
        for trial in getattr(state, "youth_trial_invites", []) or []:
            if trial.get("status") == "pending":
                try:
                    delta = int(trial.get("response_day", state.day)) - int(state.day)
                    due = (date.fromisoformat(state.current_date) + timedelta(days=delta)).isoformat()
                    entries.setdefault(due, []).append(f"ACADEMY  ·  Trial decision: {trial.get('candidate_name', 'prospect')}")
                except (TypeError, ValueError):
                    pass

        for loan in getattr(state, "youth_loans", []) or []:
            if loan.get("status") == "active" and loan.get("end_day") is not None:
                try:
                    delta = int(loan["end_day"]) - int(state.day)
                    due = (date.fromisoformat(state.current_date) + timedelta(days=delta)).isoformat()
                    entries.setdefault(due, []).append(f"ACADEMY  ·  Loan return: {loan.get('player_name', 'prospect')}")
                except (TypeError, ValueError):
                    pass

        for player in getattr(state, "youth_squad", []) or []:
            contract = player.get("contract") or {}
            if contract.get("status") == "active" and contract.get("end_day") is not None:
                try:
                    delta = int(contract["end_day"]) - int(state.day)
                    due = (date.fromisoformat(state.current_date) + timedelta(days=delta)).isoformat()
                    entries.setdefault(due, []).append(f"ACADEMY  ·  Contract expiry: {player.get('name', 'prospect')}")
                except (TypeError, ValueError):
                    pass

        for fixture in getattr(state, "youth_fixtures", []) or []:
            if not fixture.get("is_user_match"):
                continue
            event_date = fixture.get("date")
            if not event_date:
                continue
            home = fixture.get("home_id") == "".join(ch.lower() if ch.isalnum() else "_" for ch in getattr(state, "youth_team_name", "")).strip("_")
            opponent = fixture.get("away_team") if home else fixture.get("home_team")
            if fixture.get("played"):
                marker = f"YOUTH RESULT  ·  {'vs' if home else 'at'} {opponent}  ·  {fixture.get('result', '')}"
            else:
                marker = f"YOUTH FIXTURE  ·  {'vs' if home else 'at'} {opponent}"
            entries.setdefault(event_date, []).append(marker)

        if getattr(state, "current_job_id", None):
            if getattr(state, "task_cooldown_until_day", 0) > getattr(state, "day", 0):
                try:
                    due = (date.fromisoformat(state.current_date) + timedelta(
                        days=state.task_cooldown_until_day - state.day)).isoformat()
                    entries.setdefault(due, []).append("CAREER  ·  Next assignment available")
                except (TypeError, ValueError):
                    pass
        return entries
