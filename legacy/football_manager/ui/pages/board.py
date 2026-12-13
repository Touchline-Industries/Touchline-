"""Physical corkboard populated from the persistent career event log."""
from PySide6.QtCore import Signal
from PySide6.QtWidgets import QWidget,QVBoxLayout,QLabel,QPushButton,QFrame,QScrollArea

class CareerBoardPage(QWidget):
 return_to_office=Signal()
 def __init__(self,state):
  super().__init__(); outer=QVBoxLayout(self); outer.setContentsMargins(42,26,42,26); outer.setSpacing(12)
  back=QPushButton("← Return to office"); back.clicked.connect(self.return_to_office.emit); outer.addWidget(back,0)
  eyebrow=QLabel("THE STORY SO FAR"); eyebrow.setObjectName("eyebrow"); title=QLabel("Career history board"); title.setObjectName("pageTitle")
  outer.addWidget(eyebrow); outer.addWidget(title)
  metrics=QLabel(f"{state.manager_name}  ·  {state.manager_country}  ·  {state.game_mode.title()}  ·  Day {state.day}\nReputation {state.reputation}/100  ·  Popularity {state.popularity}/100  ·  Experience {state.experience}  ·  Assignments completed {state.tasks_completed}  ·  Morale {state.morale}/100")
  metrics.setObjectName("sectionTitle"); metrics.setWordWrap(True); outer.addWidget(metrics)
  scroll=QScrollArea(); scroll.setWidgetResizable(True); scroll.setFrameShape(QFrame.Shape.NoFrame)
  board=QFrame(); board.setObjectName("careerBoard"); box=QVBoxLayout(board); box.setContentsMargins(22,20,22,20); box.setSpacing(10)
  if state.qualifications:
   qual=QLabel("QUALIFICATIONS  ·  " + "  |  ".join(state.qualifications)); qual.setObjectName("sectionTitle"); box.addWidget(qual)
  if state.contacts:
   contact=QLabel("NETWORK  ·  " + "  |  ".join(state.contacts)); contact.setObjectName("sectionTitle"); contact.setWordWrap(True); box.addWidget(contact)
  events=list(reversed(state.events[-100:]))
  if not events:
   label=QLabel("Your board is waiting for its first pin. Every application, call, appointment and achievement will be recorded here."); label.setObjectName("mutedText"); label.setWordWrap(True); box.addWidget(label)
  for event in events:
   item=QLabel(f"●  DAY {event.get('day',0)}  ·  {event.get('title','Career event').upper()}\n     {event.get('detail','')}"); item.setObjectName("boardEntry"); item.setWordWrap(True); box.addWidget(item)
  scroll.setWidget(board); outer.addWidget(scroll,1)
