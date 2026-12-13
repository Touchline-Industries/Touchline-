"""Office-first shell with persistent views and short physical transitions."""
from PySide6.QtCore import QTimer
from PySide6.QtWidgets import QMainWindow,QStackedWidget,QWidget,QVBoxLayout,QLabel,QPushButton
from football_manager.config import WINDOW_MIN_HEIGHT,WINDOW_MIN_WIDTH,SAVE_DIR
from football_manager.core.save_manager import SaveManager
from football_manager.ui.pages.career_setup import CareerSetupPage
from football_manager.ui.pages.slots import SlotSelectionPage
from football_manager.ui.pages.office import OfficePage
from football_manager.ui.pages.laptop import LaptopPage
from football_manager.ui.pages.phone import PhonePage
from football_manager.ui.pages.board import CareerBoardPage

class MainWindow(QMainWindow):
 def __init__(self):
  super().__init__(); self.setWindowTitle("Touchline | A Football Career"); self.setMinimumSize(WINDOW_MIN_WIDTH,WINDOW_MIN_HEIGHT); self.resize(1280,720)
  self.save_manager=SaveManager(SAVE_DIR); self.state=None; self.active_slot=None; self.views={}; self.pending_email_opening=None; self.phone_action=""
  self.stack=QStackedWidget(); self.setCentralWidget(self.stack)
  self.slot_page=SlotSelectionPage(self.save_manager); self.slot_page.load_requested.connect(self._load_slot); self.slot_page.new_requested.connect(self._new_slot); self.stack.addWidget(self.slot_page)
  self.setup_page=CareerSetupPage(); self.setup_page.profile_created.connect(self._profile_created); self.stack.addWidget(self.setup_page)
  self.transition=QWidget(); box=QVBoxLayout(self.transition); box.setContentsMargins(80,80,80,80); self.transition_label=QLabel("You step away from the desk…"); self.transition_label.setObjectName("pageTitle"); self.transition_label.setWordWrap(True); box.addStretch(1); box.addWidget(self.transition_label); box.addStretch(1); self.stack.addWidget(self.transition)
  self.stack.setCurrentWidget(self.slot_page)
 def _new_slot(self,slot): self.active_slot=slot; self.setup_page.reset_form(); self.stack.setCurrentWidget(self.setup_page)
 def _load_slot(self,slot):
  try: self.state=self.save_manager.load(slot); self.active_slot=slot; self._clear_views(); self._open_office()
  except (ValueError,TypeError,OSError) as exc: self._show_inline_error(str(exc))
 def _profile_created(self,state): self.state=state; self._clear_views(); self._save_state(); self._open_office()
 def _clear_views(self):
  for widget in self.views.values(): self.stack.removeWidget(widget); widget.deleteLater()
  self.views={}
 def _save_state(self,state=None):
  if state is not None:self.state=state
  if self.state and self.active_slot:self.save_manager.save(self.active_slot,self.state)
 def _open_office(self):
  office=self.views.get("office")
  if office is None:
   office=OfficePage(self.state); self.views["office"]=office; self.stack.addWidget(office)
   office.laptop_clicked.connect(self._open_laptop); office.phone_clicked.connect(self._enter_phone); office.board_clicked.connect(self._open_board)
  office.refresh_state(self.state); self.stack.setCurrentWidget(office); office.scene.setFocus()
 def _open_laptop(self):
  laptop=self.views.get("laptop")
  if laptop is None:
   laptop=LaptopPage(self.state,self._save_state); self.views["laptop"]=laptop; self.stack.addWidget(laptop)
   laptop.return_to_office.connect(self._open_office); laptop.phone_call_ready.connect(self._walk_to_phone); laptop.email_requested.connect(self._walk_to_phone_to_email)
  laptop.refresh(); self.stack.setCurrentWidget(laptop)
 def _walk_to_phone(self):
  self.pending_email_opening=None; self.phone_action="call"
  self._open_office()
  self.views["office"].set_instruction("A club is calling. Walk to the telephone with WASD / arrows, then press E.","phone")
 def _walk_to_phone_to_email(self,opening):
  self.pending_email_opening=opening; self.phone_action="email"
  self._open_office()
  self.views["office"].set_instruction("Your application is ready. Walk to the telephone, press E, and send the email.","phone")
 def _enter_phone(self):
  if self.phone_action=="email" and self.pending_email_opening is not None:
   self._open_phone(self.pending_email_opening)
  elif self.phone_action=="call" or (self.state and self.state.pending_call_id):
   self._open_phone()
  else:
   self.views["office"].set_instruction("No email draft or incoming call. Return to the laptop and continue your work.","phone")
 def _open_phone(self,draft_opening=None):
  old=self.views.pop("phone",None)
  if old:self.stack.removeWidget(old); old.deleteLater()
  phone=PhonePage(self.state,self._save_state,draft_opening); self.views["phone"]=phone; self.stack.addWidget(phone)
  phone.return_to_office.connect(self._open_office); phone.offer_received.connect(self._return_to_laptop); phone.email_sent.connect(self._return_to_laptop); self.stack.setCurrentWidget(phone)
 def _return_to_laptop(self):
  self._save_state(); self.phone_action=""; self.pending_email_opening=None
  self._open_office()
  self.views["office"].set_instruction("Done on the phone. Walk back to your laptop and press E to continue.","laptop")
 def _open_board(self):
  old=self.views.pop("board",None)
  if old:self.stack.removeWidget(old); old.deleteLater()
  board=CareerBoardPage(self.state); self.views["board"]=board; self.stack.addWidget(board); board.return_to_office.connect(self._open_office); self.stack.setCurrentWidget(board)
 def _show_inline_error(self,message):
  page=QWidget(); layout=QVBoxLayout(page); label=QLabel(f"Unable to open this career: {message}"); label.setWordWrap(True)
  back=QPushButton("Return to career slots"); back.clicked.connect(lambda:self.stack.setCurrentWidget(self.slot_page)); layout.addWidget(label); layout.addWidget(back); layout.addStretch(1); self.stack.addWidget(page); self.stack.setCurrentWidget(page)
