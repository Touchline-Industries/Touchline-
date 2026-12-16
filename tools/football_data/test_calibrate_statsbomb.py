import unittest
from calibrate_statsbomb import aggregate, summarize_match

def event(kind, minute, second, team="Home", **extra):
    item={"type":{"name":kind},"minute":minute,"second":second,"period":1,"possession_team":{"name":team}}
    item.update(extra)
    return item

class StatsBombCalibrationTests(unittest.TestCase):
    def test_event_counts_and_pass_completion(self):
        events=[
          event("Pass",0,0,**{"pass":{"length":12}}),
          event("Pass",0,5,**{"pass":{"length":35,"outcome":{"name":"Incomplete"}}}),
          event("Shot",0,10,shot={"outcome":{"name":"Goal"}}),
          event("Duel",0,15,duel={"type":{"name":"Tackle"}}),
          event("Interception",0,20),event("Foul Committed",0,25),event("Pressure",0,30)]
        m=summarize_match(events,"fixture")["metrics"]
        self.assertEqual((m["passes_attempted"],m["passes_completed"],m["long_passes"]),(2,1,1))
        self.assertEqual((m["shots"],m["goals"],m["tackles"],m["interceptions"],m["fouls"],m["pressures"]),(1,1,1,1,1,1))

    def test_aggregate_preserves_distribution(self):
        base={k:0 for k in ("goals","shots","passes_attempted","passes_completed","long_passes","tackles","interceptions","pressures","fouls","recoveries","clearances","offsides","corners","duels")}
        rows=[]
        for goals,shots,passes,rate in ((1,5,300,1.0),(3,9,400,3.0)):
            per_90=dict(base,goals=goals,shots=shots,passes_attempted=passes,passes_completed=passes-60)
            per_90={k:float(v) for k,v in per_90.items()}
            metrics=dict(base,goals=goals,shots=shots,passes_attempted=passes,passes_completed=passes-60,
                         pass_completion_pct=80,per_90=per_90,possession_by_team_pct={"Home":55.0,"Away":45.0})
            rows.append({"metrics":metrics})
        report=aggregate(rows)
        self.assertEqual(report["reference_ranges"]["goals_per_90"],{"mean":2.0,"median":2.0,"min":1.0,"max":3.0})
        self.assertTrue(report["methodology"]["limitations"])

    def test_possession_clock_caps_long_gaps(self):
        events=[event("Pass",1,0,"Home"),event("Pass",1,10,"Away"),event("Shot",5,0,"Away")]
        m=summarize_match(events,"clock")["metrics"]
        self.assertEqual(m["observed_possession_seconds"],40.0)
        self.assertEqual(m["possession_by_team_pct"]["Home"],25.0)
        self.assertEqual(m["possession_by_team_pct"]["Away"],75.0)

if __name__=="__main__": unittest.main()
