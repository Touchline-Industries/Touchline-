"""Detailed tactical model: shape, phases, risk, pressing and matchup effects."""
from copy import deepcopy

TACTICAL_DEFAULTS = {
 "mentality":"balanced", "build_up":"mixed", "passing_directness":"mixed", "tempo":"standard",
 "attacking_width":"standard", "creative_freedom":"balanced", "pressing":"mid_block",
 "pressing_intensity":"standard", "defensive_line":"standard", "line_engagement":"standard",
 "transition_on_loss":"regroup", "transition_on_win":"counter", "marking":"zonal",
 "offside_trap":False, "time_wasting":"normal", "focus":"balanced", "set_piece_risk":"balanced",
}
OPTIONS = {
 "mentality":["very_defensive","defensive","cautious","balanced","positive","attacking","very_attacking"],
 "build_up":["short","mixed","direct","long_ball"], "passing_directness":["very_short","short","mixed","direct","very_direct"],
 "tempo":["slow","standard","quick","very_quick"], "attacking_width":["narrow","standard","wide","very_wide"],
 "creative_freedom":["disciplined","balanced","expressive"], "pressing":["low_block","mid_block","high_press","gegenpress"],
 "pressing_intensity":["low","standard","high","maximum"], "defensive_line":["deep","standard","high","very_high"],
 "line_engagement":["drop_off","standard","step_up"], "transition_on_loss":["regroup","counter_press"],
 "transition_on_win":["hold_shape","counter","fast_counter"], "marking":["zonal","man_oriented","hybrid"],
 "time_wasting":["never","normal","situational","often"], "focus":["left","balanced","right","central"],
 "set_piece_risk":["safe","balanced","aggressive"]
}


def validate_tactics(raw):
    result=deepcopy(TACTICAL_DEFAULTS); raw=raw or {}
    for key, allowed in OPTIONS.items():
        value=raw.get(key,result[key])
        if value in allowed: result[key]=value
    result["offside_trap"] = bool(raw.get("offside_trap",result["offside_trap"]))
    return result


def tactical_effects(tactics, opponent_tactics=None):
    t=validate_tactics(tactics); opp=validate_tactics(opponent_tactics)
    mentality={"very_defensive":-5,"defensive":-3,"cautious":-1,"balanced":0,"positive":2,"attacking":4,"very_attacking":6}[t["mentality"]]
    press={"low_block":-2,"mid_block":0,"high_press":3,"gegenpress":5}[t["pressing"]]
    intensity={"low":-1,"standard":0,"high":2,"maximum":4}[t["pressing_intensity"]]
    line={"deep":-2,"standard":0,"high":2,"very_high":3}[t["defensive_line"]]
    tempo={"slow":-2,"standard":0,"quick":2,"very_quick":3}[t["tempo"]]
    width={"narrow":-1,"standard":0,"wide":1,"very_wide":1}[t["attacking_width"]]
    direct={"very_short":-1,"short":0,"mixed":1,"direct":2,"very_direct":2}[t["passing_directness"]]
    transition=2 if t["transition_on_win"]=="fast_counter" else 1 if t["transition_on_win"]=="counter" else 0
    counter_press=2 if t["transition_on_loss"]=="counter_press" else 0
    fatigue_cost=max(0,press+intensity+max(0,tempo)+counter_press-2)
    defensive_exposure=max(0,line+press//2+(2 if t["offside_trap"] else 0))
    control=(2 if t["build_up"]=="short" else 0)+(2 if t["passing_directness"] in ("very_short","short") else 0)-(2 if t["passing_directness"]=="very_direct" else 0)
    # Tactical matchup layer: plans are not evaluated in isolation.
    matchup_attack = 0; matchup_defence = 0; matchup_control = 0
    if opp["pressing"] in ("high_press", "gegenpress") and t["build_up"] in ("short", "mixed"):
        matchup_attack -= 2; matchup_control -= 2  # playing through a press is difficult
    if opp["defensive_line"] in ("high", "very_high") and t["passing_directness"] in ("direct", "very_direct"):
        matchup_attack += 3  # space behind a high line
    if opp["attacking_width"] in ("wide", "very_wide") and t["defensive_line"] == "narrow":
        matchup_defence -= 2  # opponent stretches a narrow block
    if t["pressing"] in ("high_press", "gegenpress") and opp["tempo"] in ("slow", "standard"):
        matchup_control += 1
    return {"attack":mentality+tempo+width+direct+transition+matchup_attack,"defence":-mentality//2+line-defensive_exposure+matchup_defence,
      "control":control+ (1 if t["marking"]=="zonal" else 0)+matchup_control,"press":press+intensity,
      "fatigue":fatigue_cost,"exposure":defensive_exposure,"risk":mentality+tempo+press//2}
