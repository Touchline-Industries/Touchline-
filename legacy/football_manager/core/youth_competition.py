"""Youth league scheduling, match simulation and player performance records.

The seven opposing academies are provisional simulation clubs until a verified
real-world youth competition database is bundled. The user's own academy roster
is the persistent editable squad created by YouthAcademyService.
"""
from __future__ import annotations

from datetime import date, timedelta
import random
from typing import Any

from football_manager.core.youth_academy import YouthAcademyService, can_view_academy
from football_manager.core.youth_history import record_player_history

PROVISIONAL_OPPONENTS = [
    ("northbridge_u18", "Northbridge U18", 52),
    ("westmoor_u18", "Westmoor Academy U18", 55),
    ("riverside_u18", "Riverside Athletic U18", 50),
    ("harbour_u18", "Harbour Town U18", 57),
    ("kingsfield_u18", "Kingsfield U18", 53),
    ("redbridge_u18", "Redbridge Academy U18", 49),
    ("eastvale_u18", "Eastvale United U18", 56),
]


def _clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def _team_id(name: str) -> str:
    return "".join(ch.lower() if ch.isalnum() else "_" for ch in name).strip("_")


def _empty_table_row(team_id: str, team: str, rating: int = 52, is_user: bool = False) -> dict[str, Any]:
    return {
        "team_id": team_id, "team": team, "rating": int(rating), "is_user": bool(is_user),
        "played": 0, "won": 0, "drawn": 0, "lost": 0,
        "goals_for": 0, "goals_against": 0, "goal_difference": 0, "points": 0,
    }


