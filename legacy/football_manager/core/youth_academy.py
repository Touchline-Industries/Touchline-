"""Youth academy roster, development plans, training and promotion workflow.

The game currently ships without a verified/licensed youth roster database.
When a player takes an academy role, this module creates clearly-labelled
editable academy prospects. They are fictional placeholders, never presented
as real footballers.
"""
from __future__ import annotations

from copy import deepcopy
import random
from typing import Any

from football_manager.core.youth_history import record_player_history


ACADEMY_ROLES = {"Youth Coach", "Lead Youth Coach", "Academy Manager"}
VIEW_ROLES = ACADEMY_ROLES | {"First-Team Coach", "Assistant Manager", "Head Coach", "First-Team Manager"}

FOCUS_ATTRIBUTES = {
    "technical": ("first_touch", "passing", "dribbling"),
    "tactical": ("decisions", "positioning", "teamwork"),
    "physical": ("pace", "stamina", "strength"),
    "finishing": ("finishing", "composure", "first_touch"),
    "defending": ("tackling", "marking", "positioning"),
    "goalkeeping": ("handling", "reflexes", "positioning"),
}
FOCUS_LABELS = {
    "technical": "Technical", "tactical": "Tactical understanding",
    "physical": "Physical development", "finishing": "Finishing",
    "defending": "Defending", "goalkeeping": "Goalkeeping",
}
INTENSITIES = ("light", "balanced", "intense")
INTENSITY_SETTINGS = {
    "light": {"load": 0.65, "fitness_cost": 1.5, "morale": 1},
    "balanced": {"load": 1.0, "fitness_cost": 4.0, "morale": 1},
    "intense": {"load": 1.35, "fitness_cost": 8.0, "morale": -1},
}
POSITION_POOL = ["GK", "RB", "CB", "CB", "LB", "DM", "CM", "CM", "AM", "RW", "LW", "ST", "ST", "CB", "FB", "DM", "W", "ST"]


def can_view_academy(state: Any) -> bool:
    return str(getattr(state, "current_job_title", "")) in VIEW_ROLES


def can_manage_academy(state: Any) -> bool:
    return str(getattr(state, "current_job_title", "")) in ACADEMY_ROLES


def _new_prospect(index: int, club: str) -> dict[str, Any]:
    # All prospects are explicitly generic. A deterministic seed means a new
    # save gets a stable academy squad without pretending these are real players.
    seed = f"{club}|academy|{index}".encode("utf-8")
    value = sum((i + 1) * byte for i, byte in enumerate(seed))
    rng = random.Random(value)
    position = POSITION_POOL[index - 1]
    age = 15 + ((index * 3 + 1) % 4)
    overall = 40 + ((index * 5 + 3) % 17)
    potential = min(88, max(overall + 5, 63 + ((index * 7 + 5) % 24)))
    technical = max(30, overall + rng.randint(-5, 5))
    physical = max(30, overall + rng.randint(-5, 5))
    mental = max(30, overall + rng.randint(-6, 4))
    attributes = {
        "first_touch": max(25, technical + rng.randint(-7, 7)),
        "passing": max(25, technical + rng.randint(-8, 7)),
        "dribbling": max(25, technical + rng.randint(-8, 8)),
        "finishing": max(20, technical + rng.randint(-12, 8)),
        "tackling": max(20, technical + rng.randint(-12, 8)),
        "marking": max(20, mental + rng.randint(-10, 8)),
        "positioning": max(20, mental + rng.randint(-8, 8)),
        "decisions": max(20, mental + rng.randint(-8, 8)),
        "composure": max(20, mental + rng.randint(-10, 8)),
        "teamwork": max(20, mental + rng.randint(-7, 8)),
        "pace": max(25, physical + rng.randint(-8, 10)),
        "stamina": max(25, physical + rng.randint(-7, 8)),
        "strength": max(20, physical + rng.randint(-12, 8)),
        "handling": max(20, overall + rng.randint(-5, 12)) if position == "GK" else 20,
        "reflexes": max(20, overall + rng.randint(-5, 12)) if position == "GK" else 20,
    }
    return {
        "id": f"youth_{index:03d}",
        "name": f"Academy Prospect {index:02d}",
        "age": age,
        "position": position,
        "preferred_foot": rng.choice(("Right", "Left")),
        "overall": overall,
        "potential": potential,
        "technical": technical,
        "physical": physical,
        "mental": mental,
        "attributes": attributes,
        "fitness": rng.randint(82, 98),
        "morale": rng.randint(55, 78),
        "determination": rng.randint(45, 85),
        "development_xp": 0.0,
        "development_progress": {},
        "individual_focus": None,
        "injury_days": 0,
        "status": "academy",
        "training_sessions": 0,
        "form": 0,
        "youth_appearances": 0,
        "youth_starts": 0,
        "youth_goals": 0,
        "youth_assists": 0,
        "youth_average_rating": 0.0,
        "youth_minutes": 0,
        "youth_match_form": 0.0,
        "work_rate": rng.randint(42, 88),
        "professionalism": rng.randint(40, 90),
        "coachability": rng.randint(42, 92),
        "injury_proneness": rng.randint(8, 52),
        "career_history": [],
        "recruitment_source": "initial_academy_intake",
    }


