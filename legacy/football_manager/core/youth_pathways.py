"""Youth-to-senior development pathways: invitations, loans and contracts.

All opportunities are simulated career decisions. Clubs/opponents are fictional
provisional entries until the verified club/player data milestone.
"""
from __future__ import annotations

from copy import deepcopy
import random
from typing import Any

from football_manager.core.youth_history import record_player_history

PATHWAYS = {
    "academy_graduate": {
        "label": "Academy graduate",
        "description": "Build a complete foundation, earn senior consideration and prepare for a first-team squad place.",
        "target": "Reach 55 overall and become eligible for a senior review.",
    },
    "first_team_bridge": {
        "label": "First-team bridge",
        "description": "Introduce the prospect to senior training, tempo and physical demands without rushing promotion.",
        "target": "Complete a senior training block and reach 52 overall.",
    },
    "loan_development": {
        "label": "Loan development",
        "description": "Use competitive minutes away from the academy to accelerate decision-making and match experience.",
        "target": "Complete a loan spell with an average rating of at least 6.5.",
    },
    "specialist": {
        "label": "Specialist development",
        "description": "Concentrate on one role-defining attribute while protecting the player's wider development.",
        "target": "Raise the chosen role attribute to 65.",
    },
}

LOAN_DESTINATIONS = (
    ("Northbridge Town", 43), ("Riverside Athletic", 47),
    ("Westport FC", 51), ("County Borough", 45),
    ("Eastvale United", 49),
)


def _clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def _player(state: Any, player_id: str, *, available: bool = True):
    for player in getattr(state, "youth_squad", []) or []:
        if player.get("id") != player_id:
            continue
        if available and player.get("status", "academy") not in ("academy",):
            return None
        return player
    return None


def _notify(state: Any, title: str, detail: str, subject: str | None = None, related_id: str | None = None):
    state.events.append({"day": int(state.day), "date": state.current_date,
                         "title": title, "detail": detail, "kind": "academy_pathway"})
    state.events = state.events[-250:]
    if subject:
        state.inbox.append({"id": f"pathway_mail_{len(state.inbox)+1}_{state.day}",
                            "day": int(state.day), "date": state.current_date,
                            "subject": subject, "body": detail, "kind": "academy_pathway",
                            "read": False, "related_id": related_id})
        state.inbox = state.inbox[-250:]


