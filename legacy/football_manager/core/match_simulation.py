"""Event-driven 90-minute football simulation using team sheet and tactics."""
from __future__ import annotations
import random
from football_manager.core.squad import ensure_squad, lineup_strength, validate_team_sheet
from football_manager.core.tactics import validate_tactics, tactical_effects

class MatchSimulationEngine:
    @staticmethod
    def simulate(state, opponent, opponent_rating=60, home=True, seed=None):
        rng=random.Random(seed)
        ensure_squad(state)
        sheet_check=validate_team_sheet(state)
        if not sheet_check["valid"]:
            return {"status":"invalid_team_sheet","message":" ".join(sheet_check["errors"]),"errors":sheet_check["errors"]}
        tactics=validate_tactics(getattr(state,"tactics",{}))
        # Opposition identity is abstracted into a scouting-informed tactical
        # profile until the full club database and manager AI arrive in 0.9.
        opponent_tactics = validate_tactics({
            "mentality":"positive" if opponent_rating>=70 else "cautious",
            "pressing":"high_press" if opponent_rating>=68 else "mid_block",
            "defensive_line":"high" if opponent_rating>=70 else "standard",
            "build_up":"short" if opponent_rating>=68 else "mixed",
            "attacking_width":"wide" if opponent_rating>=65 else "standard",
        })
        effects=tactical_effects(tactics,opponent_tactics)
        strength, starters=lineup_strength(state)
        form=sum(float(p.get("form",0)) for p in starters)/max(1,len(starters))
        fatigue=sum(100-float(p.get("fitness",100)) for p in starters)/max(1,len(starters))
        home_adv=3.0 if home else -1.0
        team_power=max(30,min(92,strength+home_adv+form*.22-fatigue*.12))
        opp=max(30,min(92,float(opponent_rating)))
        events=[]; shots=shots_against=on_target=on_target_against=0
        by_id={p["id"]:p for p in state.squad}
        active=list(starters); bench=[by_id[x] for x in state.team_sheet.get("bench",[]) if x in by_id]
        substitutions=[]; player_minutes={p["id"]:90 for p in active}
        possession=max(25,min(75,50+(team_power-opp)*.65+effects["control"]*1.5+rng.uniform(-5,5)))
        our_xg=opp_xg=0.0; passes=pass_complete=tackles=interceptions=0
        yellow=red=0; momentum=0; score=[0,0]
        phases=[(1,15),(16,30),(31,45),(46,60),(61,75),(76,90)]
        for start,end in phases:
            minutes=end-start+1
            if start >= 61 and bench and len(substitutions) < 5:
                # Automatic matchday management: tired players are replaced
                # by the best fit available substitute, with a late-game bias.
                candidates=sorted(active,key=lambda p:float(p.get("fitness",75)))
                outgoing=candidates[0] if candidates else None
                if outgoing and (float(outgoing.get("fitness",75)) < 78 or (score[0] < score[1] and start >= 76)):
                    incoming=max(bench,key=lambda p:float(p.get("overall",50))*.7+float(p.get("fitness",70))*.3)
                    active.remove(outgoing); active.append(incoming); bench.remove(incoming)
                    player_minutes[outgoing["id"]]=start-1; player_minutes[incoming["id"]]=91-start
                    substitutions.append({"minute":start,"off":outgoing["name"],"on":incoming["name"]})
                    events.append({"minute":start,"type":"substitution","team":"home","description":f"Substitution: {incoming['name']} replaces {outgoing['name']}."})
            phase_tempo=1.0+max(-.2,min(.35,effects["risk"]*.025))
            our_attacks=max(1,int((minutes/7.0)*phase_tempo*rng.uniform(.65,1.35)))
            opp_attacks=max(1,int((minutes/7.8)*rng.uniform(.65,1.35)*(1+effects["exposure"]*.035)))
            for _ in range(our_attacks):
                attempted=rng.randint(2,9); passes+=attempted; pass_complete+=rng.randint(1,attempted)
                if rng.random() < max(.08,min(.72,.24+(team_power-opp)*.009+effects["attack"]*.012+momentum*.012)):
                    shots+=1; quality=max(.025,min(.65,.10+(team_power-opp)*.008+effects["attack"]*.012+rng.uniform(-.06,.12)))
                    our_xg+=quality
                    if rng.random()<min(.82,quality*2.3+.08):
                        on_target+=1
                        if rng.random()<quality*.85:
                            score[0]+=1; events.append({"minute":rng.randint(start,end),"type":"goal","team":"home","description":"Goal! A well-worked attacking move is finished."}); momentum=.8
                        else: events.append({"minute":rng.randint(start,end),"type":"save","team":"away","description":"The goalkeeper makes a save."})
                else: momentum=max(-1,min(1,momentum+rng.uniform(-.18,.18)))
            for _ in range(opp_attacks):
                if rng.random()<max(.08,min(.68,.22+(opp-team_power)*.009+effects["exposure"]*.015-momentum*.04)):
                    shots_against+=1; q=max(.025,min(.62,.09+(opp-team_power)*.008+effects["exposure"]*.018+rng.uniform(-.06,.12))); opp_xg+=q
                    if rng.random()<min(.82,q*2.3+.08):
                        on_target_against+=1
                        if rng.random()<q*.85:
                            score[1]+=1; events.append({"minute":rng.randint(start,end),"type":"goal","team":"away","description":"The opposition scores after breaking through."}); momentum=-.8
                        else: events.append({"minute":rng.randint(start,end),"type":"save","team":"home","description":"Your goalkeeper keeps the effort out."})
            tackles+=rng.randint(1,5); interceptions+=rng.randint(0,4)
            if rng.random()<.12: yellow+=1; events.append({"minute":rng.randint(start,end),"type":"card","team":"home","description":"A home player is booked."})
            if rng.random()<.10: yellow+=1; events.append({"minute":rng.randint(start,end),"type":"card","team":"away","description":"An opposition player is booked."})
            if end in (45,90): events.append({"minute":end,"type":"whistle","team":"neutral","description":"Half-time." if end==45 else "Full-time."})
        total_passes=max(passes,1); pass_pct=min(99,round(100*pass_complete/total_passes))
        # Update squad condition, form and match ratings.
        player_ratings=[]
        played_ids={pid for pid,minutes in player_minutes.items() if minutes>0}
        for p in state.squad:
            minutes=player_minutes.get(p["id"],0)
            if minutes>0:
                workload=(4+effects["fatigue"]*.45+rng.uniform(0,3))*(minutes/90)
                p["fitness"]=max(25,round(float(p.get("fitness",90))-workload,1))
                p["sharpness"]=min(100,round(float(p.get("sharpness",65))+2,1))
                impact=(float(p.get("overall",55))-55)*.025+rng.uniform(-.35,.45)+(0.12 if score[0]>=score[1] else -.12 if score[0]<score[1] else 0)
                rating=max(4.5,min(9.8,round(6.5+impact,1)))
                p["form"]=max(-5,min(5,round(float(p.get("form",0))+(rating-6.5)*.35,2)))
                player_ratings.append({"player_id":p["id"],"name":p["name"],"rating":rating,"minutes":minutes})
            else:
                p["fitness"]=min(100,round(float(p.get("fitness",80))+5,1))
                p["injury_days"]=max(0,int(p.get("injury_days",0))-1)
        # Rare knocks are influenced by intensity, fatigue and workload.
        injuries=[]
        injury_risk=.012 + effects["fatigue"]*.002 + max(0,fatigue-20)*.0005
        for p in active:
            if rng.random()<injury_risk:
                days=rng.choice([3,5,7,10,14,21]); p["injury_days"]=max(int(p.get("injury_days",0)),days)
                injuries.append({"player":p["name"],"days":days})
                events.append({"minute":rng.randint(20,88),"type":"injury","team":"home","description":f"{p['name']} picked up a knock ({days} days)."})
        result="W" if score[0]>score[1] else "D" if score[0]==score[1] else "L"
        report={"status":"played","opponent":opponent,"home":bool(home),"score_for":score[0],"score_against":score[1],"result":result,
          "possession":round(possession),"shots":shots,"shots_on_target":on_target,"shots_against":shots_against,"shots_on_target_against":on_target_against,
          "xg_for":round(our_xg,2),"xg_against":round(opp_xg,2),"passes":total_passes,"pass_accuracy":pass_pct,"tackles":tackles,"interceptions":interceptions,
          "yellow_cards":yellow,"red_cards":red,"substitutions":substitutions,"injuries":injuries,"events":sorted(events,key=lambda e:e["minute"]),"player_ratings":player_ratings,
          "formation":state.team_sheet["formation"],"tactics":tactics,"opponent_tactics":opponent_tactics,"tactical_effects":effects}
        state.last_match_report=report
        return report
