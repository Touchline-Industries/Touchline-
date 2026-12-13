"""Squad registration, formation templates and team-sheet validation.
Premier League and La Liga clubs use their bundled EA FC 26 snapshots; other clubs retain
clearly labelled generic registrations until their league update is added.
"""
from __future__ import annotations
from copy import deepcopy

FORMATIONS = {
    "4-3-3": ["GK","RB","RCB","LCB","LB","DM","RCM","LCM","RW","ST","LW"],
    "4-2-3-1": ["GK","RB","RCB","LCB","LB","RDM","LDM","RW","AM","LW","ST"],
    "4-4-2": ["GK","RB","RCB","LCB","LB","RM","RCM","LCM","LM","RST","LST"],
    "3-5-2": ["GK","RCB","CB","LCB","RWB","RCM","DM","LCM","LWB","RST","LST"],
    "3-4-2-1": ["GK","RCB","CB","LCB","RWB","RCM","LCM","LWB","RAM","LAM","ST"],
    "4-1-4-1": ["GK","RB","RCB","LCB","LB","DM","RM","RCM","LCM","LM","ST"],
    "4-2-2-2": ["GK","RB","RCB","LCB","LB","RDM","LDM","RAM","LAM","RST","LST"],
    "5-3-2": ["GK","RWB","RCB","CB","LCB","LWB","RCM","CM","LCM","RST","LST"],
}

ROLE_BY_POSITION = {
    "GK":["Goalkeeper","Sweeper Keeper"],
    "RB":["Full Back","Wing Back","Inverted Full Back"], "LB":["Full Back","Wing Back","Inverted Full Back"],
    "RWB":["Wing Back","Complete Wing Back"], "LWB":["Wing Back","Complete Wing Back"],
    "RCB":["Central Defender","Ball-Playing Defender","Stopper"], "LCB":["Central Defender","Ball-Playing Defender","Stopper"], "CB":["Central Defender","Ball-Playing Defender","Stopper"],
    "DM":["Anchor","Deep-Lying Playmaker","Half Back"], "RDM":["Anchor","Ball-Winner","Deep-Lying Playmaker"], "LDM":["Anchor","Ball-Winner","Deep-Lying Playmaker"],
    "RCM":["Box-to-Box","Mezzala","Deep-Lying Playmaker"], "LCM":["Box-to-Box","Mezzala","Deep-Lying Playmaker"], "CM":["Box-to-Box","Central Midfielder","Playmaker"],
    "RM":["Winger","Wide Midfielder","Inside Forward"], "LM":["Winger","Wide Midfielder","Inside Forward"], "RW":["Winger","Inside Forward","Wide Playmaker"], "LW":["Winger","Inside Forward","Wide Playmaker"],
    "AM":["Attacking Midfielder","Advanced Playmaker","Shadow Striker"], "RAM":["Inside Forward","Advanced Playmaker"], "LAM":["Inside Forward","Advanced Playmaker"],
    "ST":["Advanced Forward","Pressing Forward","Target Forward","Complete Forward"], "RST":["Advanced Forward","Pressing Forward","Target Forward"], "LST":["Advanced Forward","Pressing Forward","Target Forward"],
}

POSITIONS = ["GK","RB","RCB","CB","LCB","LB","RWB","LWB","DM","RDM","LDM","RCM","CM","LCM","RM","LM","RW","LW","AM","RAM","LAM","ST","RST","LST"]


def ensure_squad(state):
    # Use bundled real-player league data when available. Only replace empty or
    # untouched generic placeholder squads; preserve edited/real saved squads.
    existing = getattr(state, "squad", None) or []
    is_placeholder = bool(existing) and all(
        str(player.get("name", "")).startswith("Squad Player ") for player in existing
    )
    if not existing or is_placeholder:
        from football_manager.core.club_database import get_club_squad
        real_roster = get_club_squad(getattr(state, "current_club", ""))
        if real_roster:
            state.squad = real_roster
        else:
            state.squad = []
            # Clearly labelled registrations remain for leagues not yet updated.
            pool = ["GK","RB","CB","CB","LB","DM","CM","CM","RM","AM","LM","RW","LW","ST","ST","CB","FB","DM","CM","W","W","ST"]
            for i, pos in enumerate(pool, 1):
                state.squad.append({"id":f"squad_{i:02d}","name":f"Squad Player {i:02d}","position":pos,
                    "overall":58 + ((i * 7) % 17),"technical":54 + ((i * 11) % 24),
                    "physical":55 + ((i * 5) % 25),"mental":53 + ((i * 9) % 25),
                    "fitness":92 - ((i * 3) % 16),"morale":55 + ((i * 4) % 30),
                    "sharpness":65 + ((i * 6) % 25),"form":0,"injury_days":0,"suspended":False})
    if not getattr(state, "team_sheet", None):
        state.team_sheet = {"formation":"4-3-3","starters":[],"bench":[],"captain":None,"set_piece_taker":None,"roles":{}}
    if not state.team_sheet.get("starters"):
        auto_select(state)
    slots=FORMATIONS.get(state.team_sheet.get("formation","4-3-3"),FORMATIONS["4-3-3"])
    roles=state.team_sheet.setdefault("roles",{})
    for slot in slots:
        if roles.get(slot) not in ROLE_BY_POSITION.get(slot,[]):
            roles[slot]=ROLE_BY_POSITION.get(slot,["Standard"])[0]
    return state.squad


