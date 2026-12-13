"""Physical phone: send applications and answer incoming club calls."""
from PySide6.QtCore import Signal,QTimer,Qt
from PySide6.QtWidgets import QWidget,QVBoxLayout,QHBoxLayout,QLabel,QPushButton,QFrame,QApplication
from football_manager.core.career import CareerService

class PhonePage(QWidget):
 return_to_office=Signal(); offer_received=Signal(); email_sent=Signal()
 def __init__(self,state,save_callback=None,draft_opening=None):
  super().__init__(); self.state=state; self.save_callback=save_callback or (lambda *_:None); self.draft_opening=draft_opening
  outer=QVBoxLayout(self); outer.setContentsMargins(50,30,50,30); outer.setSpacing(16)
  top=QHBoxLayout(); back=QPushButton("← Return to office"); back.clicked.connect(self._leave); top.addWidget(back); top.addStretch(1); outer.addLayout(top)
  eyebrow=QLabel("HOME OFFICE  /  MOBILE PHONE"); eyebrow.setObjectName("eyebrow")
  self.title=QLabel("Email on your phone" if draft_opening else "Incoming call"); self.title.setObjectName("pageTitle"); outer.addWidget(eyebrow); outer.addWidget(self.title)
  card=QFrame(); card.setObjectName("contentCard"); box=QVBoxLayout(card); box.setContentsMargins(30,28,30,28); box.setSpacing(16)
  self.indicator=QLabel("✉  NEW EMAIL" if draft_opening else "●  INCOMING CALL"); self.indicator.setAlignment(Qt.AlignmentFlag.AlignCenter); self.indicator.setStyleSheet("font-size:18px;font-weight:800;color:#e28b68;")
  self.caller=QLabel(""); self.caller.setObjectName("pageTitle"); self.caller.setAlignment(Qt.AlignmentFlag.AlignCenter)
  self.detail=QLabel(""); self.detail.setObjectName("mutedText"); self.detail.setAlignment(Qt.AlignmentFlag.AlignCenter); self.detail.setWordWrap(True)
  box.addStretch(1); box.addWidget(self.indicator); box.addWidget(self.caller); box.addWidget(self.detail)
  self.action=QPushButton("Pick up  ·  Answer call" if not draft_opening else "Send application email"); self.action.setObjectName("primaryButton"); self.action.setMinimumHeight(48); self.action.clicked.connect(self._action); box.addWidget(self.action)
  self.result=QLabel(""); self.result.setObjectName("sectionTitle"); self.result.setAlignment(Qt.AlignmentFlag.AlignCenter); self.result.setWordWrap(True); box.addWidget(self.result); box.addStretch(1)
  outer.addWidget(card,1)
  self.calls=list(reversed([c for c in state.calls if c.get('status')=='ringing']))
  self.active=self.calls[0] if self.calls and not draft_opening else None
  self.phase=0; self.timer=QTimer(self); self.timer.timeout.connect(self._ring)
  if not draft_opening:self.timer.start(650)
  self._refresh()
 def _refresh(self):
  if self.draft_opening:
   self.caller.setText(f"To: Recruitment department · {self.draft_opening.club}")
   self.detail.setText(f"Subject: Application for {self.draft_opening.role}\n\nDear Recruitment Team,\n\nI would like to apply for the {self.draft_opening.role} position at {self.draft_opening.club}. I am eager to begin contributing to professional football and would welcome the opportunity to discuss my application.\n\nRegards, {self.state.manager_name}")
   self.action.setEnabled(True)
  elif self.active:
   self.caller.setText(self.active['club']); self.detail.setText(f"They are calling about the {self.active['role']} position. Pick up to speak with the club."); self.action.setEnabled(True)
  else:
   self.indicator.setText("●  NO ACTIVE CALL"); self.caller.setText("The line is quiet"); self.detail.setText("There are no unanswered calls. Return to your laptop and advance the calendar while applications are being reviewed."); self.action.setEnabled(False)
 def _ring(self):
  if not self.active:return
  self.phase=(self.phase+1)%2; self.indicator.setText("●  INCOMING CALL" if self.phase else "◉  INCOMING CALL")
  self.indicator.setStyleSheet(f"font-size:18px;font-weight:900;color:{'#ed765f' if self.phase else '#8d493d'};")
  if self.phase==0: QApplication.beep()
 def _action(self):
  if self.draft_opening:
   result=CareerService.apply(self.state,self.draft_opening); self.result.setText(result['message']); self.indicator.setText("✓  EMAIL SENT"); self.action.setEnabled(False); self.draft_opening=None; self.save_callback(self.state); self.email_sent.emit(); return
  if not self.active:return
  self.timer.stop(); result=CareerService.answer_call(self.state,self.active['id']); self.result.setText(result['message']); self.indicator.setText("✓  CALL ANSWERED"); self.action.setEnabled(False); self.active=None; self.save_callback(self.state); self.offer_received.emit()
 def _leave(self):
  self.timer.stop(); self.return_to_office.emit()
