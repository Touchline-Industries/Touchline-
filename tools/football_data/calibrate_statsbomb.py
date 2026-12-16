#!/usr/bin/env python3
"""Build empirical match-engine reference ranges from StatsBomb Open Data."""
from __future__ import annotations
import argparse, json
from pathlib import Path
from statistics import mean, median
from typing import Any

SOURCE_URL = "https://github.com/statsbomb/open-data"
METRICS = ("goals","shots","passes_attempted","passes_completed","long_passes",
           "tackles","interceptions","pressures","fouls","recoveries",
           "clearances","offsides","corners","duels")

def name(value: Any) -> str:
    return str(value.get("name","")) if isinstance(value,dict) else ""

def clock(event: dict[str,Any]) -> float:
    return float(event.get("minute",0))*60.0+float(event.get("second",0))

def summarize_match(events: list[dict[str,Any]], match_id: str) -> dict[str,Any]:
    events=sorted(events,key=lambda e:(int(e.get("period",0)),clock(e)))
    counts={key:0 for key in METRICS}
    team_seconds: dict[str,float]={}
    previous=None
    for event in events:
        kind=name(event.get("type"))
        if kind=="Shot":
            counts["shots"]+=1
            if name(event.get("shot",{}).get("outcome"))=="Goal": counts["goals"]+=1
        elif kind=="Pass":
            counts["passes_attempted"]+=1
            if not name(event.get("pass",{}).get("outcome")): counts["passes_completed"]+=1
            length=event.get("pass",{}).get("length")
            if isinstance(length,(int,float)) and length>=30: counts["long_passes"]+=1
            if name(event.get("pass",{}).get("type"))=="Corner": counts["corners"]+=1
        elif kind=="Interception": counts["interceptions"]+=1
        elif kind=="Pressure": counts["pressures"]+=1
        elif kind=="Foul Committed": counts["fouls"]+=1
        elif kind=="Ball Recovery": counts["recoveries"]+=1
        elif kind=="Clearance": counts["clearances"]+=1
        elif kind=="Offside": counts["offsides"]+=1
        elif kind=="Duel":
            counts["duels"]+=1
            if name(event.get("duel",{}).get("type"))=="Tackle": counts["tackles"]+=1
        if previous is not None and int(previous.get("period",0))==int(event.get("period",0)):
            gap=max(0.0,min(30.0,clock(event)-clock(previous)))
            team=name(previous.get("possession_team"))
            if team and gap: team_seconds[team]=team_seconds.get(team,0.0)+gap
        previous=event
    duration=max(5400.0,max((clock(e) for e in events),default=5400.0))
    observed=sum(team_seconds.values())
    metrics: dict[str,Any]=dict(counts)
    metrics["pass_completion_pct"]=round(100*counts["passes_completed"]/counts["passes_attempted"],2) if counts["passes_attempted"] else 0.0
    metrics["possession_by_team_pct"]={t:round(100*s/observed,2) for t,s in sorted(team_seconds.items())} if observed else {}
    metrics["observed_possession_seconds"]=round(observed,1)
    metrics["duration_seconds"]=round(duration,1)
    metrics["per_90"]={k:round(v*5400/duration,2) for k,v in counts.items()}
    for key in ("shots","goals","passes_attempted"):
        metrics[key+"_per_90"]=metrics["per_90"][key]
    return {"match_id":str(match_id),"metrics":metrics}

def aggregate(matches: list[dict[str,Any]]) -> dict[str,Any]:
    if not matches: raise ValueError("No valid match event files were found.")
    # Aggregate every event count as a per-90 rate. Raw totals remain available
    # in each match row, but must not be compared across matches of different
    # durations (extra time and stoppage time can vary).
    ranges={}
    for key in METRICS:
        values=[float(m["metrics"]["per_90"][key]) for m in matches]
        ranges[key+"_per_90"]={"mean":round(mean(values),2),"median":round(median(values),2),
                               "min":round(min(values),2),"max":round(max(values),2)}
    completion=[float(m["metrics"]["pass_completion_pct"]) for m in matches]
    ranges["pass_completion_pct"]={"mean":round(mean(completion),2),"median":round(median(completion),2),
                                   "min":round(min(completion),2),"max":round(max(completion),2)}
    possession_values={}
    for match in matches:
        for team,share in match["metrics"]["possession_by_team_pct"].items():
            possession_values.setdefault(team,[]).append(float(share))
    return {"schema_version":1,"source":"StatsBomb Open Data","source_url":SOURCE_URL,
            "license":"CC BY 4.0; attribute StatsBomb and re-check source terms before redistribution.",
            "match_count":len(matches),
            "methodology":{
              "counts":"Raw per-match totals are retained; reference ranges use per-90 rates.",
              "possession":"Approximate event-to-event clock attribution; gaps capped at 30 seconds.",
              "limitations":[
                "Event data is not optical tracking data and has no continuous player coordinates.",
                "Possession time is approximate, not an official statistic; team labels are reported per match.",
                "Keep competition, season and tactical context separate when comparing profiles.",
                "Aggregates are not player ratings or direct movement instructions."]},
            "reference_ranges":ranges,"matches":matches}

def load_dataset(data_dir: Path) -> list[dict[str,Any]]:
    event_dir=data_dir/"events"
    if not event_dir.is_dir(): raise FileNotFoundError(f"Expected events directory: {event_dir}")
    results=[]
    for path in sorted(event_dir.glob("*.json")):
        try:
            payload=json.loads(path.read_text(encoding="utf-8"))
            if isinstance(payload,list) and payload: results.append(summarize_match(payload,path.stem))
        except (OSError,json.JSONDecodeError,TypeError,ValueError) as exc:
            raise ValueError(f"Could not parse {path}: {exc}") from exc
    return results

def main() -> int:
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir",type=Path,required=True,help="StatsBomb data directory containing events/")
    parser.add_argument("--output",type=Path,default=Path("data/match_reference/statsbomb_reference.json"))
    parser.add_argument("--min-matches",type=int,default=10)
    args=parser.parse_args()
    matches=load_dataset(args.data_dir)
    if len(matches)<args.min_matches: raise SystemExit(f"Found {len(matches)} matches; need at least {args.min_matches}.")
    report=aggregate(matches)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(f"Analysed {len(matches)} matches. Wrote {args.output}")
    print(json.dumps(report["reference_ranges"],indent=2))
    return 0

if __name__=="__main__": raise SystemExit(main())
