"""Career progression, delayed recruitment, inbox, calls and role challenges."""
from dataclasses import dataclass
from datetime import date, timedelta
import random
from typing import Any
from football_manager.core.game_modes import get_game_mode

@dataclass(frozen=True)
class JobOpening:
    id: str; club: str; location: str; role: str; level: str
    description: str; salary: str; chance: int

OPENINGS = [
 JobOpening("job_001","Oldham Athletic","England","Kit Manager","Semi-professional","Organise equipment, prepare matchday kits, and keep the dressing room running smoothly.","£180 / week",78),
 JobOpening("job_002","York City","England","Youth Coach","Academy support","Assist with youth training sessions and help young players develop their fundamentals.","£220 / week",62),
 JobOpening("job_003","FC Schalke 04","Germany","Scout","Regional recruitment","Attend local matches, identify promising players, and submit recruitment reports.","€250 / week",70),
 JobOpening("job_004","Real Zaragoza","Spain","Training Coach","Development squad","Plan warm-ups and basic training drills under senior supervision.","€230 / week",58),
 JobOpening("job_005","US Triestina Calcio","Italy","Kit Manager","Club operations","Manage training gear, laundry schedules, and equipment inventory.","€150 / week",84),
 JobOpening("job_006","FC Sochaux-Montbéliard","France","Youth Coach","Academy support","Support academy staff with coaching sessions and player development.","€190 / week",66),
 JobOpening("job_007","Deportivo de La Coruña","Spain","Scout","Local recruitment","Build contacts and recommend overlooked players from nearby leagues.","€210 / week",73),
 JobOpening("job_008","Rot-Weiss Essen","Germany","Training Coach","First-team support","Help deliver fitness and ball-work sessions for a developing senior squad.","€230 / week",61),
]
OPENING_BY_ID = {j.id:j for j in OPENINGS}
ROLE_TASKS = {
 "Kit Manager": [("kit","Matchday kit preparation","Matchday operations", "Choose the correct kit allocation and prepare the equipment list."), ("logistics","Equipment logistics","Club operations","Prioritise essential equipment before optional extras."), ("kit","Laundry and inventory","Club operations","Resolve a missing-kit inventory discrepancy.")],
 "Scout": [("scouting","Youth prospect assessment","Recruitment","Evaluate a prospect using potential, consistency and performance."),("scouting","Regional scouting report","Recruitment","Rank three prospects and justify the strongest recommendation."),("analysis","Opponent report","Analysis","Identify the opponent's main threat and exploitable weakness.")],
 "Youth Coach": [("coaching","Youth development session","Academy","Choose a session that balances technique, decision-making and workload."),("coaching","Individual player plan","Academy","Set a realistic development focus for a young player."),("analysis","Academy match review","Academy","Identify one strength and one priority for the next session.")],
 "Training Coach": [("coaching","First-team training plan","Coaching","Balance intensity, recovery and tactical work."),("analysis","Opponent tactical analysis","Analysis","Spot the opponent's formation weakness and propose an adjustment."),("coaching","Recovery management","Performance","Protect player availability while maintaining sharpness.")],
}