class YouthAcademyService:
    @staticmethod
    def ensure(state: Any) -> bool:
        """Create academy data once, only for an academy staff career."""
        if not can_manage_academy(state):
            return False
        if not isinstance(getattr(state, "youth_squad", None), list) or not state.youth_squad:
            state.youth_squad = [_new_prospect(i, getattr(state, "current_club", "Club")) for i in range(1, 19)]
        if not isinstance(getattr(state, "youth_training", None), dict) or not state.youth_training:
            state.youth_training = {"team_focus": "technical", "intensity": "balanced", "last_session_day": -99, "cooldown_until_day": 0}
        else:
            if state.youth_training.get("team_focus") not in FOCUS_ATTRIBUTES:
                state.youth_training["team_focus"] = "technical"
            if state.youth_training.get("intensity") not in INTENSITIES:
                state.youth_training["intensity"] = "balanced"
            state.youth_training.setdefault("last_session_day", -99)
            state.youth_training.setdefault("cooldown_until_day", 0)
        if not isinstance(getattr(state, "youth_history", None), list):
            state.youth_history = []
        if not isinstance(getattr(state, "youth_promotions", None), list):
            state.youth_promotions = []
        if not getattr(state, "youth_team_name", ""):
            state.youth_team_name = f"{state.current_club} U18"
        if not hasattr(state, "youth_budget") or state.youth_budget is None:
            state.youth_budget = 12000
        # Add hidden development traits to old saves without rerolling them on
        # every load. They make long-term development individual rather than
        # treating every player with the same age/ability as identical.
        for player in state.youth_squad:
            seed = sum((i + 1) * ord(ch) for i, ch in enumerate(str(player.get("id", "legacy_youth"))))
            rng = random.Random(seed)
            player.setdefault("work_rate", rng.randint(42, 88))
            player.setdefault("professionalism", rng.randint(40, 90))
            player.setdefault("coachability", rng.randint(42, 92))
            player.setdefault("injury_proneness", rng.randint(8, 52))
            player.setdefault("career_history", [])
            player.setdefault("recruitment_source", "legacy_academy")
            if not player["career_history"]:
                record_player_history(player, state, "academy_intake", "Registered with the academy",
                                      f"Joined the {state.youth_team_name or state.current_club + ' U18'} academy squad.")
        from football_manager.core.youth_pathways import YouthPathwayService
        YouthPathwayService.ensure(state)
        from football_manager.core.youth_scouting import YouthScoutingService
        YouthScoutingService.ensure(state)
        return True

    @staticmethod
    def active_players(state: Any) -> list[dict[str, Any]]:
        YouthAcademyService.ensure(state)
        return [p for p in (getattr(state, "youth_squad", []) or []) if p.get("status", "academy") == "academy"]

    @staticmethod
    def set_team_focus(state: Any, focus: str) -> dict[str, Any]:
        if not YouthAcademyService.ensure(state):
            return {"status": "locked", "message": "Youth academy management is available to Youth Coaches and academy staff."}
        if focus not in FOCUS_ATTRIBUTES:
            return {"status": "invalid", "message": "Choose a recognised training focus."}
        state.youth_training["team_focus"] = focus
        return {"status": "updated", "message": f"Team training focus set to {FOCUS_LABELS[focus]}."}

    @staticmethod
    def set_intensity(state: Any, intensity: str) -> dict[str, Any]:
        if not YouthAcademyService.ensure(state):
            return {"status": "locked", "message": "Youth academy management is not available in your current role."}
        if intensity not in INTENSITIES:
            return {"status": "invalid", "message": "Choose light, balanced or intense training."}
        state.youth_training["intensity"] = intensity
        return {"status": "updated", "message": f"Training intensity set to {intensity.title()}."}

    @staticmethod
    def set_individual_focus(state: Any, player_id: str, focus: str) -> dict[str, Any]:
        if not YouthAcademyService.ensure(state):
            return {"status": "locked", "message": "Youth academy management is not available in your current role."}
        if focus not in FOCUS_ATTRIBUTES:
            return {"status": "invalid", "message": "Choose a recognised development focus."}
        player = next((p for p in state.youth_squad if p.get("id") == player_id and p.get("status", "academy") == "academy"), None)
        if not player:
            return {"status": "missing", "message": "That academy player is unavailable."}
        player["individual_focus"] = focus
        return {"status": "updated", "message": f"{player['name']}'s individual plan is now {FOCUS_LABELS[focus]}."}

    @staticmethod
    def conduct_training(state: Any, seed: int | None = None) -> dict[str, Any]:
        if not YouthAcademyService.ensure(state):
            return {"status": "locked", "message": "Only academy staff can conduct youth-team training."}
        training = state.youth_training
        if int(state.day) < int(training.get("cooldown_until_day", 0)):
            days = int(training["cooldown_until_day"]) - int(state.day)
            return {"status": "cooldown", "days": days, "message": f"The squad needs recovery. Team training is available in {days} day(s)."}
        focus = training.get("team_focus", "technical")
        intensity = training.get("intensity", "balanced")
        settings = INTENSITY_SETTINGS[intensity]
        rng = random.Random(seed if seed is not None else f"{state.current_club}|{state.current_date}|{focus}|{intensity}")
        players = YouthAcademyService.active_players(state)
        trained = 0
        attribute_ticks = 0
        injuries = []
        for player in players:
            if int(player.get("injury_days", 0)) > 0 or float(player.get("fitness", 0)) < 28:
                player["fitness"] = min(100, float(player.get("fitness", 0)) + 1.5)
                continue
            player_focus = player.get("individual_focus") or focus
            attrs = FOCUS_ATTRIBUTES.get(player_focus, FOCUS_ATTRIBUTES[focus])
            gap = max(0, int(player.get("potential", 60)) - int(player.get("overall", 40)))
            age_factor = {15: 1.18, 16: 1.10, 17: 1.0, 18: .83}.get(int(player.get("age", 17)), .8)
            determination = float(player.get("determination", 60)) / 100.0
            work_rate = float(player.get("work_rate", 60)) / 100.0
            professionalism = float(player.get("professionalism", 60)) / 100.0
            coachability = float(player.get("coachability", 60)) / 100.0
            injury_proneness = float(player.get("injury_proneness", 30)) / 100.0
            growth_factor = ((.42 + min(1.0, gap / 28.0) * .60) * age_factor
                             * (.78 + determination * .25)
                             * (.84 + work_rate * .16)
                             * (.82 + professionalism * .18)
                             * (.82 + coachability * .18))
            player_ticks = 0
            for attr in attrs:
                progress = player.setdefault("development_progress", {})
                gain = rng.uniform(.12, .24) * float(settings["load"]) * growth_factor
                progress[attr] = float(progress.get(attr, 0.0)) + gain
                while progress[attr] >= 1.0:
                    current = int(player.setdefault("attributes", {}).get(attr, player.get("overall", 40)))
                    if current < int(player.get("potential", 60)) + 8:
                        player["attributes"][attr] = current + 1
                        attribute_ticks += 1
                        player_ticks += 1
                    progress[attr] -= 1.0
            player["development_xp"] = float(player.get("development_xp", 0.0)) + rng.uniform(2.4, 4.1) * float(settings["load"]) * growth_factor
            while player["development_xp"] >= 100 and int(player.get("overall", 40)) < int(player.get("potential", 60)):
                player["overall"] = int(player.get("overall", 40)) + 1
                player["development_xp"] -= 100
            player["fitness"] = max(20, float(player.get("fitness", 80)) - float(settings["fitness_cost"]) + rng.uniform(-1.0, 1.0))
            player["morale"] = max(0, min(100, int(player.get("morale", 60)) + int(settings["morale"])))
            player["training_sessions"] = int(player.get("training_sessions", 0)) + 1
            # Injury exposure depends on load, current fitness and each
            # player's individual injury-proneness trait.
            load_risk = {"light": .0015, "balanced": .0035, "intense": .009}[intensity]
            risk = (load_risk + max(0, 58 - float(player["fitness"])) * .0012
                    + injury_proneness * .006)
            if rng.random() < risk:
                days = rng.choice((2, 3, 5, 7, 10))
                player["injury_days"] = days
                player["injury_since_day"] = int(state.day)
                injuries.append({"player": player["name"], "days": days})
            record_player_history(player, state, "training", f"{FOCUS_LABELS[player_focus]} training",
                                  f"Completed a {intensity} academy training session.",
                                  {"focus": player_focus, "intensity": intensity,
                                   "attribute_ticks": player_ticks, "fitness": round(float(player["fitness"]), 1),
                                   "development_xp": round(float(player.get("development_xp", 0)), 2)})
            trained += 1
        training["last_session_day"] = int(state.day)
        training["cooldown_until_day"] = int(state.day) + 2
        state.experience = max(0, int(state.experience) + 1)
        state.youth_history.append({
            "day": int(state.day), "date": state.current_date, "kind": "training",
            "title": f"{FOCUS_LABELS[focus]} session", "intensity": intensity,
            "players_trained": trained, "attribute_ticks": attribute_ticks,
            "injuries": deepcopy(injuries),
        })
        state.youth_history = state.youth_history[-100:]
        detail = f"{trained} players completed a {intensity} {FOCUS_LABELS[focus].lower()} session. {attribute_ticks} attribute improvement(s) were recorded."
        if injuries:
            detail += " Injury knocks: " + ", ".join(f"{item['player']} ({item['days']}d)" for item in injuries) + "."
        state.events.append({"day": state.day, "date": state.current_date, "title": "Youth training completed", "detail": detail, "kind": "academy"})
        state.events = state.events[-250:]
        state.morale = max(0, min(100, int(state.morale) + (1 if trained else 0)))
        return {"status": "completed", "message": detail, "players_trained": trained, "attribute_ticks": attribute_ticks, "injuries": injuries}

    @staticmethod
    def recommend_promotion(state: Any, player_id: str) -> dict[str, Any]:
        if not YouthAcademyService.ensure(state):
            return {"status": "locked", "message": "Only academy staff can recommend a youth player."}
        player = next((p for p in state.youth_squad if p.get("id") == player_id and p.get("status", "academy") == "academy"), None)
        if not player:
            return {"status": "missing", "message": "That player is no longer in the academy."}
        if int(player.get("age", 0)) < 16:
            return {"status": "too_young", "message": "The player must be at least 16 before a senior-squad recommendation."}
        if int(player.get("overall", 0)) < 50:
            return {"status": "not_ready", "message": "The player needs more development before a senior-squad recommendation."}
        if any(p.get("player_id") == player_id and p.get("status") == "pending" for p in state.youth_promotions):
            return {"status": "pending", "message": "A recommendation for this player is already awaiting a decision."}
        proposal = {
            "id": f"youth_promotion_{player_id}_{state.day}", "player_id": player_id,
            "player_name": player["name"], "day": int(state.day), "date": state.current_date,
            "response_day": int(state.day) + 2, "status": "pending",
            "overall": int(player["overall"]), "potential": int(player["potential"]),
            "youth_appearances": int(player.get("youth_appearances", 0)),
            "youth_average_rating": float(player.get("youth_average_rating", 0.0)),
            "youth_goals": int(player.get("youth_goals", 0)),
        }
        state.youth_promotions.append(proposal)
        player["promotion_status"] = "pending"
        record_player_history(player, state, "senior_review", "Recommended for senior promotion",
                              "Your academy staff submitted a formal senior-squad recommendation.",
                              {"overall": int(player["overall"]), "potential": int(player["potential"]),
                               "youth_appearances": int(player.get("youth_appearances", 0)),
                               "average_rating": float(player.get("youth_average_rating", 0.0))})
        state.events.append({"day": state.day, "date": state.current_date,
            "title": "Youth player recommended", "detail": f"You submitted {player['name']} for consideration by the senior coaching staff.", "kind": "academy"})
        state.events = state.events[-250:]
        return {"status": "submitted", "message": f"Recommendation submitted for {player['name']}. The senior staff will respond in two days."}

    @staticmethod
    def process_day(state: Any) -> list[dict[str, Any]]:
        """Recover youth players and resolve senior-squad recommendations."""
        if not getattr(state, "current_job_id", None) or not can_view_academy(state):
            return []
        if not getattr(state, "youth_squad", None):
            return []
        for player in state.youth_squad:
            if int(player.get("injury_days", 0)) > 0:
                player["injury_days"] = max(0, int(player["injury_days"]) - 1)
            else:
                player["fitness"] = min(100, float(player.get("fitness", 75)) + 2.0)
        outcomes = []
        for proposal in state.youth_promotions:
            if proposal.get("status") != "pending" or int(proposal.get("response_day", 999999)) > int(state.day):
                continue
            player = next((p for p in state.youth_squad if p.get("id") == proposal.get("player_id")), None)
            if not player or player.get("status") != "academy":
                proposal["status"] = "withdrawn"
                continue
            appearances = int(player.get("youth_appearances", 0))
            average_rating = float(player.get("youth_average_rating", 0.0))
            performance_boost = (max(0.0, average_rating - 6.0) * 2.4
                                 + min(8, appearances) * .65
                                 + min(6, int(player.get("youth_goals", 0))) * .35)
            trust = max(12, min(94, 22 + (int(player.get("overall", 40)) - 45) * 2.4
                                + (int(player.get("potential", 60)) - 60) * .65
                                + int(getattr(state, "reputation", 0)) * .12
                                + int(getattr(state, "experience", 0)) * .2
                                + performance_boost))
            rng = random.Random(f"{proposal['id']}|{proposal['response_day']}")
            approved = rng.uniform(0, 100) <= trust
            proposal["status"] = "approved" if approved else "declined"
            proposal["trust_chance"] = round(trust)
            player["promotion_status"] = proposal["status"]
            if approved:
                from football_manager.core.squad import ensure_squad
                ensure_squad(state)
                senior_id = f"senior_{player['id']}"
                if not any(p.get("id") == senior_id for p in state.squad):
                    state.squad.append({
                        "id": senior_id, "name": player["name"], "position": player["position"],
                        "overall": int(player["overall"]), "technical": int(player.get("technical", player["overall"])),
                        "physical": int(player.get("physical", player["overall"])), "mental": int(player.get("mental", player["overall"])),
                        "fitness": int(player.get("fitness", 75)), "morale": int(player.get("morale", 60)),
                        "sharpness": 45, "form": 0, "injury_days": int(player.get("injury_days", 0)), "suspended": False,
                    })
                player["status"] = "promoted"
                record_player_history(player, state, "promotion", "Promoted to senior squad",
                                      "The senior coaching staff approved the academy recommendation.",
                                      {"overall": int(player.get("overall", 0)), "trust_chance": round(trust)})
                contract = player.get("contract")
                if isinstance(contract, dict) and contract.get("status") == "active":
                    contract["status"] = "transitioned_to_senior"
                outcome = {"kind": "promotion", "status": "approved", "player": player["name"], "trust": round(trust)}
                title = "Youth player promoted"
                detail = f"The senior staff approved your recommendation. {player['name']} has joined the senior squad."
                subject = f"Academy promotion approved: {player['name']}"
            else:
                record_player_history(player, state, "senior_review", "Senior promotion deferred",
                                      "The senior coaching staff decided the player should continue developing.",
                                      {"trust_chance": round(trust)})
                outcome = {"kind": "promotion", "status": "declined", "player": player["name"], "trust": round(trust)}
                title = "Youth promotion recommendation declined"
                detail = f"The senior staff decided that {player['name']} should continue developing with the academy."
                subject = f"Academy decision: {player['name']}"
            outcomes.append(outcome)
            state.youth_history.append({"day": state.day, "date": state.current_date,
                                        "kind": "promotion", "title": title,
                                        "player": player["name"], "status": proposal["status"]})
            state.youth_history = state.youth_history[-100:]
            state.events.append({"day": state.day, "date": state.current_date, "title": title, "detail": detail, "kind": "academy"})
            state.inbox.append({"id": f"academy_mail_{len(state.inbox)+1}_{state.day}", "day": state.day,
                                "date": state.current_date, "subject": subject, "body": detail,
                                "kind": "academy", "read": False, "related_id": proposal["id"]})
        # Academy-to-senior opportunities share the same career clock.
        from football_manager.core.youth_pathways import YouthPathwayService
        outcomes.extend(YouthPathwayService.process_day(state))
        from football_manager.core.youth_scouting import YouthScoutingService
        outcomes.extend(YouthScoutingService.process_day(state))
        state.events = state.events[-250:]
        state.inbox = state.inbox[-250:]
        return outcomes

    @staticmethod
    def overview(state: Any) -> dict[str, Any]:
        YouthAcademyService.ensure(state)
        players = YouthAcademyService.active_players(state)
        if not players:
            return {"players": 0, "average_ability": 0, "average_potential": 0, "average_fitness": 0, "promoted": 0}
        return {
            "players": len(players),
            "average_ability": round(sum(int(p.get("overall", 0)) for p in players) / len(players)),
            "average_potential": round(sum(int(p.get("potential", 0)) for p in players) / len(players)),
            "average_fitness": round(sum(float(p.get("fitness", 0)) for p in players) / len(players)),
            "promoted": sum(1 for p in getattr(state, "youth_squad", []) if p.get("status") == "promoted"),
        }