def auto_select(state):
    squad = getattr(state,"squad",[]) or []
    formation = getattr(state,"team_sheet",{}).get("formation","4-3-3")
    slots = FORMATIONS.get(formation, FORMATIONS["4-3-3"])
    available = [p for p in squad if int(p.get("injury_days",0)) <= 0 and not p.get("suspended")]
    chosen=[]; used=set()
    for slot in slots:
        candidates = [p for p in available if p["id"] not in used]
        if not candidates: break
        def fit(p):
            natural = p.get("position", "CM")
            exact = natural == slot
            group = (slot == "GK" and natural == "GK") or (slot in {"RB","LB","RWB","LWB"} and natural in {"RB","LB","FB","W"}) or (slot in {"RCB","LCB","CB"} and natural == "CB") or (slot in {"DM","RDM","LDM"} and natural == "DM") or (slot in {"RCM","LCM","CM"} and natural == "CM") or (slot in {"RM","LM","RW","LW","RAM","LAM"} and natural in {"W","AM"}) or (slot in {"ST","RST","LST"} and natural == "ST")
            return (100 if exact else 25 if group else 0) + int(p.get("overall",50)) + int(p.get("fitness",50))*.08
        player=max(candidates,key=fit); used.add(player["id"]); chosen.append(player["id"])
    sheet=state.team_sheet
    sheet["starters"]=chosen
    sheet["bench"]=[p["id"] for p in sorted(available,key=lambda p:p.get("overall",0),reverse=True) if p["id"] not in used][:7]
    if sheet.get("captain") not in chosen and chosen: sheet["captain"]=chosen[0]
    if sheet.get("set_piece_taker") not in chosen and chosen: sheet["set_piece_taker"]=chosen[-1]
    roles=sheet.setdefault("roles",{})
    for slot in slots:
        if roles.get(slot) not in ROLE_BY_POSITION.get(slot,[]): roles[slot]=ROLE_BY_POSITION.get(slot,["Standard"])[0]
    return chosen


def set_formation(state, formation):
    if formation not in FORMATIONS: raise ValueError("Unsupported formation")
    state.team_sheet["formation"] = formation
    auto_select(state)
    return state.team_sheet


def validate_team_sheet(state):
    ensure_squad(state)
    sheet=state.team_sheet; starters=sheet.get("starters",[]); bench=sheet.get("bench",[])
    expected=len(FORMATIONS.get(sheet.get("formation"),FORMATIONS["4-3-3"]))
    ids={p["id"] for p in state.squad}
    errors=[]
    if len(starters)!=expected: errors.append(f"Select exactly {expected} starters.")
    if len(set(starters))!=len(starters): errors.append("A player cannot occupy two starting positions.")
    if any(pid not in ids for pid in starters+bench): errors.append("The team sheet contains an unknown player.")
    if set(starters)&set(bench): errors.append("A starter cannot also be on the bench.")
    unavailable={p["id"] for p in state.squad if p.get("injury_days",0)>0 or p.get("suspended")}
    if set(starters)&unavailable: errors.append("An injured or suspended player is selected.")
    if len(bench)>7: errors.append("The matchday bench cannot exceed seven players.")
    if len(set(bench))!=len(bench): errors.append("A player cannot occupy two bench places.")
    if sheet.get("captain") and sheet.get("captain") not in starters: errors.append("The captain must be in the starting eleven.")
    if sheet.get("set_piece_taker") and sheet.get("set_piece_taker") not in starters: errors.append("The set-piece taker must be in the starting eleven.")
    for slot in FORMATIONS.get(sheet.get("formation"),FORMATIONS["4-3-3"]):
        role=sheet.get("roles",{}).get(slot)
        if role not in ROLE_BY_POSITION.get(slot,[]): errors.append(f"Invalid tactical role for {slot}.")
    return {"valid":not errors,"errors":errors,"starter_count":len(starters),"formation":sheet.get("formation")}


def lineup_strength(state):
    ensure_squad(state)
    by_id={p["id"]:p for p in state.squad}
    starters=[by_id[x] for x in state.team_sheet["starters"] if x in by_id]
    if not starters: return 52.0, []
    avg=lambda key: sum(float(p.get(key,50)) for p in starters)/len(starters)
    fitness=avg("fitness"); morale=avg("morale"); sharp=avg("sharpness")
    technical=avg("technical"); physical=avg("physical"); mental=avg("mental")
    slots=FORMATIONS.get(state.team_sheet.get("formation","4-3-3"),FORMATIONS["4-3-3"])
    by_slot=list(zip(slots,starters)); mismatch=0.0
    for slot,player in by_slot:
        natural=player.get("position","")
        exact=natural==slot
        compatible=(slot in {"RB","LB","RWB","LWB"} and natural in {"RB","LB","FB","W"}) or (slot in {"RCB","LCB","CB"} and natural=="CB") or (slot in {"DM","RDM","LDM"} and natural=="DM") or (slot in {"RCM","LCM","CM"} and natural=="CM") or (slot in {"RM","LM","RW","LW","RAM","LAM"} and natural in {"W","AM"}) or (slot in {"ST","RST","LST"} and natural=="ST")
        if not exact and not compatible: mismatch+=1.7
        elif not exact: mismatch+=.45
    familiarity=float(getattr(state,"tactical_familiarity",{}).get(state.team_sheet["formation"],45))
    strength=avg("overall")*.54+technical*.10+physical*.08+mental*.08+fitness*.09+morale*.05+sharp*.03+familiarity*.03-mismatch
    return strength, starters
