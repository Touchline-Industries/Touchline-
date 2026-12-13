"""Youth recruitment: regional scouting reports, trials and academy intake.

Prospects generated here are fictional simulation candidates. Potential is
hidden behind an estimated band until a candidate successfully joins the club.
"""
from __future__ import annotations

from copy import deepcopy
import random
from typing import Any

from football_manager.core.youth_academy import POSITION_POOL, can_manage_academy
from football_manager.core.youth_history import record_player_history

REGIONS = {
    "local": {"label": "Local region", "cost": 450, "days": 4, "quality": 0},
    "national": {"label": "National network", "cost": 750, "days": 6, "quality": 6},
    "international": {"label": "International network", "cost": 1150, "days": 8, "quality": 11},
}
MAX_ACADEMY_SIZE = 24
REPORT_LIMIT = 8


def _clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def _notify(state: Any, title: str, detail: str, subject: str | None = None, related_id: str | None = None):
    state.events.append({"day": int(state.day), "date": state.current_date,
                         "title": title, "detail": detail, "kind": "youth_scouting"})
    state.events = state.events[-250:]
    if subject:
        state.inbox.append({"id": f"scout_mail_{len(state.inbox)+1}_{state.day}",
                            "day": int(state.day), "date": state.current_date,
                            "subject": subject, "body": detail, "kind": "youth_scouting",
                            "read": False, "related_id": related_id})
        state.inbox = state.inbox[-250:]


def ensure(state: Any) -> None:
    for field in ("youth_scout_assignments", "youth_scout_reports", "youth_trial_invites"):
        if not isinstance(getattr(state, field, None), list):
            setattr(state, field, [])
    if getattr(state, "youth_scouting_region", "local") not in REGIONS:
        state.youth_scouting_region = "local"
    if not hasattr(state, "youth_scouting_cooldown_until_day"):
        state.youth_scouting_cooldown_until_day = 0
    for player in getattr(state, "youth_squad", []) or []:
        if not isinstance(player.get("career_history"), list):
            player["career_history"] = []


def _generate_candidates(state: Any, assignment_id: str, region: str, seed: int | None = None) -> list[dict[str, Any]]:
    settings = REGIONS[region]
    seed_value = seed if seed is not None else f"{state.current_club}|{assignment_id}|{state.day}|{region}"
    rng = random.Random(seed_value)
    reputation = int(getattr(state, "reputation", 0))
    experience = int(getattr(state, "experience", 0))
    base_quality = _clamp(52 + reputation * .24 + experience * .12 + settings["quality"], 42, 88)
    candidates = []
    for index in range(3):
        position = rng.choice(POSITION_POOL)
        age = rng.choices((15, 16, 17, 18), weights=(24, 32, 29, 15), k=1)[0]
        overall = rng.randint(34, 62) + (2 if region != "local" else 0)
        actual_potential = int(_clamp(overall + rng.randint(8, 31), overall + 5, 91))
        technical = int(_clamp(overall + rng.randint(-7, 8), 25, 85))
        physical = int(_clamp(overall + rng.randint(-8, 9), 25, 85))
        mental = int(_clamp(overall + rng.randint(-9, 7), 25, 85))
        attributes = {
            "first_touch": int(_clamp(technical + rng.randint(-7, 7), 20, 90)),
            "passing": int(_clamp(technical + rng.randint(-8, 8), 20, 90)),
            "dribbling": int(_clamp(technical + rng.randint(-8, 9), 20, 90)),
            "finishing": int(_clamp(technical + rng.randint(-12, 10), 15, 90)),
            "tackling": int(_clamp(technical + rng.randint(-12, 10), 15, 90)),
            "marking": int(_clamp(mental + rng.randint(-9, 9), 15, 90)),
            "positioning": int(_clamp(mental + rng.randint(-8, 9), 15, 90)),
            "decisions": int(_clamp(mental + rng.randint(-9, 9), 15, 90)),
            "composure": int(_clamp(mental + rng.randint(-10, 9), 15, 90)),
            "teamwork": int(_clamp(mental + rng.randint(-7, 8), 15, 90)),
            "pace": int(_clamp(physical + rng.randint(-8, 11), 20, 92)),
            "stamina": int(_clamp(physical + rng.randint(-7, 8), 20, 92)),
            "strength": int(_clamp(physical + rng.randint(-12, 10), 18, 92)),
            "handling": int(_clamp(overall + rng.randint(-5, 12), 20, 90)) if position == "GK" else 20,
            "reflexes": int(_clamp(overall + rng.randint(-5, 12), 20, 90)) if position == "GK" else 20,
        }
        confidence = int(_clamp(base_quality + rng.randint(-14, 13), 35, 94))
        uncertainty = max(4, round((100 - confidence) * .12))
        origin = {
            "local": rng.choice(("County network", "Regional school league", "Community academy")),
            "national": rng.choice(("National youth league", "National school programme", "Regional elite centre")),
            "international": rng.choice(("Northern Europe", "Iberian network", "Central Europe", "West Africa")),
        }[region]
        candidate_id = f"candidate_{assignment_id}_{index+1}"
        candidate = {
            "id": candidate_id,
            "name": f"{origin.split()[0]} Prospect {int(state.day)+index+1:03d}",
            "age": age, "position": position,
            "preferred_foot": rng.choice(("Right", "Left")),
            "overall": int(_clamp(overall, 25, 70)),
            "technical": technical, "physical": physical, "mental": mental,
            "attributes": attributes,
            "fitness": rng.randint(82, 98), "morale": rng.randint(54, 78),
            "determination": rng.randint(42, 88),
            "work_rate": rng.randint(40, 90), "professionalism": rng.randint(38, 92),
            "coachability": rng.randint(42, 92), "injury_proneness": rng.randint(8, 55),
            "_true_potential": actual_potential,
            "potential_estimate_low": max(overall + 3, actual_potential - uncertainty),
            "potential_estimate_high": min(95, actual_potential + uncertainty),
            "scout_confidence": confidence, "region": region, "origin": origin,
            "report_id": assignment_id, "status": "identified",
            "scouted_day": int(state.day) + int(settings["days"]),
        }
        candidates.append(candidate)
    return candidates


