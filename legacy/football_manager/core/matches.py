"""Football match simulation for user-controlled and calendar-driven fixtures."""
from __future__ import annotations

import random

TACTICS = {
    "balanced": {"label": "Balanced approach", "attack": 0, "defence": 0, "fatigue": 1},
    "press": {"label": "High press", "attack": 2, "defence": -1, "fatigue": 3},
    "counter": {"label": "Counter-attacking", "attack": 1, "defence": 2, "fatigue": 1},
    "possession": {"label": "Possession control", "attack": 1, "defence": 1, "fatigue": 2},
}


class MatchEngine:
    @staticmethod
    def _simulate(state, opponent, opponent_rating=60, tactic="balanced", home=True,
                  manager_controlled=True):
        if tactic not in TACTICS: tactic = "balanced"
        from football_manager.core.squad import ensure_squad
        from football_manager.core.tactics import TACTICAL_DEFAULTS
        from football_manager.core.match_simulation import MatchSimulationEngine
        ensure_squad(state)
        if not getattr(state, "tactics", None): state.tactics = dict(TACTICAL_DEFAULTS)
        # Preserve legacy quick-tactic choices by translating them into the
        # detailed tactical model for saves created before v0.8.
        legacy = {"balanced": {}, "press": {"pressing":"high_press","pressing_intensity":"high","tempo":"quick"},
                  "counter": {"mentality":"cautious","transition_on_win":"fast_counter","defensive_line":"deep"},
                  "possession": {"build_up":"short","passing_directness":"short","tempo":"slow"}}
        if tactic in legacy and tactic != "balanced":
            state.tactics.update(legacy[tactic])
        report = MatchSimulationEngine.simulate(state, opponent, opponent_rating, home)
        if report.get("status") != "played":
            # A damaged legacy team sheet should never crash calendar advance.
            from football_manager.core.squad import auto_select
            auto_select(state)
            report = MatchSimulationEngine.simulate(state, opponent, opponent_rating, home)
        goals_for, goals_against = report["score_for"], report["score_against"]
        plan = TACTICS[tactic]
        state.fatigue = max(0, min(100, state.fatigue + plan["fatigue"] * (4 if manager_controlled else 2)))
        state.matches_played += 1
        state.goals_for += goals_for; state.goals_against += goals_against
        if goals_for > goals_against:
            result, points, morale, rep = "W", 3, 5, 2; state.wins += 1
        elif goals_for == goals_against:
            result, points, morale, rep = "D", 1, 1, 1; state.draws += 1
        else:
            result, points, morale, rep = "L", 0, -4, -2; state.losses += 1
        state.league_points += points
        state.morale = max(0, min(100, state.morale + morale))
        if manager_controlled: state.reputation = max(0, min(100, state.reputation + rep))
        match = {"day":state.day,"date":state.current_date,"opponent":opponent,"home":bool(home),
                 "score_for":goals_for,"score_against":goals_against,"result":result,"tactic":tactic,"points":points,
                 "formation":report.get("formation"),"possession":report.get("possession"),"xg_for":report.get("xg_for"),
                 "xg_against":report.get("xg_against"),"shots":report.get("shots"),"shots_against":report.get("shots_against")}
        state.matches.append(match); state.matches=state.matches[-100:]
        detail=f"{state.current_club} {goals_for}-{goals_against} {opponent}. {report.get('formation','4-3-3')} shape; {report.get('possession',50)}% possession."
        state.events.append({"day":state.day,"date":state.current_date,"title":f"Matchday: {result} vs {opponent}","detail":detail,"kind":"match"})
        state.events=state.events[-250:]
        state.news.append({"day":state.day,"date":state.current_date,"headline":f"{state.current_club} {goals_for}-{goals_against} {opponent} — {result}","category":"Match report"})
        state.news=state.news[-100:]
        report.update({"result":result,"points":points,"message":f"Full time: {detail}"})
        return {"status":"played","result":result,"score":f"{goals_for}-{goals_against}","message":report["message"],"match":match,"report":report}

    @staticmethod
    def simulate_calendar_fixture(state, fixture):
        """Background simulation triggered by the career calendar."""
        if fixture.get("played"):
            return {"status": "already_played"}
        senior_manager = state.current_job_title in ("Head Coach", "First-Team Manager")
        tactic = getattr(state, "selected_tactic", "balanced") if senior_manager else "balanced"
        result = MatchEngine._simulate(
            state,
            fixture.get("opponent", "Unknown opponent"),
            fixture.get("opponent_rating", 60),
            tactic,
            bool(fixture.get("home", True)),
            manager_controlled=senior_manager,
        )
        fixture["played"] = True
        fixture["played_date"] = state.current_date
        fixture["score_for"], fixture["score_against"] = map(int, result["score"].split("-"))
        fixture["result"] = result["score"]
        fixture["outcome"] = result["result"]
        fixture["tactic"] = tactic
        fixture["match_report"] = result.get("report", {})
        return result

    @staticmethod
    def play(state, opponent, opponent_rating=65, tactic="balanced", home=True):
        if state.current_job_title not in ("Head Coach", "First-Team Manager"):
            return {"status": "locked", "message": "Matchday control unlocks when you become Head Coach or First-Team Manager."}
        return MatchEngine._simulate(state, opponent, opponent_rating, tactic, home, True)