class YouthPathwayService:
    @staticmethod
    def ensure(state: Any) -> None:
        for field in ("youth_training_invites", "youth_loans", "youth_contract_offers", "youth_pathway_history"):
            if not isinstance(getattr(state, field, None), list):
                setattr(state, field, [])
        for player in getattr(state, "youth_squad", []) or []:
            player.setdefault("development_pathway", "academy_graduate")
            player.setdefault("pathway_stage", "foundation")
            player.setdefault("pathway_progress", 0)
            player.setdefault("first_team_training_count", 0)
            player.setdefault("first_team_training_until_day", 0)
            player.setdefault("loan_appearances", 0)
            player.setdefault("loan_average_rating", 0.0)
            player.setdefault("completed_loans", 0)
            player.setdefault("contract", None)
            player.setdefault("pathway_specialism", player.get("individual_focus") or "technical")

    @staticmethod
    def set_pathway(state: Any, player_id: str, pathway: str, specialism: str | None = None) -> dict[str, Any]:
        from football_manager.core.youth_academy import can_manage_academy
        if not can_manage_academy(state):
            return {"status": "locked", "message": "Only academy management staff can change player pathways."}
        YouthPathwayService.ensure(state)
        player = _player(state, player_id)
        if not player:
            return {"status": "unavailable", "message": "Only an active academy player can be assigned a pathway."}
        if pathway not in PATHWAYS:
            return {"status": "invalid", "message": "Choose a valid development pathway."}
        player["development_pathway"] = pathway
        player["pathway_stage"] = "foundation"
        player["pathway_progress"] = 0
        if specialism:
            player["pathway_specialism"] = str(specialism)
        state.youth_pathway_history.append({"day": int(state.day), "date": state.current_date,
                                            "player_id": player_id, "player_name": player["name"],
                                            "kind": "pathway_set", "pathway": pathway})
        record_player_history(player, state, "pathway", "Development pathway changed",
                              f"Assigned to the {PATHWAYS[pathway]['label']} pathway.", {"pathway": pathway})
        _notify(state, "Development pathway assigned",
                f"{player['name']} will follow the {PATHWAYS[pathway]['label']} pathway.")
        return {"status": "updated", "message": f"{PATHWAYS[pathway]['label']} pathway assigned to {player['name']}."}

    @staticmethod
    def request_first_team_invite(state: Any, player_id: str) -> dict[str, Any]:
        from football_manager.core.youth_academy import can_manage_academy
        if not can_manage_academy(state):
            return {"status": "locked", "message": "Only academy management staff can request first-team training."}
        YouthPathwayService.ensure(state)
        player = _player(state, player_id)
        if not player:
            return {"status": "unavailable", "message": "That player is not currently available in the academy."}
        if int(player.get("age", 0)) < 16:
            return {"status": "too_young", "message": "The senior training environment is restricted to prospects aged 16 or older."}
        if int(player.get("overall", 0)) < 45:
            return {"status": "not_ready", "message": "The player needs more physical and technical preparation first."}
        pending = next((x for x in state.youth_training_invites if x.get("player_id") == player_id and x.get("status") == "pending"), None)
        if pending:
            return {"status": "pending", "message": "A first-team training request is already awaiting a decision."}
        if any(x.get("player_id") == player_id and x.get("status") in ("pending", "active") for x in state.youth_loans):
            return {"status": "loan_pending", "message": "Resolve the player's loan situation before requesting senior training."}
        if player.get("first_team_training_active"):
            return {"status": "training_active", "message": "The player is already completing a first-team training block."}
        cooldown = int(player.get("training_invite_cooldown_until", 0))
        if int(state.day) < cooldown:
            return {"status": "cooldown", "days": cooldown-int(state.day), "message": f"The senior staff want more time before another request ({cooldown-int(state.day)} day(s))."}
        request_id = f"senior_invite_{player_id}_{state.day}"
        request = {"id": request_id, "player_id": player_id, "player_name": player["name"],
                   "created_day": int(state.day), "response_day": int(state.day)+2,
                   "status": "pending", "training_days": 5}
        state.youth_training_invites.append(request)
        player["training_invite_cooldown_until"] = int(state.day) + 21
        player["last_training_invite_id"] = request_id
        record_player_history(player, state, "senior_training", "First-team training requested",
                              "Academy staff requested a five-day senior training block.")
        _notify(state, "Senior training request submitted",
                f"You asked the senior coaching staff to invite {player['name']} to a five-day first-team training block. A decision is expected in two days.",
                f"First-team training request: {player['name']}", request_id)
        return {"status": "submitted", "message": f"Training request submitted for {player['name']}. The senior staff will respond in two days."}

    @staticmethod
    def request_loan(state: Any, player_id: str, duration_days: int = 42) -> dict[str, Any]:
        from football_manager.core.youth_academy import can_manage_academy
        if not can_manage_academy(state):
            return {"status": "locked", "message": "Only academy management staff can arrange youth loans."}
        YouthPathwayService.ensure(state)
        player = _player(state, player_id)
        if not player:
            return {"status": "unavailable", "message": "Only an active academy player can be considered for a loan."}
        if int(player.get("age", 0)) < 16:
            return {"status": "too_young", "message": "The player must be at least 16 before going on loan."}
        if int(player.get("overall", 0)) < 43:
            return {"status": "not_ready", "message": "The player needs more development before a competitive loan."}
        if any(x.get("player_id") == player_id and x.get("status") in ("pending", "active") for x in state.youth_loans):
            return {"status": "already_loaned", "message": "A loan request or active loan already exists for this player."}
        if any(x.get("player_id") == player_id and x.get("status") == "pending" for x in state.youth_training_invites) or player.get("first_team_training_active"):
            return {"status": "training_pending", "message": "Complete or resolve the first-team training opportunity before requesting a loan."}
        if duration_days not in (28, 42, 56):
            return {"status": "invalid_duration", "message": "Choose a four, six or eight-week loan."}
        seed = sum(ord(c) for c in f"{player_id}|{state.current_club}|{state.day}")
        destination, level = LOAN_DESTINATIONS[seed % len(LOAN_DESTINATIONS)]
        loan_id = f"loan_{player_id}_{state.day}"
        loan = {"id": loan_id, "player_id": player_id, "player_name": player["name"],
                "destination": destination, "destination_level": level,
                "created_day": int(state.day), "response_day": int(state.day)+3,
                "duration_days": int(duration_days), "status": "pending",
                "appearances": 0, "goals": 0, "assists": 0, "minutes": 0,
                "rating_total": 0.0, "average_rating": 0.0, "next_report_day": None}
        state.youth_loans.append(loan)
        record_player_history(player, state, "loan", "Loan enquiry submitted",
                              f"A {duration_days}-day loan enquiry was sent to {destination}.",
                              {"destination": destination, "duration_days": duration_days})
        _notify(state, "Loan enquiry sent",
                f"A {duration_days}-day loan enquiry for {player['name']} has been sent to {destination}. The club will respond in three days.",
                f"Loan enquiry: {player['name']}", loan_id)
        return {"status": "submitted", "message": f"Loan enquiry sent to {destination} for {player['name']}. Response expected in three days."}

    @staticmethod
    def offer_contract(state: Any, player_id: str, contract_type: str = "scholarship", duration_days: int = 180) -> dict[str, Any]:
        from football_manager.core.youth_academy import can_manage_academy
        if not can_manage_academy(state):
            return {"status": "locked", "message": "Only academy management staff can offer youth contracts."}
        YouthPathwayService.ensure(state)
        player = _player(state, player_id)
        if not player:
            return {"status": "unavailable", "message": "Only an active academy player can receive a new academy contract."}
        if int(player.get("age", 0)) < 16:
            return {"status": "too_young", "message": "The player is not yet eligible for a formal academy contract offer."}
        if contract_type not in ("scholarship", "youth_pro") or duration_days not in (90, 180, 365):
            return {"status": "invalid", "message": "Choose a scholarship or youth professional contract with a valid duration."}
        active = player.get("contract")
        if isinstance(active, dict) and active.get("status") == "active":
            return {"status": "already_contracted", "message": "This player already has an active academy contract."}
        if any(x.get("player_id") == player_id and x.get("status") == "pending" for x in state.youth_contract_offers):
            return {"status": "pending", "message": "A contract offer is already awaiting the player's decision."}
        overall = int(player.get("overall", 40)); potential = int(player.get("potential", 60))
        weekly_wage = (22 + potential // 5) if contract_type == "scholarship" else (38 + overall // 2 + potential // 4)
        signing_cost = weekly_wage * (1 if contract_type == "scholarship" else 2)
        if int(getattr(state, "youth_budget", 0)) < signing_cost:
            return {"status": "insufficient_budget", "message": "The academy budget cannot cover the proposed signing cost."}
        offer_id = f"contract_{player_id}_{state.day}"
        offer = {"id": offer_id, "player_id": player_id, "player_name": player["name"],
                 "contract_type": contract_type, "duration_days": int(duration_days),
                 "weekly_wage": int(weekly_wage), "signing_cost": int(signing_cost),
                 "created_day": int(state.day), "response_day": int(state.day)+3,
                 "status": "pending"}
        state.youth_contract_offers.append(offer)
        record_player_history(player, state, "contract", "Academy contract offered",
                              f"A {contract_type.replace('_',' ')} offer was submitted for {duration_days} days at {weekly_wage} per week.",
                              {"contract_type": contract_type, "duration_days": duration_days, "weekly_wage": weekly_wage})
        _notify(state, "Academy contract offered",
                f"You offered {player['name']} a {contract_type.replace('_',' ')} contract for {duration_days} days at {weekly_wage} per week. A decision is expected in three days.",
                f"Contract offer: {player['name']}", offer_id)
        return {"status": "submitted", "message": f"Contract offer sent to {player['name']}. The player will respond in three days."}

    @staticmethod
    def _decision_chance(player: dict[str, Any], *, kind: str, state: Any) -> float:
        overall = int(player.get("overall", 40)); potential = int(player.get("potential", 60))
        morale = int(player.get("morale", 60)); form = float(player.get("youth_match_form", 0))
        if kind == "training":
            chance = 30 + (overall-45)*1.8 + (potential-60)*.55 + (morale-55)*.20 + form*3 + int(getattr(state, "reputation", 0))*.08
        elif kind == "loan":
            chance = 35 + (overall-43)*1.35 + (potential-60)*.60 + (morale-55)*.18 + form*2
        else:
            chance = 38 + (morale-50)*.35 + (potential-60)*.75 + (overall-45)*.45
        return _clamp(chance, 8, 94)

    @staticmethod
    def _mail_decision(state: Any, subject: str, message: str, related_id: str):
        _notify(state, subject, message, subject, related_id)

    @staticmethod
    def process_day(state: Any) -> list[dict[str, Any]]:
        """Resolve pending opportunities, simulate loan weeks and progress pathways."""
        YouthPathwayService.ensure(state)
        if not getattr(state, "youth_squad", None):
            return []
        outcomes: list[dict[str, Any]] = []
        players = {p.get("id"): p for p in state.youth_squad}

        # First-team exposure: a short block that carries real training load and XP.
        for player in state.youth_squad:
            until = int(player.get("first_team_training_until_day", 0))
            if until >= int(state.day) and player.get("first_team_training_active"):
                player["development_xp"] = round(float(player.get("development_xp", 0)) + .8, 2)
                player["fitness"] = max(25, float(player.get("fitness", 75)) - 1.1)
                player["first_team_training_days_completed"] = int(player.get("first_team_training_days_completed", 0)) + 1
            elif player.get("first_team_training_active") and until < int(state.day):
                player["first_team_training_active"] = False
                state.youth_pathway_history.append({"day": int(state.day), "date": state.current_date,
                                                    "kind": "training_block_complete", "player_id": player["id"],
                                                    "player_name": player["name"]})
                record_player_history(player, state, "senior_training", "First-team training block completed",
                                      f"Completed a five-day senior training block. Total completed days: {int(player.get('first_team_training_days_completed', 0))}.",
                                      {"days_completed": int(player.get("first_team_training_days_completed", 0)),
                                       "training_blocks": int(player.get("first_team_training_count", 0))})
                _notify(state, "First-team training block completed",
                        f"{player['name']} completed a senior training block. Their experience and fitness report is available.",
                        f"Senior training report: {player['name']}")

        for request in state.youth_training_invites:
            if request.get("status") != "pending" or int(request.get("response_day", 10**9)) > int(state.day):
                continue
            player = players.get(request.get("player_id"))
            if not player or player.get("status") != "academy":
                request["status"] = "withdrawn"
                continue
            chance = YouthPathwayService._decision_chance(player, kind="training", state=state)
            rng = random.Random(f"{request['id']}|{request['response_day']}")
            accepted = rng.random() * 100 <= chance
            request["status"] = "accepted" if accepted else "declined"
            request["decision_chance"] = round(chance)
            if accepted:
                record_player_history(player, state, "senior_training", "First-team training approved",
                                      "Senior staff approved a five-day training block.")
                player["first_team_training_active"] = True
                player["first_team_training_until_day"] = int(state.day) + int(request.get("training_days", 5))
                player["first_team_training_days_completed"] = 0
                player["first_team_training_count"] = int(player.get("first_team_training_count", 0)) + 1
                message = f"The senior manager approved {player['name']} for a five-day first-team training block."
                outcomes.append({"kind": "training_invite", "status": "accepted", "player": player["name"]})
            else:
                record_player_history(player, state, "senior_training", "First-team training declined",
                                      "Senior staff declined the request; the player remains in the academy.")
                message = f"The senior manager declined the request for {player['name']}. The player will remain in the academy." 
                outcomes.append({"kind": "training_invite", "status": "declined", "player": player["name"]})
            self_title = "First-team training invitation accepted" if accepted else "First-team training invitation declined"
            state.youth_pathway_history.append({"day": int(state.day), "date": state.current_date,
                                                "kind": "training_invite", "player_id": player["id"],
                                                "status": request["status"]})
            YouthPathwayService._mail_decision(state, self_title, message, request["id"])

        for loan in state.youth_loans:
            player = players.get(loan.get("player_id"))
            if loan.get("status") == "pending" and int(loan.get("response_day", 10**9)) <= int(state.day):
                if not player or player.get("status") != "academy":
                    loan["status"] = "withdrawn"
                    continue
                chance = YouthPathwayService._decision_chance(player, kind="loan", state=state)
                rng = random.Random(f"{loan['id']}|{loan['response_day']}")
                accepted = rng.random() * 100 <= chance
                loan["status"] = "active" if accepted else "declined"
                loan["decision_chance"] = round(chance)
                if accepted:
                    record_player_history(player, state, "loan", "Loan approved",
                                          f"Loan to {loan['destination']} approved for {loan['duration_days']} days.",
                                          {"destination": loan["destination"], "duration_days": loan["duration_days"]})
                    player["status"] = "loaned"
                    loan["start_day"] = int(state.day)
                    loan["end_day"] = int(state.day) + int(loan["duration_days"])
                    loan["next_report_day"] = int(state.day) + 7
                    player["active_loan_id"] = loan["id"]
                    message = f"{player['name']} accepted a loan to {loan['destination']} for {loan['duration_days']} days. Weekly reports will arrive in your inbox."
                else:
                    record_player_history(player, state, "loan", "Loan enquiry declined",
                                          f"{loan['destination']} decided not to proceed with the loan.")
                    message = f"{loan['destination']} decided not to proceed with a loan for {player['name']}."
                outcomes.append({"kind": "loan", "status": loan["status"], "player": loan.get("player_name")})
                YouthPathwayService._mail_decision(state, "Loan approved" if accepted else "Loan enquiry declined", message, loan["id"])

            if loan.get("status") != "active" or not player:
                continue
            # Weekly loan reports simulate minutes and performance with player ability,
            # fitness and destination level as the main contributors.
            if int(loan.get("next_report_day", 10**9)) <= int(state.day):
                report_rng = random.Random(f"{loan['id']}|report|{loan['next_report_day']}")
                availability = _clamp(float(player.get("fitness", 70)) * .62 + int(player.get("overall", 40))*.25, 12, 96)
                appeared = report_rng.random()*100 <= availability
                report = {"day": int(state.day), "date": state.current_date, "appeared": appeared,
                          "minutes": report_rng.choice((0, 15, 30, 45, 60, 75, 90)) if appeared else 0,
                          "rating": 0.0, "goals": 0, "assists": 0}
                if appeared:
                    rating = _clamp(6.05 + (int(player.get("overall", 40))-48)*.025
                                    + (int(loan.get("destination_level", 45))-45)*.018
                                    + report_rng.uniform(-.75, .85), 4.8, 9.2)
                    goals = 1 if player.get("position") in ("ST", "AM", "RW", "LW", "W") and report_rng.random() < .23 else 0
                    assists = 1 if player.get("position") in ("AM", "RW", "LW", "W", "CM") and report_rng.random() < .18 else 0
                    report.update({"rating": round(rating, 2), "goals": goals, "assists": assists})
                    loan["appearances"] = int(loan.get("appearances", 0)) + 1
                    loan["minutes"] = int(loan.get("minutes", 0)) + int(report["minutes"])
                    loan["goals"] = int(loan.get("goals", 0)) + goals
                    loan["assists"] = int(loan.get("assists", 0)) + assists
                    loan["rating_total"] = round(float(loan.get("rating_total", 0)) + rating, 2)
                    loan["average_rating"] = round(float(loan["rating_total"]) / int(loan["appearances"]), 2)
                    player["loan_appearances"] = int(player.get("loan_appearances", 0)) + 1
                    player["loan_average_rating"] = loan["average_rating"]
                    player["development_xp"] = round(float(player.get("development_xp", 0)) + max(.5, (rating-5.8)*.7), 2)
                    player["fitness"] = max(25, float(player.get("fitness", 75)) - 3.5)
                    player["morale"] = int(_clamp(int(player.get("morale", 60)) + round(rating-6.2), 0, 100))
                    record_player_history(player, state, "loan_match", f"Loan appearance for {loan['destination']}",
                                          f"Played {report['minutes']} minutes and received a {rating:.2f} rating.",
                                          {"rating": round(rating, 2), "minutes": report["minutes"],
                                           "goals": goals, "assists": assists, "destination": loan["destination"]})
                loan.setdefault("reports", []).append(report)
                loan["reports"] = loan["reports"][-20:]
                loan["next_report_day"] = int(loan["next_report_day"]) + 7
                msg = (f"{player['name']} {'played' if appeared else 'was not selected'} for {loan['destination']}. "
                       f"Rating: {report['rating'] if appeared else 'N/A'}; appearances: {loan.get('appearances', 0)}; "
                       f"average: {loan.get('average_rating', 0):.2f}.")
                _notify(state, "Loan progress report", msg, f"Loan report: {player['name']}", loan["id"])
                outcomes.append({"kind": "loan_report", "player": player["name"], "appeared": appeared,
                                 "rating": report["rating"]})
            if int(state.day) >= int(loan.get("end_day", 10**9)):
                loan["status"] = "completed"
                loan["completed_day"] = int(state.day)
                player["status"] = "academy"
                player.pop("active_loan_id", None)
                player["completed_loans"] = int(player.get("completed_loans", 0)) + 1
                record_player_history(player, state, "loan_return", "Returned from loan",
                                      f"Returned from {loan['destination']} after {loan.get('appearances', 0)} appearances, "
                                      f"{loan.get('minutes', 0)} minutes and a {float(loan.get('average_rating', 0)):.2f} average rating.",
                                      {"destination": loan["destination"], "appearances": int(loan.get("appearances", 0)),
                                       "minutes": int(loan.get("minutes", 0)), "average_rating": float(loan.get("average_rating", 0))})
                bonus = max(1.0, min(8.0, float(loan.get("average_rating", 6.0))-5.2))
                player["development_xp"] = round(float(player.get("development_xp", 0)) + bonus, 2)
                player["fitness"] = min(92, float(player.get("fitness", 70)) + 12)
                player["morale"] = int(_clamp(int(player.get("morale", 60)) + (4 if float(loan.get("average_rating", 0)) >= 6.5 else -2), 0, 100))
                msg = f"{player['name']} has returned from {loan['destination']}. {loan.get('appearances', 0)} appearances, average rating {loan.get('average_rating', 0):.2f}."
                _notify(state, "Youth player returned from loan", msg, f"Loan completed: {player['name']}", loan["id"])
                outcomes.append({"kind": "loan", "status": "completed", "player": player["name"]})

        for offer in state.youth_contract_offers:
            if offer.get("status") != "pending" or int(offer.get("response_day", 10**9)) > int(state.day):
                continue
            player = players.get(offer.get("player_id"))
            if not player or player.get("status") != "academy":
                offer["status"] = "withdrawn"
                continue
            chance = YouthPathwayService._decision_chance(player, kind="contract", state=state)
            # Adequate wage terms improve acceptance, but high-potential prospects can still seek a better route.
            wage = int(offer.get("weekly_wage", 0))
            chance = _clamp(chance + min(12, wage*.08) - max(0, int(player.get("potential", 60))-75)*.35, 8, 96)
            rng = random.Random(f"{offer['id']}|{offer['response_day']}")
            accepted = rng.random()*100 <= chance
            if int(getattr(state, "youth_budget", 0)) < int(offer.get("signing_cost", 0)):
                accepted = False
                offer["status"] = "budget_declined"
                message = f"The academy could no longer afford the proposed terms for {player['name']}."
            elif accepted:
                offer["status"] = "accepted"
                state.youth_budget = max(0, int(state.youth_budget)-int(offer.get("signing_cost", 0)))
                record_player_history(player, state, "contract", "Academy contract accepted",
                                      f"Accepted a {offer['contract_type'].replace('_',' ')} contract for {offer['duration_days']} days at {offer['weekly_wage']} per week.",
                                      {"contract_type": offer["contract_type"], "duration_days": offer["duration_days"],
                                       "weekly_wage": offer["weekly_wage"]})
                player["contract"] = {"type": offer["contract_type"], "status": "active",
                                      "start_day": int(state.day), "end_day": int(state.day)+int(offer["duration_days"]),
                                      "duration_days": int(offer["duration_days"]),
                                      "weekly_wage": int(offer["weekly_wage"]), "wage_last_paid_day": int(state.day)}
                message = f"{player['name']} accepted a {offer['contract_type'].replace('_',' ')} contract for {offer['duration_days']} days at {offer['weekly_wage']} per week."
            else:
                offer["status"] = "declined"
                record_player_history(player, state, "contract", "Academy contract declined",
                                      "The player declined the contract offer; consider improving the terms or morale.")
                message = f"{player['name']} declined the academy contract offer. Consider improving the terms or the player's morale."
            offer["decision_chance"] = round(chance)
            outcomes.append({"kind": "contract", "status": offer["status"], "player": player["name"]})
            YouthPathwayService._mail_decision(state, "Academy contract accepted" if offer["status"] == "accepted" else "Academy contract decision", message, offer["id"])

        # Contract wages are charged seven days after the previous payment,
        # relative to the individual contract start date.
        for player in state.youth_squad:
            contract = player.get("contract")
            if not isinstance(contract, dict) or contract.get("status") != "active":
                continue
            if int(state.day) >= int(contract.get("end_day", 0)):
                contract["status"] = "expired"
                record_player_history(player, state, "contract", "Academy contract expired",
                                      "The player's academy contract reached its expiry date.")
                _notify(state, "Academy contract expired", f"The academy contract for {player['name']} has expired.", f"Contract expired: {player['name']}")
                continue
            last_paid = int(contract.get("wage_last_paid_day", contract.get("start_day", state.day)))
            if int(state.day) - last_paid < 7:
                continue
            wage = int(contract.get("weekly_wage", 0))
            if int(getattr(state, "youth_budget", 0)) >= wage:
                state.youth_budget -= wage
                contract["wage_last_paid_day"] = int(state.day)
            else:
                contract["status"] = "budget_ended"
                record_player_history(player, state, "contract", "Academy contract ended",
                                      "The academy budget could not cover the weekly wage, so the contract ended.",
                                      {"weekly_wage": wage, "remaining_budget": int(getattr(state, "youth_budget", 0))})
                _notify(state, "Academy contract ended", f"The academy budget could not cover {player['name']}'s weekly wage. The contract has been ended.", f"Contract ended: {player['name']}")

        YouthPathwayService.refresh_pathways(state)
        state.youth_pathway_history = state.youth_pathway_history[-200:]
        return outcomes

    @staticmethod
    def refresh_pathways(state: Any) -> None:
        for player in getattr(state, "youth_squad", []) or []:
            pathway = player.get("development_pathway", "academy_graduate")
            if pathway not in PATHWAYS:
                pathway = "academy_graduate"
                player["development_pathway"] = pathway
            stage = "foundation"
            progress = 10
            overall = int(player.get("overall", 0))
            if pathway == "academy_graduate":
                progress = _clamp((overall / 55) * 100, 0, 100)
                if player.get("status") == "promoted": stage = "completed"
                elif overall >= 55: stage = "milestone_reached"
                else: stage = "progressing" if progress >= 35 else "foundation"
            elif pathway == "first_team_bridge":
                invites = int(player.get("first_team_training_count", 0))
                progress = min(100, invites*38 + min(24, max(0, overall-45)*2))
                if player.get("status") == "promoted": stage = "completed"
                elif invites >= 1 and overall >= 52: stage = "milestone_reached"
                else: stage = "progressing" if invites else "foundation"
            elif pathway == "loan_development":
                loan_avg = float(player.get("loan_average_rating", 0))
                completed = int(player.get("completed_loans", 0))
                progress = min(100, completed*55 + max(0, loan_avg-5.5)*18)
                if player.get("status") == "promoted": stage = "completed"
                elif completed and loan_avg >= 6.5: stage = "milestone_reached"
                else: stage = "progressing" if completed or player.get("status") == "loaned" else "foundation"
            else:
                from football_manager.core.youth_academy import FOCUS_ATTRIBUTES
                focus = player.get("pathway_specialism") or player.get("individual_focus") or "technical"
                attrs = FOCUS_ATTRIBUTES.get(focus, FOCUS_ATTRIBUTES["technical"])
                values = [int(player.get("attributes", {}).get(attr, 40)) for attr in attrs]
                average = sum(values)/len(values) if values else 40
                progress = _clamp((average/65)*100, 0, 100)
                if player.get("status") == "promoted": stage = "completed"
                elif average >= 65: stage = "milestone_reached"
                else: stage = "progressing" if average >= 48 else "foundation"
            player["pathway_stage"] = stage
            player["pathway_progress"] = round(progress)

    @staticmethod
    def summary(state: Any, player_id: str) -> dict[str, Any]:
        YouthPathwayService.ensure(state)
        player = _player(state, player_id, available=False)
        if not player:
            return {}
        pathway = player.get("development_pathway", "academy_graduate")
        loans = [x for x in state.youth_loans if x.get("player_id") == player_id]
        invites = [x for x in state.youth_training_invites if x.get("player_id") == player_id]
        offers = [x for x in state.youth_contract_offers if x.get("player_id") == player_id]
        contract = player.get("contract") or {}
        return {
            "pathway": pathway, "label": PATHWAYS.get(pathway, PATHWAYS["academy_graduate"])["label"],
            "description": PATHWAYS.get(pathway, PATHWAYS["academy_graduate"])["description"],
            "target": PATHWAYS.get(pathway, PATHWAYS["academy_graduate"])["target"],
            "stage": player.get("pathway_stage", "foundation"),
            "progress": int(player.get("pathway_progress", 0)),
            "training_active": bool(player.get("first_team_training_active")),
            "training_days_completed": int(player.get("first_team_training_days_completed", 0)),
            "training_invites": len(invites), "loans": loans[-3:], "contract": deepcopy(contract),
            "pending_training": any(x.get("status") == "pending" for x in invites),
            "pending_loan": any(x.get("status") == "pending" for x in loans),
            "pending_contract": any(x.get("status") == "pending" for x in offers),
        }