class YouthScoutingService:
    @staticmethod
    def ensure(state: Any) -> None:
        ensure(state)

    @staticmethod
    def commission_report(state: Any, region: str = "local", seed: int | None = None) -> dict[str, Any]:
        from football_manager.core.youth_academy import YouthAcademyService
        if not can_manage_academy(state):
            return {"status": "locked", "message": "Only academy staff can commission youth scouting reports."}
        YouthAcademyService.ensure(state)
        ensure(state)
        if region not in REGIONS:
            return {"status": "invalid_region", "message": "Choose a valid scouting region."}
        if len([r for r in state.youth_scout_reports if r.get("status") == "completed"]) >= REPORT_LIMIT:
            return {"status": "report_limit", "message": "The scouting archive is full. Archive an old report before commissioning another."}
        active = [a for a in state.youth_scout_assignments if a.get("status") == "pending"]
        if len(active) >= 2:
            return {"status": "scouts_busy", "message": "Both academy scouting assignments are already in progress."}
        if int(state.day) < int(state.youth_scouting_cooldown_until_day):
            remaining = int(state.youth_scouting_cooldown_until_day) - int(state.day)
            return {"status": "cooldown", "days": remaining, "message": f"The scouting network needs {remaining} more day(s) before a new assignment."}
        settings = REGIONS[region]
        if int(state.youth_budget) < settings["cost"]:
            return {"status": "insufficient_budget", "message": f"The academy budget cannot cover the {settings['label'].lower()} report."}
        report_id = f"scout_{region}_{int(state.day)}_{len(state.youth_scout_assignments)+1}"
        candidates = _generate_candidates(state, report_id, region, seed)
        assignment = {
            "id": report_id, "region": region, "region_label": settings["label"],
            "created_day": int(state.day), "response_day": int(state.day) + settings["days"],
            "cost": settings["cost"], "status": "pending", "prospects": candidates,
        }
        state.youth_budget = max(0, int(state.youth_budget) - settings["cost"])
        state.youth_scout_assignments.append(assignment)
        state.youth_scouting_cooldown_until_day = int(state.day) + 3
        state.youth_scouting_region = region
        state.youth_history.append({"day": int(state.day), "date": state.current_date,
                                    "kind": "scouting_assignment", "title": f"{settings['label']} scouting commissioned",
                                    "detail": f"A three-player report is expected in {settings['days']} days."})
        state.youth_history = state.youth_history[-150:]
        _notify(state, "Youth scouting assignment commissioned",
                f"Your {settings['label'].lower()} network is assessing three prospects. The report is due in {settings['days']} days.",
                f"Scouting assignment: {settings['label']}", report_id)
        return {"status": "submitted", "message": f"{settings['label']} report commissioned. Three prospects are being assessed; delivery expected in {settings['days']} days.", "assignment": assignment}

    @staticmethod
    def reports(state: Any) -> list[dict[str, Any]]:
        ensure(state)
        return list(reversed(state.youth_scout_reports))

    @staticmethod
    def prospects(state: Any) -> list[dict[str, Any]]:
        ensure(state)
        result = []
        for report in state.youth_scout_reports:
            result.extend(report.get("prospects", []))
        return result

    @staticmethod
    def invite_to_trial(state: Any, candidate_id: str) -> dict[str, Any]:
        if not can_manage_academy(state):
            return {"status": "locked", "message": "Only academy management can invite a prospect to trial."}
        ensure(state)
        candidate = next((p for p in YouthScoutingService.prospects(state) if p.get("id") == candidate_id), None)
        if not candidate:
            return {"status": "missing", "message": "That prospect is not in a completed scouting report."}
        if candidate.get("status") != "identified":
            return {"status": "unavailable", "message": "This prospect already has a trial decision or recruitment outcome."}
        if len([p for p in state.youth_squad if p.get("status") in ("academy", "loaned", "trial")]) >= MAX_ACADEMY_SIZE:
            return {"status": "squad_full", "message": f"The academy has reached its {MAX_ACADEMY_SIZE}-player registration limit."}
        trial_cost = 350
        if int(state.youth_budget) < trial_cost:
            return {"status": "insufficient_budget", "message": "The academy cannot cover travel and assessment costs for this trial."}
        trial_id = f"trial_{candidate_id}_{int(state.day)}"
        candidate["status"] = "trial_pending"
        candidate["trial_id"] = trial_id
        trial = {"id": trial_id, "candidate_id": candidate_id, "candidate_name": candidate["name"],
                 "report_id": candidate.get("report_id"), "created_day": int(state.day),
                 "response_day": int(state.day) + 3, "status": "pending", "cost": trial_cost}
        state.youth_budget = max(0, int(state.youth_budget) - trial_cost)
        state.youth_trial_invites.append(trial)
        _notify(state, "Youth trial invitation sent",
                f"You invited {candidate['name']} ({candidate['position']}, age {candidate['age']}) for a three-day academy assessment. A decision is expected in three days.",
                f"Trial invitation: {candidate['name']}", trial_id)
        return {"status": "submitted", "message": f"Trial invitation sent for {candidate['name']}. The assessment decision is expected in three days."}

    @staticmethod
    def process_day(state: Any) -> list[dict[str, Any]]:
        ensure(state)
        outcomes: list[dict[str, Any]] = []
        for assignment in state.youth_scout_assignments:
            if assignment.get("status") != "pending" or int(assignment.get("response_day", 10**9)) > int(state.day):
                continue
            assignment["status"] = "completed"
            prospects = assignment.get("prospects", [])
            for candidate in prospects:
                candidate["status"] = "identified"
                candidate["scouted_day"] = int(state.day)
                state.youth_pathway_history.append({"day": int(state.day), "date": state.current_date,
                    "kind": "scout_discovery", "player_id": candidate["id"], "player_name": candidate["name"],
                    "region": candidate.get("region"), "confidence": candidate.get("scout_confidence")})
            report = {
                "id": assignment["id"], "region": assignment["region"],
                "region_label": assignment["region_label"], "created_day": assignment["created_day"],
                "completed_day": int(state.day), "status": "completed", "cost": assignment["cost"],
                "prospects": prospects,
            }
            state.youth_scout_reports.append(report)
            state.youth_scout_reports = state.youth_scout_reports[-REPORT_LIMIT:]
            names = ", ".join(f"{p['name']} ({p['position']}, {p['age']})" for p in prospects)
            msg = f"Your {assignment['region_label'].lower()} scouting report has arrived. Three prospects were identified: {names}. Potential is shown as an estimated range until trial assessment."
            _notify(state, "Youth scouting report received", msg, f"Scouting report: {assignment['region_label']}", assignment["id"])
            state.youth_history.append({"day": int(state.day), "date": state.current_date,
                "kind": "scouting_report", "title": f"{assignment['region_label']} report completed",
                "detail": f"Three prospects identified: {names}."})
            outcomes.append({"kind": "scouting_report", "status": "completed", "report_id": assignment["id"]})
        candidates = {p.get("id"): p for p in YouthScoutingService.prospects(state)}
        for trial in state.youth_trial_invites:
            if trial.get("status") != "pending" or int(trial.get("response_day", 10**9)) > int(state.day):
                continue
            candidate = candidates.get(trial.get("candidate_id"))
            if not candidate or candidate.get("status") != "trial_pending":
                trial["status"] = "withdrawn"
                continue
            if len([p for p in state.youth_squad if p.get("status") in ("academy", "loaned", "trial")]) >= MAX_ACADEMY_SIZE:
                accepted = False
                trial["status"] = "squad_full"
            else:
                squad_size = len([p for p in state.youth_squad if p.get("status") == "academy"])
                current = int(candidate.get("overall", 40))
                scout_confidence = int(candidate.get("scout_confidence", 55))
                trust = _clamp(43 + (current - 42) * .85 + (scout_confidence - 55) * .25
                               + int(getattr(state, "reputation", 0)) * .08
                               - max(0, squad_size - 18) * 2, 18, 88)
                rng = random.Random(f"{trial['id']}|{trial['response_day']}")
                accepted = rng.random() * 100 <= trust
                trial["decision_chance"] = round(trust)
                trial["status"] = "accepted" if accepted else "declined"
            if accepted:
                # Reveal the measured potential only after the club has assessed and signed the player.
                # A trial assessment cannot produce a potential below the
                # player's measured current ability. This also protects old
                # scouting reports whose visible ability was updated during
                # a trial window.
                actual_potential = int(candidate.pop("_true_potential", candidate.get("potential_estimate_high", 65)))
                actual_potential = int(_clamp(max(actual_potential, int(candidate.get("overall", 40)) + 5), 25, 95))
                new_player = {
                    "id": f"scouted_{candidate['id']}", "name": candidate["name"],
                    "age": int(candidate["age"]), "position": candidate["position"],
                    "preferred_foot": candidate["preferred_foot"], "overall": int(candidate["overall"]),
                    "potential": actual_potential, "technical": int(candidate["technical"]),
                    "physical": int(candidate["physical"]), "mental": int(candidate["mental"]),
                    "attributes": deepcopy(candidate["attributes"]), "fitness": int(candidate["fitness"]),
                    "morale": int(candidate["morale"]), "determination": int(candidate["determination"]),
                    "work_rate": int(candidate["work_rate"]), "professionalism": int(candidate["professionalism"]),
                    "coachability": int(candidate["coachability"]), "injury_proneness": int(candidate["injury_proneness"]),
                    "development_xp": 0.0, "development_progress": {}, "individual_focus": None,
                    "injury_days": 0, "status": "academy", "training_sessions": 0, "form": 0,
                    "youth_appearances": 0, "youth_starts": 0, "youth_goals": 0, "youth_assists": 0,
                    "youth_average_rating": 0.0, "youth_minutes": 0, "youth_match_form": 0.0,
                    "origin": candidate.get("origin"), "scout_report_id": candidate.get("report_id"),
                    "recruitment_day": int(state.day), "recruitment_source": "youth_scouting",
                    "career_history": [],
                }
                state.youth_squad.append(new_player)
                candidate["status"] = "signed"
                candidate["signed_player_id"] = new_player["id"]
                record_player_history(new_player, state, "recruitment", "Joined the academy",
                                      f"Recruited through the {candidate.get('region','local')} scouting network from {candidate.get('origin','a regional network')}. Scout confidence was {candidate.get('scout_confidence',0)}%.",
                                      {"scout_confidence": candidate.get("scout_confidence"), "potential_revealed": actual_potential})
                message = f"{candidate['name']} passed the academy trial and has joined your U18 squad. Measured potential: {actual_potential}."
            else:
                candidate["status"] = "trial_declined"
                message = f"{candidate['name']} did not proceed after the academy trial assessment. No squad place was used."
            _notify(state, "Youth trial decision", message,
                    f"Trial decision: {candidate['name']}", trial["id"])
            state.youth_history.append({"day": int(state.day), "date": state.current_date,
                "kind": "trial", "title": f"Trial {trial['status']}", "player": candidate["name"],
                "detail": message})
            outcomes.append({"kind": "trial", "status": trial["status"], "player": candidate["name"]})
        state.youth_history = state.youth_history[-200:]
        state.youth_pathway_history = state.youth_pathway_history[-250:]
        return outcomes

    @staticmethod
    def pass_on_prospect(state: Any, candidate_id: str) -> dict[str, Any]:
        if not can_manage_academy(state):
            return {"status": "locked", "message": "Only academy staff can close a prospect assessment."}
        candidate = next((p for p in YouthScoutingService.prospects(state) if p.get("id") == candidate_id), None)
        if not candidate:
            return {"status": "missing", "message": "That prospect is not in the scouting archive."}
        if candidate.get("status") != "identified":
            return {"status": "unavailable", "message": "Only an unprocessed prospect can be passed on."}
        candidate["status"] = "passed_over"
        state.youth_history.append({"day": int(state.day), "date": state.current_date,
            "kind": "scouting_decision", "title": "Prospect passed over",
            "player": candidate.get("name"), "detail": "Academy staff decided not to pursue the prospect."})
        _notify(state, "Scouting assessment closed",
                f"You decided not to pursue {candidate['name']}. The prospect remains in the scouting archive.")
        return {"status": "passed_over", "message": f"You passed on {candidate['name']}."}

    @staticmethod
    def archive_report(state: Any, report_id: str) -> dict[str, Any]:
        ensure(state)
        report = next((r for r in state.youth_scout_reports if r.get("id") == report_id), None)
        if not report:
            return {"status": "missing", "message": "Scouting report not found."}
        if any(p.get("status") in ("identified", "trial_pending") for p in report.get("prospects", [])):
            return {"status": "active_prospects", "message": "Resolve identified prospects before archiving this report."}
        report["status"] = "archived"
        return {"status": "archived", "message": "Scouting report archived."}
