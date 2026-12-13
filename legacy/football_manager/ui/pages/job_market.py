"""Laptop vacancy board; application responses are intentionally delayed."""
from PySide6.QtCore import Qt, Signal
from PySide6.QtWidgets import QFrame,QHBoxLayout,QLabel,QPushButton,QScrollArea,QVBoxLayout,QWidget
from football_manager.core.career import OPENINGS,CareerService

class JobMarketPage(QWidget):
 application_requested = Signal(object)
 def __init__(self,state,save_callback):
  super().__init__(); self.state=state; self.save_callback=save_callback
  outer=QVBoxLayout(self); outer.setContentsMargins(20,16,20,12); outer.setSpacing(10)
  eyebrow=QLabel("RECRUITMENT NETWORK  /  VACANCIES"); eyebrow.setObjectName("eyebrow")
  title=QLabel("Available opportunities"); title.setObjectName("pageTitle")
  outer.addWidget(eyebrow); outer.addWidget(title)
  self.summary=QLabel(""); self.summary.setObjectName("sectionTitle"); outer.addWidget(self.summary)
  self.feedback=QLabel("Applications are sent by email. Clubs respond after several in-game days."); self.feedback.setObjectName("mutedText"); self.feedback.setWordWrap(True); outer.addWidget(self.feedback)
  scroll=QScrollArea(); scroll.setWidgetResizable(True); scroll.setFrameShape(QFrame.Shape.NoFrame)
  self.host=QWidget(); self.items=QVBoxLayout(self.host); self.items.setContentsMargins(0,0,8,0); self.items.setSpacing(10); scroll.setWidget(self.host); outer.addWidget(scroll,1); self.refresh()
 def refresh(self):
  while self.items.count():
   item=self.items.takeAt(0); w=item.widget()
   if w: w.deleteLater()
  self.summary.setText((f"EMPLOYED  ·  {self.state.current_job_title} at {self.state.current_club}" if self.state.current_job_id else f"APPLICANT  ·  {self.state.manager_name}  |  Reputation {self.state.reputation}  |  Experience {self.state.experience}"))
  for opening in OPENINGS:
   card=QFrame(); card.setObjectName("contentCard"); row=QHBoxLayout(card); row.setContentsMargins(15,12,15,12); row.setSpacing(12)
   detail=QVBoxLayout(); detail.setSpacing(4)
   for text,obj in [(f"{opening.role.upper()}  ·  {opening.level.upper()}","eyebrow"),(opening.club,"sectionTitle"),(f"{opening.location}  •  {opening.salary}","mutedText"),(opening.description,"mutedText")]:
    lab=QLabel(text); lab.setObjectName(obj); lab.setWordWrap(True); detail.addWidget(lab)
   row.addLayout(detail,1)
   app=next((a for a in self.state.applications if a.get('job_id')==opening.id),None)
   action=QVBoxLayout(); status=(app or {}).get("status")
   if self.state.current_job_id==opening.id: caption="CURRENT JOB"; button=None
   elif self.state.current_job_id: caption="EMPLOYED"; button=None
   elif status=="offer": caption="OFFER RECEIVED"; button=QPushButton("Accept offer"); button.setObjectName("primaryButton"); button.clicked.connect(lambda checked=False,j=opening:self._accept(j))
   elif status in ("pending","call_waiting"): caption="APPLICATION IN REVIEW"; button=None
   elif status=="rejected": caption="NOT SELECTED"; button=QPushButton("Apply again"); button.setObjectName("primaryButton"); button.clicked.connect(lambda checked=False,j=opening:self._apply(j))
   elif status=="accepted": caption="APPOINTED"; button=None
   else: caption="OPEN POSITION"; button=QPushButton("Send application"); button.setObjectName("primaryButton"); button.clicked.connect(lambda checked=False,j=opening:self._apply(j))
   badge=QLabel(caption); badge.setAlignment(Qt.AlignmentFlag.AlignCenter); badge.setStyleSheet("color:#d9c39c;font-weight:700;background:#30271f;border-radius:7px;padding:8px;"); action.addWidget(badge)
   if button: button.setMinimumWidth(140); action.addWidget(button)
   row.addLayout(action); self.items.addWidget(card)
  self.items.addStretch(1)
 def _apply(self,opening):
  self.application_requested.emit(opening)
 def _accept(self,opening):
  try: CareerService.accept_offer(self.state,opening); self.feedback.setText(f"Appointment confirmed: {opening.role} at {opening.club}. Your first assignment is ready.")
  except ValueError as exc: self.feedback.setText(str(exc))
  self.save_callback(self.state); self.refresh()