class CareerService:
 @staticmethod
 def validate_profile(name, age, country):
  if not name.strip(): return "Enter your name to continue."
  if age < 16 or age > 80: return "Age must be between 16 and 80."
  if not country.strip(): return "Enter your country to continue."
  return None

 @staticmethod
 def _event(state, title, detail, kind="career"):
  state.events.append({"day":state.day,"date":state.current_date,"title":title,"detail":detail,"kind":kind})
  state.events = state.events[-250:]

 @staticmethod
 def _mail(state, subject, body, kind="update", related_id=None):
  item={"id":f"mail_{len(state.inbox)+1}_{state.day}","day":state.day,"date":state.current_date,"subject":subject,"body":body,"kind":kind,"read":False,"related_id":related_id}
  state.inbox.append(item); return item

 @staticmethod
 def apply(state: Any, opening: JobOpening) -> dict[str,str]:
  if state.current_job_id: return {"status":"employed","message":"You already have a job. Resign before applying elsewhere."}
  prior=next((a for a in reversed(state.applications) if a.get("job_id")==opening.id),None)
  if prior and prior.get("status") not in ("rejected",): return {"status":"already_applied","message":"An application for this vacancy is already in progress or has been resolved."}
  mode=get_game_mode(getattr(state,"game_mode","balanced"))
  crisis_boost=1.45 if state.day <= getattr(state,"crisis_until_day",0) else 1.0
  chance=max(3,min(95,round((opening.chance + min(state.reputation,20)*.45 + min(state.popularity,20)*.25 + min(state.experience,20)*.35 + min(len(state.contacts),5)*1.5)*mode.hiring_multiplier*crisis_boost)))
  outcome="interview" if random.randint(1,100)<=chance else "rejected"
  response_days=random.randint(2,5) if mode.key!="hardcore" else random.randint(4,8)
  app={"job_id":opening.id,"club":opening.club,"role":opening.role,"status":"pending","chance_at_application":chance,"outcome":outcome,"response_day":state.day+response_days,"applied_day":state.day}
  if prior and prior.get("status")=="rejected":
   prior.update(app)
  else:
   state.applications.append(app)
  CareerService._mail(state,f"Application sent: {opening.role}",f"Your application to {opening.club} has been sent. The club expects to respond in approximately {response_days} days.","sent",opening.id)
  CareerService._event(state,"Application sent",f"You applied for {opening.role} at {opening.club}.","application")
  return {"status":"pending","message":f"Email sent to {opening.club}. Expect a reply in about {response_days} days."}

 @staticmethod
 def advance_days(state, days=1):
  days=max(1,min(int(days),30)); results=[]
  for _ in range(days):
   state.day+=1
   state.fatigue=max(0,state.fatigue-3)
   try: state.current_date=(date.fromisoformat(state.current_date)+timedelta(days=1)).isoformat()
   except ValueError: state.current_date=(date(2026,7,1)+timedelta(days=state.day)).isoformat()
   # The career calendar is the simulation clock. Senior and youth fixtures
   # are processed before daily recovery, so a player whose injury expires on
   # this date cannot incorrectly start a fixture earlier on the same day.
   if state.current_job_id:
    from football_manager.core.world_calendar import WorldCalendar
    for match_result in WorldCalendar.process_current_day(state):
     if match_result.get("kind") == "youth":
      if match_result.get("is_user_match"):
       results.append("youth_match")
     else:
      results.append("match")
   # Academy recovery and promotion decisions share the same career clock.
   if getattr(state, "youth_squad", None):
    from football_manager.core.youth_academy import YouthAcademyService
    for outcome in YouthAcademyService.process_day(state):
     if outcome.get("kind") == "promotion":
      results.append("academy_promotion")
     else:
      results.append("academy_pathway")
   for app in state.applications:
    if app.get("status")=="pending" and app.get("response_day",999999)<=state.day:
     if app.get("outcome")=="interview":
      app["status"]="call_waiting"; call={"id":f"call_{len(state.calls)+1}","day":state.day,"club":app["club"],"role":app["role"],"job_id":app["job_id"],"status":"ringing"}
      state.calls.append(call); state.pending_call_id=call["id"]
      CareerService._mail(state,f"{app['club']} wants to speak with you",f"The club reviewed your application for {app['role']} and would like to arrange a phone conversation. Answer their call.","call",app["job_id"])
      CareerService._event(state,"A club called",f"{app['club']} wants to discuss the {app['role']} position.","call"); results.append("call")
     else:
      app["status"]="rejected"
      CareerService._mail(state,f"Application update: {app['club']}",f"Unfortunately, {app['club']} will not be progressing your application this time.","rejection",app["job_id"])
      CareerService._event(state,"Application unsuccessful",f"{app['club']} chose another candidate.","application"); results.append("mail")
   if state.current_job_id:
    # The football world continues moving even when the manager is not working.
    if random.random()<.10:
     headlines=["A promotion race is tightening across the divisions.","A manager's future is under scrutiny after a poor run.","A highly rated academy prospect is attracting attention.","A transfer rumour is gathering pace across Europe."]
     state.news.append({"day":state.day,"date":state.current_date,"headline":random.choice(headlines),"category":"World football"})
   if random.random()<.018*get_game_mode(state.game_mode).crisis_frequency_multiplier:
    state.crisis_until_day=state.day+7
    state.news.append({"day":state.day,"date":state.current_date,"headline":"A sudden football operations shake-up opens unexpected opportunities across several clubs.","category":"Breaking"})
    CareerService._event(state,"Football industry crisis", "A staffing shake-up may create short-term opportunities. Recruitment and reputation effects are temporarily amplified.","crisis")
   if state.current_job_id and state.current_task is None and state.day >= getattr(state,"task_cooldown_until_day",0):
    CareerService.generate_task(state)
  state.news=state.news[-100:]
  CareerService._event(state,"Time moved forward",f"The calendar advanced by {days} day(s).","time")
  return results

 @staticmethod
 def answer_call(state, call_id=None):
  call=next((c for c in state.calls if c.get("id")== (call_id or state.pending_call_id) and c.get("status")=="ringing"),None)
  if not call: return {"status":"none","message":"There are no incoming calls to answer."}
  app=next((a for a in state.applications if a.get("job_id")==call["job_id"]),None)
  call["status"]="answered"; state.pending_call_id=None
  if app: app["status"]="offer"; app["offer_day"]=state.day
  state.pending_call_id=next((c["id"] for c in state.calls if c.get("status")=="ringing"),None)
  CareerService._mail(state,f"Offer discussion: {call['club']}",f"After speaking with you, {call['club']} would like to offer you the {call['role']} position. Return to the laptop to review and accept the offer.","offer",call["job_id"])
  CareerService._event(state,"Phone interview completed",f"{call['club']} offered you the {call['role']} position.","offer")
  return {"status":"offer","message":f"{call['club']} offered you the {call['role']} position. Review it on your laptop."}

 @staticmethod
 def accept_offer(state, opening):
  app=next((a for a in state.applications if a.get("job_id")==opening.id),None)
  if not app or app.get("status")!="offer": raise ValueError("You do not have an offer for this position. Answer the club's call first.")
  if state.current_job_id: raise ValueError("You already have a job.")
  app["status"]="accepted"; state.current_job_id=opening.id; state.current_job_title=opening.role; state.current_club=opening.club
  state.salary=int(''.join(ch for ch in opening.salary.split('/')[0] if ch.isdigit()) or 0)
  state.experience+=1; state.reputation+=2; state.morale=60
  CareerService._event(state,"First appointment",f"You joined {opening.club} as {opening.role}.","milestone")
  CareerService._mail(state,f"Welcome to {opening.club}",f"Your appointment as {opening.role} is confirmed. Your first assignment is waiting.","appointment",opening.id)
  CareerService.generate_task(state)
  state.fixtures=[]
  from football_manager.core.squad import ensure_squad
  ensure_squad(state)
  from football_manager.core.tactics import TACTICAL_DEFAULTS
  if not state.tactics: state.tactics = dict(TACTICAL_DEFAULTS)
  from football_manager.core.world_calendar import WorldCalendar
  WorldCalendar.ensure_schedule(state)
  if state.current_job_title in ("Youth Coach", "Lead Youth Coach", "Academy Manager"):
   from football_manager.core.youth_academy import YouthAcademyService
   from football_manager.core.youth_competition import YouthCompetitionService
   YouthAcademyService.ensure(state)
   YouthCompetitionService.ensure_schedule(state)

 @staticmethod
 def generate_task(state):
  if not state.current_job_id: state.current_task=None; return None
  if state.day < getattr(state,"task_cooldown_until_day",0): state.current_task=None; return None
  role=state.current_job_title
  templates=ROLE_TASKS.get(role,ROLE_TASKS["Training Coach"])
  kind,title,department,brief=random.choice(templates)
  task={"id":f"task_{state.tasks_completed+1}_{state.day}","kind":kind,"title":title,"department":department,"brief":brief,"day":state.day,"completed":False}
  state.current_task=task; return task

 @staticmethod
 def complete_task(state, choice_index=0):
  task=state.current_task
  if not task or task.get("completed"): return {"status":"none","message":"There is no active assignment."}
  # Mini-game answers are selected from three tactical/operational approaches.
  options={"kit":[("Perfect preparation",8,2),("Acceptable preparation",4,1),("Poor organisation",-5,-1)],"logistics":[("Efficient allocation",8,2),("Safe compromise",4,1),("Wasteful allocation",-5,-1)],"scouting":[("High-upside, evidence-led pick",9,3),("Reliable but limited pick",4,1),("Unverified gamble",-6,-1)],"analysis":[("Clear actionable insight",9,3),("Broad but useful notes",4,1),("Misread the opposition",-6,-1)],"coaching":[("Balanced player-centred plan",9,3),("Conventional session",4,1),("Poor workload balance",-5,-1)]}
  options_list=options.get(task["kind"],options["analysis"]); label,rep,xp=options_list[max(0,min(2,int(choice_index)))]
  crisis_boost=1.45 if state.day <= getattr(state,"crisis_until_day",0) else 1.0
  mode=get_game_mode(state.game_mode); rep=round(rep*mode.reputation_gain_multiplier*crisis_boost); state.reputation=max(0,min(100,state.reputation+rep)); state.experience=max(0,state.experience+xp); state.tasks_completed+=1; state.popularity=max(0,min(100,state.popularity+max(0,rep//2))); state.morale=max(0,min(100,state.morale+(3 if choice_index==0 else 1 if choice_index==1 else -4)))
  task["completed"]=True; task["result"]=label
  CareerService._event(state,f"Assignment completed: {task['title']}",f"{label}. Reputation {rep:+d}, experience {xp:+d}.","task")
  # Build a small professional network and earn simulated development badges.
  if state.tasks_completed % 4 == 0:
   contact=f"{state.current_club} staff network"
   if contact not in state.contacts: state.contacts.append(contact)
   CareerService._event(state,"New football contact",f"Your work helped you build a contact in the {state.current_club} staff network.","network")
  if state.tasks_completed >= 3 and not state.qualifications:
   badge={"Kit Manager":"Football Operations Certificate","Youth Coach":"Introduction to Coaching Certificate","Scout":"Talent Identification Certificate","Training Coach":"Introduction to Coaching Certificate"}.get(state.current_job_title,"Professional Development Certificate")
   state.qualifications.append(badge)
   CareerService._event(state,"Qualification earned",f"You completed the {badge}.","qualification")
  # Promotion gates use role experience, reputation, qualifications and task history.
  if state.tasks_completed>=5 and state.current_job_title in ("Kit Manager","Youth Coach","Scout","Training Coach"):
   CareerService._mail(state,"A development opportunity",f"Your work at {state.current_club} has attracted attention. Keep building your record to qualify for a more senior role.","career")
  state.current_task=None
  state.task_cooldown_until_day=state.day+3
  CareerService.advance_days(state,1)
  return {"status":"completed","message":f"{label}. Reputation {rep:+d}; experience {xp:+d}. One day has passed automatically. Your next assignment unlocks in {max(0,state.task_cooldown_until_day-state.day)} more day(s). Check the calendar."}

 @staticmethod
 def manager_listening_window(state):
  """Manager only entertains staff recommendations during a poor run."""
  recent = list(getattr(state, "matches", [])[-5:])
  if len(recent) < 3:
   return False, "The manager wants a larger run of results before reviewing staff recommendations."
  points = sum(3 if m.get("result") == "W" else 1 if m.get("result") == "D" else 0 for m in recent)
  defeats = sum(1 for m in recent if m.get("result") == "L")
  poor = points <= 4 or defeats >= 3
  if not poor:
   return False, f"The team is performing well enough that the manager is not considering changes ({points} points from the last {len(recent)} matches)."
  return True, f"The team has taken only {points} points from its last {len(recent)} matches. The manager is willing to hear a proposal."

 @staticmethod
 def recommend_team_sheet(state, formation, notes=""):
  if not state.current_job_id:
   return {"status":"unavailable", "message":"You need to be employed by a club before contacting its manager."}
  listening, reason = CareerService.manager_listening_window(state)
  if not listening:
   return {"status":"closed", "message":reason}
  allowed = {"4-3-3", "4-2-3-1", "4-4-2", "3-5-2", "3-4-2-1", "4-1-4-1"}
  if formation not in allowed:
   return {"status":"invalid", "message":"Choose a recognised formation."}
  trust = min(85, 25 + state.reputation * .35 + state.experience * 1.5 + state.tasks_completed * 2)
  heard = random.randint(1,100) <= trust
  sheet = getattr(state, "team_sheet", {}) or {}
  squad_by_id = {p.get("id"): p for p in (getattr(state, "squad", []) or [])}
  proposed_xi = [squad_by_id[pid].get("name", pid) for pid in sheet.get("starters", []) if pid in squad_by_id]
  proposed_bench = [squad_by_id[pid].get("name", pid) for pid in sheet.get("bench", []) if pid in squad_by_id]
  recommendation = {"day":state.day, "date":state.current_date, "club":state.current_club,
                    "formation":formation, "notes":str(notes).strip()[:600],
                    "starting_xi":proposed_xi if sheet.get("formation") == formation else [],
                    "bench":proposed_bench if sheet.get("formation") == formation else [],
                    "captain":squad_by_id.get(sheet.get("captain"), {}).get("name"),
                    "status":"heard" if heard else "declined", "trust_chance":round(trust)}
  state.team_sheet_recommendations.append(recommendation)
  state.manager_contact_log.append({"day":state.day,"date":state.current_date,
                                   "message":f"Recommended {formation}; manager {'agreed to review it' if heard else 'declined the proposal'}.",
                                   "status":recommendation["status"]})
  if heard:
   CareerService._event(state,"Manager heard your team-sheet proposal",
       f"You proposed {formation}. The manager agreed to review your reasoning before the next selection.","staff")
   CareerService._mail(state,"Manager response: proposal under review",
       f"The manager has agreed to consider your {formation} proposal. This is not a guarantee it will be used.","staff")
   return {"status":"heard", "message":f"The manager agreed to hear you out about {formation}. Your proposal is under review."}
  CareerService._event(state,"Manager rejected team-sheet proposal",
       f"The manager declined your {formation} proposal. Build trust through your work and results.","staff")
  return {"status":"declined", "message":"The manager declined the proposal. Your role and reputation did not give them enough reason to listen yet."}

 @staticmethod
 def resign(state):
  if not state.current_job_id: return False
  CareerService._event(state,"Resigned",f"You left {state.current_club}.","career")
  state.current_job_id=None; state.current_job_title=""; state.current_club=""; state.salary=0; state.current_task=None
  return True

PROMOTION_PATH = {
 "Kit Manager": ("Head of Kit & Equipment", 12, 18),
 "Head of Kit & Equipment": ("Football Operations Manager", 24, 35),
 "Youth Coach": ("Lead Youth Coach", 14, 20),
 "Lead Youth Coach": ("Academy Manager", 28, 40),
 "Scout": ("Chief Scout", 16, 24),
 "Chief Scout": ("Head of Recruitment", 30, 42),
 "Training Coach": ("First-Team Coach", 16, 25),
 "First-Team Coach": ("Assistant Manager", 30, 45),
 "Assistant Manager": ("Head Coach", 48, 65),
 "Head Coach": ("First-Team Manager", 70, 85),
}

def _promotion_available(state):
 path=PROMOTION_PATH.get(state.current_job_title)
 return bool(path and state.experience>=path[1] and state.reputation>=path[2] and state.tasks_completed>=5 and state.qualifications)

def _promote(state):
 if not _promotion_available(state):
  return {"status":"locked","message":"The board needs more experience, reputation and completed assignments before considering a promotion."}
 old=state.current_job_title; new=PROMOTION_PATH[old][0]
 state.current_job_title=new; state.current_job_id=f"promotion_{new.lower().replace(' ','_')}"; state.salary=int(state.salary*1.35) if state.salary else 250
 CareerService._event(state,"Promoted",f"You progressed from {old} to {new} at {state.current_club}.","milestone")
 CareerService._mail(state,"Promotion confirmed",f"Congratulations. The club promoted you to {new}. Your responsibilities and expectations have increased.","promotion")
 CareerService.generate_task(state)
 return {"status":"promoted","message":f"Promotion! You are now {new} at {state.current_club}."}

CareerService.promotion_available = staticmethod(_promotion_available)
CareerService.promote = staticmethod(_promote)