class YouthCompetitionService:
    """A compact eight-team academy league linked to the main career clock."""

    @staticmethod
    def ensure(state: Any) -> bool:
        if not getattr(state, "youth_squad", None) or not can_view_academy(state):
            return False
        for player in state.youth_squad:
            player.setdefault("youth_appearances", 0)
            player.setdefault("youth_starts", 0)
            player.setdefault("youth_goals", 0)
            player.setdefault("youth_assists", 0)
            player.setdefault("youth_average_rating", 0.0)
            player.setdefault("youth_minutes", 0)
            player.setdefault("youth_match_form", 0.0)
        if not isinstance(getattr(state, "youth_team_sheet", None), dict):
            state.youth_team_sheet = {}
        state.youth_team_sheet.setdefault("formation", "4-3-3")
        state.youth_team_sheet.setdefault("mentality", "Balanced")
        state.youth_team_sheet.setdefault("style", "Balanced")
        if not isinstance(getattr(state, "youth_fixtures", None), list):
            state.youth_fixtures = []
        if not isinstance(getattr(state, "youth_standings", None), list):
            state.youth_standings = []
        if not isinstance(getattr(state, "youth_matches", None), list):
            state.youth_matches = []
        if not isinstance(getattr(state, "youth_competition_season", None), str):
            state.youth_competition_season = str(getattr(state, "season", "2026/27"))
        if not hasattr(state, "youth_competition_completed"):
            state.youth_competition_completed = False
        YouthCompetitionService._ensure_table(state)
        YouthCompetitionService._ensure_lineup(state)
        return True

    @staticmethod
    def _teams(state: Any) -> list[dict[str, Any]]:
        user_name = getattr(state, "youth_team_name", "") or f"{state.current_club} U18"
        user_id = _team_id(user_name) or "user_academy_u18"
        return [{"team_id": user_id, "team": user_name,
                 "rating": YouthCompetitionService.team_strength(state), "is_user": True}] + [
            {"team_id": tid, "team": name, "rating": rating, "is_user": False}
            for tid, name, rating in PROVISIONAL_OPPONENTS
        ]

    @staticmethod
    def _ensure_table(state: Any) -> None:
        teams = YouthCompetitionService._teams(state)
        old = {row.get("team_id"): row for row in (state.youth_standings or []) if isinstance(row, dict)}
        rows = []
        for team in teams:
            row = old.get(team["team_id"], _empty_table_row(**team))
            for key, value in _empty_table_row(**team).items():
                row.setdefault(key, value)
            row["team"] = team["team"]
            row["rating"] = team["rating"]
            row["is_user"] = team["is_user"]
            row["goal_difference"] = int(row.get("goals_for", 0)) - int(row.get("goals_against", 0))
            rows.append(row)
        state.youth_standings = rows
        YouthCompetitionService._sort_table(state)

    @staticmethod
    def _sort_table(state: Any) -> None:
        state.youth_standings.sort(
            key=lambda r: (int(r.get("points", 0)), int(r.get("goal_difference", 0)),
                           int(r.get("goals_for", 0)), int(r.get("won", 0)), r.get("team", "")),
            reverse=True,
        )

    @staticmethod
    def team_strength(state: Any) -> int:
        players = [p for p in (getattr(state, "youth_squad", []) or [])
                   if p.get("status", "academy") == "academy" and int(p.get("injury_days", 0)) <= 0]
        if not players:
            return 45
        values = [float(p.get("overall", 40)) * .68 + float(p.get("fitness", 75)) * .12
                  + float(p.get("morale", 60)) * .08 + float(p.get("youth_match_form", 0)) * 1.2
                  for p in players]
        values.sort(reverse=True)
        return round(sum(values[:11]) / min(11, len(values)))

    @staticmethod
    def _position_group(position: str) -> str:
        pos = str(position).upper()
        if pos == "GK": return "GK"
        if pos in {"CB", "RB", "LB", "FB", "WB"}: return "DEF"
        if pos in {"DM", "CM", "AM", "W", "RW", "LW"}: return "MID"
        return "ATT"

    @staticmethod
    def _ensure_lineup(state: Any) -> None:
        active = [p for p in state.youth_squad if p.get("status", "academy") == "academy"]
        ids = [p.get("id") for p in active]
        had_selection = isinstance(state.youth_team_sheet.get("starters"), list) and bool(state.youth_team_sheet.get("starters"))
        starters = [pid for pid in state.youth_team_sheet.get("starters", []) if pid in ids]
        valid = [p for p in active if p.get("id") in starters]
        if not had_selection:
            YouthCompetitionService.auto_select_lineup(state)
        else:
            # Preserve an intentionally incomplete XI while the coach swaps
            # players. The fixture engine will clearly report that 11 fit
            # starters are required rather than silently replacing choices.
            state.youth_team_sheet["starters"] = [p["id"] for p in valid]
            state.youth_team_sheet.setdefault("formation", "4-3-3")

    @staticmethod
    def auto_select_lineup(state: Any) -> dict[str, Any]:
        if not YouthCompetitionService.ensure_without_lineup(state):
            return {"status": "locked", "message": "The youth squad is not available."}
        pool = [p for p in state.youth_squad if p.get("status", "academy") == "academy"
                and int(p.get("injury_days", 0)) <= 0]
        desired = ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "ATT", "ATT", "ATT"]
        chosen: list[dict[str, Any]] = []
        for group in desired:
            candidates = [p for p in pool if p not in chosen and YouthCompetitionService._position_group(p.get("position", "CM")) == group]
            if not candidates:
                candidates = [p for p in pool if p not in chosen]
            if not candidates:
                break
            chosen.append(max(candidates, key=lambda p: YouthCompetitionService.player_rating(p)))
        if len(chosen) < 11:
            return {"status": "incomplete", "message": f"Only {len(chosen)} fit academy players are available; 11 are required."}
        state.youth_team_sheet["starters"] = [p["id"] for p in chosen]
        state.youth_team_sheet["formation"] = state.youth_team_sheet.get("formation", "4-3-3")
        state.youth_team_sheet["captain"] = chosen[0]["id"]
        state.youth_team_sheet["updated_day"] = int(state.day)
        return {"status": "updated", "message": "The strongest available balanced youth XI has been selected.",
                "starters": list(state.youth_team_sheet["starters"])}

    @staticmethod
    def ensure_without_lineup(state: Any) -> bool:
        if not getattr(state, "youth_squad", None) or not can_view_academy(state):
            return False
        if not isinstance(getattr(state, "youth_team_sheet", None), dict):
            state.youth_team_sheet = {}
        return True

    @staticmethod
    def toggle_starter(state: Any, player_id: str) -> dict[str, Any]:
        if not YouthCompetitionService.ensure_without_lineup(state):
            return {"status": "locked", "message": "Youth team selection is unavailable."}
        player = next((p for p in state.youth_squad if p.get("id") == player_id and p.get("status", "academy") == "academy"), None)
        if not player:
            return {"status": "missing", "message": "That prospect is not available for selection."}
        if int(player.get("injury_days", 0)) > 0:
            return {"status": "injured", "message": f"{player['name']} is injured and cannot be selected."}
        starters = list(state.youth_team_sheet.get("starters", []))
        if player_id in starters:
            if YouthCompetitionService._position_group(player.get("position", "CM")) == "GK":
                selected_keep = [p for p in state.youth_squad if p.get("id") in starters
                                 and YouthCompetitionService._position_group(p.get("position", "CM")) == "GK"]
                if len(selected_keep) <= 1:
                    return {"status": "goalkeeper_required", "message": "Your youth XI must keep at least one goalkeeper."}
            starters.remove(player_id)
        elif len(starters) >= 11:
            return {"status": "full", "message": "Your starting eleven is full. Remove a player first."}
        else:
            starters.append(player_id)
        state.youth_team_sheet["starters"] = starters
        state.youth_team_sheet["updated_day"] = int(state.day)
        return {"status": "updated", "message": f"Starting eleven: {len(starters)}/11."}

    @staticmethod
    def cycle_tactic(state: Any, key: str) -> dict[str, Any]:
        """Cycle a youth-team tactical instruction and persist it in the team sheet."""
        choices = {
            "formation": ["4-3-3", "4-2-3-1", "4-4-2", "3-5-2"],
            "mentality": ["Cautious", "Balanced", "Attacking"],
            "style": ["Balanced", "Possession", "Direct"],
        }
        if key not in choices or not YouthCompetitionService.ensure_without_lineup(state):
            return {"status": "invalid", "message": "That youth-team instruction is unavailable."}
        current = state.youth_team_sheet.get(key, choices[key][0])
        values = choices[key]
        selected = values[(values.index(current) + 1) % len(values)] if current in values else values[0]
        state.youth_team_sheet[key] = selected
        state.youth_team_sheet["updated_day"] = int(state.day)
        return {"status": "updated", "key": key, "value": selected,
                "message": f"Youth {key} set to {selected}."}

    @staticmethod
    def player_rating(player: dict[str, Any]) -> float:
        pos = YouthCompetitionService._position_group(player.get("position", "CM"))
        attrs = player.get("attributes", {}) or {}
        if pos == "GK": key = (float(attrs.get("handling", 35)) + float(attrs.get("reflexes", 35)) + float(attrs.get("positioning", 35))) / 3
        elif pos == "DEF": key = (float(attrs.get("tackling", 35)) + float(attrs.get("marking", 35)) + float(attrs.get("positioning", 35)) + float(attrs.get("strength", 35))) / 4
        elif pos == "MID": key = (float(attrs.get("passing", 35)) + float(attrs.get("decisions", 35)) + float(attrs.get("teamwork", 35)) + float(attrs.get("stamina", 35))) / 4
        else: key = (float(attrs.get("finishing", 35)) + float(attrs.get("pace", 35)) + float(attrs.get("dribbling", 35)) + float(attrs.get("composure", 35))) / 4
        condition = (float(player.get("fitness", 75)) - 70) * .09 + (float(player.get("morale", 60)) - 60) * .035
        form = float(player.get("youth_match_form", 0)) * .75
        return float(player.get("overall", 40)) * .72 + key * .28 + condition + form

    @staticmethod
    def ensure_schedule(state: Any, rounds: int = 14) -> list[dict[str, Any]]:
        if not YouthCompetitionService.ensure(state):
            return list(getattr(state, "youth_fixtures", []) or [])
        fixtures = state.youth_fixtures
        pending = [f for f in fixtures if not f.get("played")]
        if pending:
            return fixtures
        if fixtures:
            # Preserve the completed table and results until the coach
            # explicitly starts the next academy season.
            state.youth_competition_completed = True
            return fixtures
        try:
            start = date.fromisoformat(state.current_date)
        except (TypeError, ValueError):
            start = date(2026, 7, 1)
        if fixtures:
            try:
                latest = max(date.fromisoformat(f["date"]) for f in fixtures)
                start = max(start, latest + timedelta(days=7))
            except (KeyError, ValueError):
                pass
            season_no = int(getattr(state, "youth_competition_season_number", 1)) + 1
        else:
            start += timedelta(days=4)
            season_no = max(1, int(getattr(state, "youth_competition_season_number", 1)))
        state.youth_competition_season_number = season_no
        base_year = start.year
        state.youth_competition_season = f"{base_year}/{str(base_year + 1)[-2:]}  ·  CYCLE {season_no}"
        state.youth_competition_completed = False

        teams = YouthCompetitionService._teams(state)
        # A completed double round-robin starts a fresh table for the next
        # competition season. Career history remains in youth_matches/history.
        if fixtures:
            state.youth_standings = [_empty_table_row(**team) for team in teams]
        rotation = list(teams)
        rounds_first_leg = len(rotation) - 1
        new_fixtures = []
        for round_index in range(rounds_first_leg):
            pairs = []
            for i in range(len(rotation) // 2):
                left, right = rotation[i], rotation[-1 - i]
                if (round_index + i) % 2:
                    home, away = right, left
                else:
                    home, away = left, right
                pairs.append((home, away))
            for leg in (0, 1):
                overall_round = round_index + leg * rounds_first_leg
                match_date = (start + timedelta(days=overall_round * 7)).isoformat()
                for match_index, (first, second) in enumerate(pairs):
                    home, away = (first, second) if leg == 0 else (second, first)
                    user_match = bool(home["is_user"] or away["is_user"])
                    new_fixtures.append({
                        "id": f"youth_{season_no}_r{overall_round+1}_m{match_index+1}",
                        "date": match_date, "round": overall_round + 1,
                        "home_id": home["team_id"], "home_team": home["team"], "home_rating": int(home["rating"]),
                        "away_id": away["team_id"], "away_team": away["team"], "away_rating": int(away["rating"]),
                        "is_user_match": user_match, "played": False, "result": None,
                        "score_home": None, "score_away": None, "match_report": {},
                    })
            rotation = [rotation[0], rotation[-1], *rotation[1:-1]]
        state.youth_fixtures = new_fixtures
        return state.youth_fixtures

    @staticmethod
    def start_next_season(state: Any) -> dict[str, Any]:
        if not YouthCompetitionService.ensure(state):
            return {"status": "locked", "message": "The academy competition is unavailable."}
        if not state.youth_fixtures or not all(f.get("played") for f in state.youth_fixtures):
            return {"status": "in_progress", "message": "Finish the current youth league before starting another season."}
        state.youth_competition_season_number = int(getattr(state, "youth_competition_season_number", 1)) + 1
        state.youth_fixtures = []
        state.youth_standings = [_empty_table_row(**team) for team in YouthCompetitionService._teams(state)]
        state.youth_competition_completed = False
        YouthCompetitionService.ensure_schedule(state)
        state.events.append({"day": int(state.day), "date": state.current_date,
                             "title": "New youth league season", "detail": f"{state.youth_team_name} has entered academy league cycle {state.youth_competition_season_number}.",
                             "kind": "youth_competition"})
        state.events = state.events[-250:]
        return {"status": "started", "message": f"Youth league cycle {state.youth_competition_season_number} has been scheduled."}

    @staticmethod
    def _update_table(state: Any, fixture: dict[str, Any], home_goals: int, away_goals: int) -> None:
        table = {row["team_id"]: row for row in state.youth_standings}
        home = table[fixture["home_id"]]
        away = table[fixture["away_id"]]
        for row, gf, ga in ((home, home_goals, away_goals), (away, away_goals, home_goals)):
            row["played"] += 1
            row["goals_for"] += gf
            row["goals_against"] += ga
            row["goal_difference"] = row["goals_for"] - row["goals_against"]
        if home_goals > away_goals:
            home["won"] += 1; away["lost"] += 1; home["points"] += 3
        elif home_goals < away_goals:
            away["won"] += 1; home["lost"] += 1; away["points"] += 3
        else:
            home["drawn"] += 1; away["drawn"] += 1; home["points"] += 1; away["points"] += 1
        YouthCompetitionService._sort_table(state)

    @staticmethod
    def _generic_score(rng: random.Random, home_rating: int, away_rating: int) -> tuple[int, int]:
        advantage = (home_rating + 2.5 - away_rating) / 13.0
        home_lambda = _clamp(1.18 + advantage * .22, .45, 2.25)
        away_lambda = _clamp(1.08 - advantage * .16, .40, 2.0)
        def goals(lam: float) -> int:
            value = 0
            for _ in range(6):
                if rng.random() < min(.48, lam / 6.0): value += 1
            return min(5, value)
        return goals(home_lambda), goals(away_lambda)

    @staticmethod
    def _simulate_user_match(state: Any, fixture: dict[str, Any], rng: random.Random) -> dict[str, Any]:
        YouthCompetitionService._ensure_lineup(state)
        by_id = {p["id"]: p for p in state.youth_squad}
        starter_ids = list(state.youth_team_sheet.get("starters", []))
        starters = [by_id[pid] for pid in starter_ids if pid in by_id and
                    by_id[pid].get("status", "academy") == "academy" and int(by_id[pid].get("injury_days", 0)) <= 0]
        lineup_changes = []
        if len(starters) > 11:
            starters = starters[:11]
            state.youth_team_sheet["starters"] = [p["id"] for p in starters]
        if len(starters) < 11:
            # If a selected prospect becomes unavailable, fill only the vacant
            # places with the best fit players. Keep every available coach
            # selection intact rather than silently replacing the whole XI.
            pool = [p for p in state.youth_squad if p.get("status", "academy") == "academy"
                    and int(p.get("injury_days", 0)) <= 0 and p not in starters]
            pool.sort(key=YouthCompetitionService.player_rating, reverse=True)
            for player in pool[:11 - len(starters)]:
                starters.append(player)
                lineup_changes.append(player["name"])
            state.youth_team_sheet["starters"] = [p["id"] for p in starters]
        if len(starters) != 11:
            return {"status": "lineup_invalid", "message": "Fewer than eleven fit youth players are available; this fixture must be postponed."}
        user_is_home = fixture["home_id"] == _team_id(state.youth_team_name)
        if not user_is_home and fixture["away_id"] != _team_id(state.youth_team_name):
            # Team IDs are normally stable, but use the explicit fixture marker
            # and team label as a migration fallback.
            user_is_home = fixture["home_team"] == state.youth_team_name
        own_team = YouthCompetitionService.team_strength(state)
        opponent_rating = int(fixture["away_rating"] if user_is_home else fixture["home_rating"])
        condition = sum(float(p.get("fitness", 75)) for p in starters) / 11
        morale = sum(float(p.get("morale", 60)) for p in starters) / 11
        player_power = sum(YouthCompetitionService.player_rating(p) for p in starters) / 11
        sheet = state.youth_team_sheet
        mentality = sheet.get("mentality", "Balanced")
        style = sheet.get("style", "Balanced")
        attacking_bonus = {"Cautious": -2.0, "Balanced": 0.0, "Attacking": 2.0}.get(mentality, 0.0)
        possession_bonus = {"Possession": 3.0, "Balanced": 0.0, "Direct": -2.0}.get(style, 0.0)
        formation = sheet.get("formation", "4-3-3")
        possession_bonus += {"4-2-3-1": 1.5, "3-5-2": 2.5, "4-4-2": -1.0}.get(formation, 0.0)
        formation_attack = {"4-3-3": 1, "4-4-2": 1, "3-5-2": 0}.get(formation, 0)
        power = _clamp(player_power + (condition - 75) * .055 + (morale - 60) * .025
                       + attacking_bonus + (2.0 if user_is_home else 0), 30, 90)
        home_power, away_power = (power, opponent_rating) if user_is_home else (opponent_rating, power)
        possession_home = round(_clamp(50 + (home_power - away_power) * .62
                                        + (possession_bonus if user_is_home else -possession_bonus)
                                        + rng.uniform(-5, 5), 28, 72))
        shots_for = shots_against = target_for = target_against = 0
        xg_for = xg_against = 0.0
        score_for = score_against = 0
        events = []
        periods = [(1, 15), (16, 30), (31, 45), (46, 60), (61, 75), (76, 90)]
        for start, end in periods:
            attacks_for = max(1, int(2.0 + (power - opponent_rating) / 17
                                     + (1 if mentality == "Attacking" else -1 if mentality == "Cautious" else 0)
                                     + formation_attack + rng.uniform(-.7, .9)))
            attacks_against = max(1, int(2.0 + (opponent_rating - power) / 19
                                         + (1 if mentality == "Attacking" else -1 if mentality == "Cautious" else 0)
                                         + rng.uniform(-.7, .9)))
            for _ in range(attacks_for):
                if rng.random() < _clamp(.32 + (power - opponent_rating) * .006, .14, .58):
                    shots_for += 1
                    quality = _clamp(.09 + (power - opponent_rating) * .003
                                     + (.025 if style == "Direct" else 0) + rng.uniform(-.045, .10), .025, .42)
                    xg_for += quality
                    if rng.random() < .72:
                        target_for += 1
                        if rng.random() < quality * 1.18:
                            score_for += 1
                            events.append({"minute": rng.randint(start, end), "type": "goal", "team": "user", "description": "The academy side scores after a promising attacking move."})
            for _ in range(attacks_against):
                if rng.random() < _clamp(.30 + (opponent_rating - power) * .006, .13, .56):
                    shots_against += 1
                    quality = _clamp(.09 + (opponent_rating - power) * .003 + rng.uniform(-.045, .10), .025, .42)
                    xg_against += quality
                    if rng.random() < .70:
                        target_against += 1
                        if rng.random() < quality * 1.18:
                            score_against += 1
                            events.append({"minute": rng.randint(start, end), "type": "goal", "team": "opponent", "description": "The opposition finds the net."})
            if end in (45, 90):
                events.append({"minute": end, "type": "whistle", "team": "neutral", "description": "Half-time." if end == 45 else "Full-time."})
        result = "W" if score_for > score_against else "D" if score_for == score_against else "L"
        eligible = sorted(starters, key=lambda p: YouthCompetitionService.player_rating(p), reverse=True)
        scorer_weights = [max(.2, 2.0 if YouthCompetitionService._position_group(p.get("position")) == "ATT" else 1.15 if YouthCompetitionService._position_group(p.get("position")) == "MID" else .35) for p in eligible]
        ratings = []
        goals_left = score_for
        assists_left = max(0, score_for - 1)
        scorer_counts: dict[str, int] = {}
        assist_counts: dict[str, int] = {}
        for _ in range(score_for):
            scorer = rng.choices(eligible, weights=scorer_weights, k=1)[0]
            scorer_counts[scorer["id"]] = scorer_counts.get(scorer["id"], 0) + 1
            if rng.random() < .78 and len(eligible) > 1:
                assistant_pool = [p for p in eligible if p["id"] != scorer["id"]]
                assistant = rng.choice(assistant_pool)
                assist_counts[assistant["id"]] = assist_counts.get(assistant["id"], 0) + 1
        for player in starters:
            goals = scorer_counts.get(player["id"], 0)
            assists = assist_counts.get(player["id"], 0)
            base = 6.1 + (YouthCompetitionService.player_rating(player) - player_power) * .025
            rating = round(_clamp(base + (0.75 if result == "W" else -.45 if result == "L" else 0)
                                  + goals * .75 + assists * .38 + rng.uniform(-.55, .55), 4.0, 9.8), 1)
            ratings.append({"player_id": player["id"], "name": player["name"], "position": player["position"],
                            "minutes": 90, "rating": rating, "goals": goals, "assists": assists})
        if not user_is_home:
            score_home, score_away = score_against, score_for
            shots_home, shots_away = shots_against, shots_for
            on_target_home, on_target_away = target_against, target_for
            xg_home, xg_away = xg_against, xg_for
        else:
            score_home, score_away = score_for, score_against
            shots_home, shots_away = shots_for, shots_against
            on_target_home, on_target_away = target_for, target_against
            xg_home, xg_away = xg_for, xg_against
        return {
            "status": "played", "is_user_match": True, "user_is_home": user_is_home,
            "opponent": fixture["away_team"] if user_is_home else fixture["home_team"],
            "score_for": score_for, "score_against": score_against, "result": result,
            "possession_for": possession_home if user_is_home else 100 - possession_home,
            "shots_for": shots_for, "shots_against": shots_against,
            "shots_on_target_for": target_for, "shots_on_target_against": target_against,
            "xg_for": round(xg_for, 2), "xg_against": round(xg_against, 2),
            "events": sorted(events, key=lambda e: e["minute"]), "player_ratings": ratings,
            "lineup_changes": lineup_changes,
            "score_home": score_home, "score_away": score_away,
            "shots_home": shots_home, "shots_away": shots_away,
            "shots_on_target_home": on_target_home, "shots_on_target_away": on_target_away,
            "xg_home": round(xg_home, 2), "xg_away": round(xg_away, 2),
            "lineup": starter_ids, "opponent_rating": opponent_rating,
            "tactics": {"formation": sheet.get("formation", "4-3-3"),
                        "mentality": mentality, "style": style},
        }

    @staticmethod
    def simulate_fixture(state: Any, fixture: dict[str, Any]) -> dict[str, Any]:
        if fixture.get("played"):
            return {"status": "already_played"}
        seed = sum((i + 1) * ord(ch) for i, ch in enumerate(str(fixture.get("id", "youth_match"))))
        rng = random.Random(f"{state.current_club}|{fixture.get('date')}|{seed}")
        is_user = bool(fixture.get("is_user_match"))
        if is_user:
            report = YouthCompetitionService._simulate_user_match(state, fixture, rng)
            if report.get("status") != "played":
                return report
            if not report.get("user_is_home"):
                home_goals, away_goals = report["score_home"], report["score_away"]
            else:
                home_goals, away_goals = report["score_home"], report["score_away"]
            by_id = {p["id"]: p for p in state.youth_squad}
            ratings = {r["player_id"]: r for r in report["player_ratings"]}
            for player in state.youth_squad:
                if player.get("id") in ratings:
                    item = ratings[player["id"]]
                    appearances = int(player.get("youth_appearances", 0))
                    old_average = float(player.get("youth_average_rating", 0))
                    player["youth_appearances"] = appearances + 1
                    player["youth_starts"] = int(player.get("youth_starts", 0)) + 1
                    player["youth_goals"] = int(player.get("youth_goals", 0)) + int(item["goals"])
                    player["youth_assists"] = int(player.get("youth_assists", 0)) + int(item["assists"])
                    player["youth_minutes"] = int(player.get("youth_minutes", 0)) + int(item["minutes"])
                    player["youth_average_rating"] = round((old_average * appearances + float(item["rating"])) / (appearances + 1), 2)
                    player["youth_match_form"] = round(_clamp(float(player.get("youth_match_form", 0)) * .7 + (float(item["rating"]) - 6.3) * .55, -4, 4), 2)
                    player["development_xp"] = float(player.get("development_xp", 0)) + max(0.0, float(item["rating"]) - 5.5) * .34
                    player["fitness"] = round(max(25, float(player.get("fitness", 75)) - rng.uniform(6.5, 10.5)), 1)
                    player["morale"] = int(_clamp(float(player.get("morale", 60)) + (2 if report["result"] == "W" else -2 if report["result"] == "L" else 0) + (1 if item["rating"] >= 7.5 else 0), 0, 100))
                    record_player_history(player, state, "youth_match", f"Youth match vs {report.get('opponent', 'opposition')}",
                                          f"Started and played {item['minutes']} minutes. Match rating {item['rating']:.1f}.",
                                          {"rating": item["rating"], "goals": item["goals"],
                                           "assists": item["assists"], "minutes": item["minutes"],
                                           "team_result": report["result"], "score_for": report["score_for"],
                                           "score_against": report["score_against"]})
                    injury_risk = (.004 + max(0.0, 62.0 - float(player.get("fitness", 75))) * .0006
                                   + float(player.get("injury_proneness", 30)) * .00005)
                    if rng.random() < injury_risk:
                        injury_days = rng.choice((2, 4, 6, 9, 14))
                        player["injury_days"] = max(int(player.get("injury_days", 0)), injury_days)
                        player["injury_since_day"] = int(state.day)
                        report.setdefault("injuries", []).append({"player": player["name"], "days": injury_days})
                elif player.get("status", "academy") == "academy":
                    player["fitness"] = round(min(100, float(player.get("fitness", 75)) + 2.5), 1)
                    if int(player.get("injury_days", 0)) > 0:
                        player["injury_days"] = max(0, int(player["injury_days"]) - 1)
        else:
            home_goals, away_goals = YouthCompetitionService._generic_score(
                rng, int(fixture.get("home_rating", 52)), int(fixture.get("away_rating", 52)))
            report = {"status": "played", "is_user_match": False,
                      "score_home": home_goals, "score_away": away_goals}
        fixture["played"] = True
        fixture["played_date"] = state.current_date
        fixture["score_home"] = int(home_goals)
        fixture["score_away"] = int(away_goals)
        fixture["result"] = f"{home_goals}-{away_goals}"
        fixture["outcome"] = ("W" if (fixture["home_id"] == _team_id(state.youth_team_name) and home_goals > away_goals)
                              or (fixture["away_id"] == _team_id(state.youth_team_name) and away_goals > home_goals)
                              else "D" if home_goals == away_goals else "L") if is_user else None
        fixture["match_report"] = report
        YouthCompetitionService._update_table(state, fixture, home_goals, away_goals)
        state.youth_history.append({"day": int(state.day), "date": state.current_date, "kind": "youth_match",
                                    "fixture_id": fixture["id"], "home": fixture["home_team"], "away": fixture["away_team"],
                                    "score": fixture["result"], "is_user_match": is_user})
        state.youth_history = state.youth_history[-150:]
        if is_user:
            user_name = state.youth_team_name
            state.youth_matches.append({"day": int(state.day), "date": state.current_date,
                "opponent": fixture["away_team"] if fixture["home_id"] == _team_id(user_name) else fixture["home_team"],
                "home": fixture["home_id"] == _team_id(user_name), "score_for": report["score_for"],
                "score_against": report["score_against"], "result": report["result"],
                "possession": report["possession_for"], "xg_for": report["xg_for"],
                "xg_against": report["xg_against"], "player_ratings": report["player_ratings"]})
            state.youth_matches = state.youth_matches[-100:]
            report_text = (f"{fixture['home_team']} {home_goals}-{away_goals} {fixture['away_team']}. "
                           f"Your academy recorded {report['result']} with {report['possession_for']}% possession, "
                           f"{report['shots_for']} shots ({report['shots_on_target_for']} on target) and "
                           f"{report['xg_for']:.2f} xG for versus {report['xg_against']:.2f} xG against.")
            state.youth_last_match_report = report
            state.events.append({"day": int(state.day), "date": state.current_date,
                                 "title": f"Youth match: {report['result']}", "detail": report_text, "kind": "youth_match"})
            state.news.append({"day": int(state.day), "date": state.current_date,
                               "headline": f"{user_name} {report['score_for']}-{report['score_against']} {report['opponent']} — {report['result']}",
                               "category": "Youth football"})
            state.inbox.append({"id": f"youth_report_{fixture['id']}", "day": int(state.day), "date": state.current_date,
                                "subject": f"Youth match report: {report['result']} vs {report['opponent']}",
                                "body": report_text, "kind": "youth_match_report", "read": False,
                                "related_id": fixture["id"], "match_report": report})
            state.events = state.events[-250:]
            state.news = state.news[-100:]
            state.inbox = state.inbox[-250:]
        return {"status": "played", "kind": "youth", "is_user_match": is_user,
                "user_result": report.get("result") if is_user else None,
                "score": fixture["result"], "fixture_id": fixture["id"], "report": report}

    @staticmethod
    def process_current_day(state: Any) -> list[dict[str, Any]]:
        if not YouthCompetitionService.ensure(state):
            return []
        YouthCompetitionService.ensure_schedule(state)
        try:
            current = date.fromisoformat(state.current_date)
        except (TypeError, ValueError):
            return []
        processed = []
        for fixture in state.youth_fixtures:
            if fixture.get("played"):
                continue
            try:
                fixture_date = date.fromisoformat(fixture.get("date", ""))
            except (TypeError, ValueError):
                continue
            if fixture_date <= current:
                result = YouthCompetitionService.simulate_fixture(state, fixture)
                if result.get("status") == "played":
                    processed.append(result)
                elif result.get("status") == "lineup_invalid":
                    fixture["date"] = (current + timedelta(days=7)).isoformat()
                    state.events.append({"day": int(state.day), "date": state.current_date,
                                         "title": "Youth fixture postponed", "detail": result.get("message", "The academy could not field eleven fit players."),
                                         "kind": "youth_match"})
        if state.youth_fixtures and all(f.get("played") for f in state.youth_fixtures):
            state.youth_competition_completed = True
        return processed

    @staticmethod
    def overview(state: Any) -> dict[str, Any]:
        YouthCompetitionService.ensure(state)
        user_row = next((r for r in state.youth_standings if r.get("is_user")), {})
        upcoming = sorted((f for f in state.youth_fixtures if not f.get("played") and f.get("is_user_match")), key=lambda f: f.get("date", "9999"))
        return {
            "position": next((i + 1 for i, row in enumerate(state.youth_standings) if row.get("is_user")), None),
            "points": int(user_row.get("points", 0)), "played": int(user_row.get("played", 0)),
            "upcoming": upcoming[0] if upcoming else None,
            "last_match": next((m for m in reversed(state.youth_matches)), None),
            "table": list(state.youth_standings),
        }
