"""Sleek, modern Touchline OS shown when the player sits at the office laptop."""
from PySide6.QtCore import Signal, QDate, Qt, QTimer
from PySide6.QtWidgets import (
    QWidget, QVBoxLayout, QHBoxLayout, QLabel, QPushButton, QStackedWidget,
    QFrame, QComboBox, QCalendarWidget, QSizePolicy, QLineEdit, QTextEdit, QCheckBox, QGridLayout
)
from football_manager.core.career import CareerService
from football_manager.core.matches import MatchEngine
from football_manager.core.squad import ensure_squad, FORMATIONS, ROLE_BY_POSITION, validate_team_sheet, set_formation
from football_manager.core.tactics import OPTIONS, TACTICAL_DEFAULTS, validate_tactics
from football_manager.ui.pages.job_market import JobMarketPage
from PySide6.QtGui import QTextCharFormat, QColor


class LaptopPage(QWidget):
    return_to_office = Signal()
    phone_call_ready = Signal()
    email_requested = Signal(object)

    def __init__(self, state, save_callback):
        super().__init__()
        self.setObjectName("laptopPage")
        self.state = state
        self.save_callback = save_callback
        ensure_squad(self.state)
        if not self.state.tactics: self.state.tactics = dict(TACTICAL_DEFAULTS)
        self.nav_buttons = []

        outer = QVBoxLayout(self)
        outer.setContentsMargins(30, 24, 30, 24)
        outer.setSpacing(0)

        # The dark, thin-bezel display is visually separate from the physical room.
        display = QFrame()
        display.setObjectName("laptopDisplay")
        display.setSizePolicy(QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Expanding)
        shell = QVBoxLayout(display)
        shell.setContentsMargins(18, 15, 18, 14)
        shell.setSpacing(12)
        outer.addWidget(display, 1)

        # OS title bar / system chrome.
        top = QHBoxLayout()
        top.setSpacing(10)
        light = QLabel("●")
        light.setObjectName("laptopStatusLight")
        light.setFixedWidth(16)
        brand = QLabel("TOUCHLINE")
        brand.setObjectName("laptopBrand")
        slash = QLabel("/  CAREER DESKTOP")
        slash.setObjectName("laptopBrandSub")
        top.addWidget(light)
        top.addWidget(brand)
        top.addWidget(slash)
        top.addStretch(1)
        self.clock = QLabel("")
        self.clock.setObjectName("laptopClock")
        top.addWidget(self.clock)
        back = QPushButton("↙  Back to office")
        back.setObjectName("laptopExit")
        back.clicked.connect(self.return_to_office.emit)
        top.addWidget(back)
        shell.addLayout(top)

        divider = QFrame()
        divider.setObjectName("laptopDivider")
        divider.setFixedHeight(1)
        shell.addWidget(divider)

        # Workspace: narrow application dock plus a full-width content surface.
        body = QHBoxLayout()
        body.setSpacing(15)
        shell.addLayout(body, 1)

        sidebar = QFrame()
        sidebar.setObjectName("laptopSidebar")
        sidebar.setFixedWidth(205)
        side = QVBoxLayout(sidebar)
        side.setContentsMargins(8, 12, 8, 12)
        side.setSpacing(7)
        side_label = QLabel("YOUR WORKSPACE")
        side_label.setObjectName("laptopSectionLabel")
        side.addWidget(side_label)

        self.stack = QStackedWidget()
        self.stack.setObjectName("laptopAppSurface")
        self.overview_page = self._overview_view()
        self.stack.addWidget(self.overview_page)
        self.market = JobMarketPage(state, save_callback)
        self.market.application_requested.connect(self.email_requested.emit)
        self.stack.addWidget(self.market)
        self.mail_page = self._mail_view()
        self.stack.addWidget(self.mail_page)
        self.news_page = self._news_view()
        self.stack.addWidget(self.news_page)
        self.task_page = self._task_view()
        self.stack.addWidget(self.task_page)
        self.calendar_page = self._calendar_view()
        self.stack.addWidget(self.calendar_page)
        self.team_sheet_page = self._team_sheet_view(); self.stack.addWidget(self.team_sheet_page)
        self.tactics_page = self._tactics_view(); self.stack.addWidget(self.tactics_page)
        self.match_centre_page = self._match_centre_view(); self.stack.addWidget(self.match_centre_page)

        nav_items = (("Overview", "⌂"), ("Squad & team", "♟"), ("Tactics", "⌁"), ("Fixtures", "▦"), ("Match centre", "⚽"), ("Recruitment", "▤"), ("Inbox", "✉"), ("Football news", "◉"), ("Assignments", "✓"))
        for i, (name, glyph) in enumerate(nav_items):
            button = QPushButton(f"{glyph}   {name}")
            button.setObjectName("laptopNavButton")
            button.setCheckable(True)
            button.setCursor(Qt.CursorShape.PointingHandCursor)
            button.clicked.connect(lambda checked=False, n=i: self.show_tab(n))
            self.nav_buttons.append(button)
            side.addWidget(button)
        self.nav_buttons[0].setChecked(True)
        side.addStretch(1)
        profile = QLabel(f"MANAGER\n{state.manager_name.upper()}")
        profile.setObjectName("laptopProfile")
        profile.setWordWrap(True)
        side.addWidget(profile)
        body.addWidget(side)
        body.addWidget(self.stack, 1)

        # Bottom system bar: time controls stay visible without obscuring the apps.
        footer = QHBoxLayout()
        footer.setSpacing(9)
        self.system_status = QLabel("SYSTEM READY  ·  CAREER DATA SAVED LOCALLY")
        self.system_status.setObjectName("laptopSystemStatus")
        footer.addWidget(self.system_status)
        footer.addStretch(1)
        self.advance = QPushButton("＋  Advance one day")
        self.advance.setObjectName("laptopAdvance")
        self.advance.clicked.connect(self._advance_day)
        self.advance_week = QPushButton("Advance 7 days")
        self.advance_week.setObjectName("laptopSecondary")
        self.advance_week.clicked.connect(lambda: self._advance(7))
        footer.addWidget(self.advance_week)
        footer.addWidget(self.advance)
        shell.addLayout(footer)
        self.refresh()

    def show_tab(self, index):
        page_order = [0, 6, 7, 5, 8, 1, 2, 3, 4]
        self.stack.setCurrentIndex(page_order[index])
        for i, button in enumerate(self.nav_buttons):
            button.setChecked(i == index)
        self.refresh()

    def _overview_view(self):
     page=QWidget(); root=QVBoxLayout(page); root.setContentsMargins(26,22,26,22); root.setSpacing(18)
     hero=QFrame(); hero.setObjectName("fmHero"); row=QHBoxLayout(hero); row.setContentsMargins(24,20,24,20)
     info=QVBoxLayout(); eyebrow=QLabel("CLUB OVERVIEW  /  FIRST TEAM"); eyebrow.setObjectName("fmEyebrow")
     self.overview_club=QLabel(self.state.current_club or "Your Club"); self.overview_club.setObjectName("fmClubTitle")
     self.overview_meta=QLabel("Career hub · Season 2026/27"); self.overview_meta.setObjectName("fmMeta")
     info.addWidget(eyebrow); info.addWidget(self.overview_club); info.addWidget(self.overview_meta); row.addLayout(info,1)
     crest=QLabel("FC"); crest.setObjectName("fmCrest"); crest.setAlignment(Qt.AlignmentFlag.AlignCenter); crest.setFixedSize(86,86); row.addWidget(crest)
     root.addWidget(hero)
     metrics=QGridLayout(); metrics.setHorizontalSpacing(12); metrics.setVerticalSpacing(12)
     self.overview_metrics=[]
     for i,(label,value) in enumerate((("LEAGUE POSITION","—"),("POINTS","0"),("RECENT FORM","—"),("NEXT FIXTURE","No fixture"))):
      card=QFrame(); card.setObjectName("fmMetric"); box=QVBoxLayout(card); box.setContentsMargins(16,14,16,14)
      l=QLabel(label); l.setObjectName("fmMetricLabel"); v=QLabel(value); v.setObjectName("fmMetricValue"); box.addWidget(l); box.addWidget(v); metrics.addWidget(card,0,i); self.overview_metrics.append(v)
     root.addLayout(metrics)
     lower=QHBoxLayout(); lower.setSpacing(14)
     form_card=QFrame(); form_card.setObjectName("fmPanel"); f=QVBoxLayout(form_card); fh=QLabel("RECENT RESULTS"); fh.setObjectName("fmPanelTitle"); f.addWidget(fh); self.overview_results=QLabel("Your match history will appear here."); self.overview_results.setObjectName("fmBody"); self.overview_results.setWordWrap(True); f.addWidget(self.overview_results); lower.addWidget(form_card,1)
     news_card=QFrame(); news_card.setObjectName("fmPanel"); n=QVBoxLayout(news_card); nh=QLabel("CLUB & WORLD NEWS"); nh.setObjectName("fmPanelTitle"); n.addWidget(nh); self.overview_news=QLabel("The latest headlines will appear here."); self.overview_news.setObjectName("fmBody"); self.overview_news.setWordWrap(True); n.addWidget(self.overview_news); lower.addWidget(news_card,1)
     root.addLayout(lower,1); return page

    def _refresh_overview(self):
     self.overview_club.setText(self.state.current_club or "Your Club")
     self.overview_meta.setText(f"{self.state.current_job_title or 'Career'}  ·  {self.state.season}  ·  {self.state.current_date}")
     self.overview_metrics[0].setText("—")
     self.overview_metrics[1].setText(str(getattr(self.state,"league_points",0)))
     recent=list(getattr(self.state,"matches",[]))[-5:]
     form=[]
     for match in recent:
      result=match.get("result",""); form.append(result[:1].upper() if result else "·")
     self.overview_metrics[2].setText("  ".join(form) if form else "—")
     upcoming=next((x for x in getattr(self.state,"fixtures",[]) if not x.get("played")),None)
     self.overview_metrics[3].setText((upcoming.get("opponent","TBC") if upcoming else "To be scheduled"))
     self.overview_results.setText("\n".join([f"{m.get('date','')}   {m.get('score','—')}   {m.get('opponent','Opponent')}" for m in reversed(recent)]) or "No completed fixtures yet.")
     headlines=list(getattr(self.state,"news",[]))[-4:]
     self.overview_news.setText("\n\n".join([x.get("headline",x.get("subject","Football update")) for x in reversed(headlines)]) or "No new headlines.")

    def _mail_view(self):
     page=QWidget(); layout=QVBoxLayout(page); title=QLabel("INBOX"); title.setObjectName("pageTitle"); layout.addWidget(title)
     self.mail_list=QVBoxLayout(); layout.addLayout(self.mail_list); layout.addStretch(1); return page
    def _news_view(self):
     page=QWidget(); layout=QVBoxLayout(page); title=QLabel("EUROPEAN FOOTBALL WIRE"); title.setObjectName("pageTitle"); layout.addWidget(title)
     self.news_list=QVBoxLayout(); layout.addLayout(self.news_list); layout.addStretch(1); return page
    def _task_view(self):
     page=QWidget(); layout=QVBoxLayout(page); layout.setSpacing(14)
     self.task_title=QLabel("NO ACTIVE ASSIGNMENT"); self.task_title.setObjectName("pageTitle"); layout.addWidget(self.task_title)
     self.task_brief=QLabel("Secure a football role to receive practical assignments."); self.task_brief.setObjectName("pageSubtitle"); self.task_brief.setWordWrap(True); layout.addWidget(self.task_brief)
     self.game_card=QFrame(); self.game_card.setObjectName("taskGameCard"); game=QVBoxLayout(self.game_card); game.setContentsMargins(22,20,22,20); game.setSpacing(12)
     self.game_round=QLabel("PRACTICAL CHALLENGE"); self.game_round.setObjectName("taskEyebrow"); game.addWidget(self.game_round)
     self.challenge_prompts=[]; self.challenge_answers=[]
     self.game_prompt=QLabel("Your assignment will appear here."); self.game_prompt.setObjectName("taskPrompt"); self.game_prompt.setWordWrap(True); game.addWidget(self.game_prompt)
     self.game_target=QLabel(""); self.game_target.setObjectName("typingTarget"); self.game_target.setWordWrap(True); game.addWidget(self.game_target)
     self.game_input=QLineEdit(); self.game_input.setObjectName("typingInput"); self.game_input.setPlaceholderText("Type the text shown above…"); self.game_input.returnPressed.connect(self._next_round); game.addWidget(self.game_input)
     self.game_timer_label=QLabel("READY  ·  45 SECONDS"); self.game_timer_label.setObjectName("taskTimer"); game.addWidget(self.game_timer_label)
     actions=QHBoxLayout(); self.start_game=QPushButton("Start challenge"); self.start_game.setObjectName("primaryButton"); self.start_game.clicked.connect(self._start_minigame); actions.addWidget(self.start_game)
     self.next_round_button=QPushButton("Submit round  →"); self.next_round_button.setObjectName("primaryButton"); self.next_round_button.clicked.connect(self._next_round); self.next_round_button.setEnabled(False); actions.addWidget(self.next_round_button); game.addLayout(actions)
     layout.addWidget(self.game_card)
     self.task_feedback=QLabel(""); self.task_feedback.setObjectName("mutedText"); self.task_feedback.setWordWrap(True); layout.addWidget(self.task_feedback)
     self.promote=QPushButton("Request promotion"); self.promote.setObjectName("secondaryButton"); self.promote.clicked.connect(self._promote); layout.addWidget(self.promote)
     # Staff can only approach the manager about selection after a poor run.
     self.manager_card=QFrame(); self.manager_card.setObjectName("taskGameCard"); manager=QVBoxLayout(self.manager_card); manager.setContentsMargins(18,16,18,16)
     manager_title=QLabel("STAFF CHANNEL  /  MANAGER CONTACT"); manager_title.setObjectName("taskEyebrow"); manager.addWidget(manager_title)
     self.manager_form=QComboBox(); self.manager_form.addItems(["4-3-3","4-2-3-1","4-4-2","3-5-2","3-4-2-1","4-1-4-1"]); manager.addWidget(self.manager_form)
     self.manager_notes=QLineEdit(); self.manager_notes.setPlaceholderText("Why should the team use this shape?"); manager.addWidget(self.manager_notes)
     self.manager_submit=QPushButton("Contact manager with team-sheet proposal"); self.manager_submit.setObjectName("secondaryButton"); self.manager_submit.clicked.connect(self._recommend_team_sheet); manager.addWidget(self.manager_submit)
     self.manager_feedback=QLabel("The manager will only consider a proposal during a poor run of results."); self.manager_feedback.setObjectName("mutedText"); self.manager_feedback.setWordWrap(True); manager.addWidget(self.manager_feedback)
     layout.addWidget(self.manager_card)
     self._mini_timer=QTimer(self); self._mini_timer.setInterval(1000); self._mini_timer.timeout.connect(self._tick_minigame)
     self._mini_remaining=45; self._mini_index=0; self._mini_targets=[]; self._mini_inputs=[]; self._mini_elapsed=0; self._mini_running=False
     self.match_title=QLabel("MATCHDAY MANAGEMENT"); self.match_title.setObjectName("sectionTitle"); layout.addWidget(self.match_title)
     self.tactic=QComboBox(); self.tactic.addItem("Balanced", "balanced"); self.tactic.addItem("High press", "press"); self.tactic.addItem("Counter-attack", "counter"); self.tactic.addItem("Possession", "possession"); layout.addWidget(self.tactic)
     self.opponent=QComboBox(); self.opponent.addItems(["York City","Oldham Athletic","FC Schalke 04","Real Zaragoza","US Triestina Calcio","FC Sochaux-Montbéliard","Deportivo de La Coruña","Rot-Weiss Essen"]); layout.addWidget(self.opponent)
     self.play_match=QPushButton("Play next match"); self.play_match.setObjectName("primaryButton"); self.play_match.clicked.connect(self._play_match); layout.addWidget(self.play_match)
     self.match_feedback=QLabel(""); self.match_feedback.setObjectName("mutedText"); self.match_feedback.setWordWrap(True); layout.addWidget(self.match_feedback); layout.addStretch(1); return page

    def _team_sheet_view(self):
     page=QWidget(); root=QVBoxLayout(page); title=QLabel("FIRST-TEAM SQUAD & TEAM SHEET"); title.setObjectName("pageTitle"); root.addWidget(title)
     self.squad_summary=QLabel("Select your matchday eleven, roles and substitutes."); self.squad_summary.setObjectName("pageSubtitle"); root.addWidget(self.squad_summary)
     bar=QHBoxLayout(); bar.addWidget(QLabel("FORMATION")); self.formation_box=QComboBox()
     for formation in FORMATIONS: self.formation_box.addItem(formation,formation)
     saved_index=self.formation_box.findData(self.state.team_sheet.get("formation","4-3-3")); self.formation_box.setCurrentIndex(max(0,saved_index))
     self.formation_box.currentIndexChanged.connect(self._formation_changed); bar.addWidget(self.formation_box); bar.addStretch(1)
     auto=QPushButton("Auto-select strongest XI"); auto.setObjectName("secondaryButton"); auto.clicked.connect(self._auto_pick_team); bar.addWidget(auto); root.addLayout(bar)
     self.team_rows=QVBoxLayout(); root.addLayout(self.team_rows)
     leadership=QHBoxLayout(); leadership.addWidget(QLabel("CAPTAIN")); self.captain_box=QComboBox(); leadership.addWidget(self.captain_box,1)
     leadership.addWidget(QLabel("SET PIECES")); self.set_piece_box=QComboBox(); leadership.addWidget(self.set_piece_box,1); root.addLayout(leadership)
     self.team_validation=QLabel(""); self.team_validation.setWordWrap(True); self.team_validation.setObjectName("mutedText"); root.addWidget(self.team_validation)
     save=QPushButton("Save matchday team sheet"); save.setObjectName("primaryButton"); save.clicked.connect(self._save_team_sheet); root.addWidget(save)
     root.addStretch(1); self._build_team_rows(); return page

    def _build_team_rows(self):
     while self.team_rows.count():
      item=self.team_rows.takeAt(0); child_layout=item.layout()
      if child_layout:
       while child_layout.count():
        child=child_layout.takeAt(0); widget=child.widget()
        if widget: widget.deleteLater()
      widget=item.widget()
      if widget: widget.deleteLater()
     sheet=self.state.team_sheet; formation=sheet.get("formation","4-3-3"); slots=FORMATIONS.get(formation,FORMATIONS["4-3-3"])
     by_id={p["id"]:p for p in self.state.squad}; starters=list(sheet.get("starters",[]))
     self.role_boxes={}
     for i,position in enumerate(slots):
      row=QHBoxLayout(); label=QLabel(f"{i+1:02d}  {position}"); label.setMinimumWidth(90); row.addWidget(label)
      combo=QComboBox(); combo.addItem("— Select player —","")
      for player in self.state.squad:
       unavailable=player.get("injury_days",0)>0 or player.get("suspended",False)
       text=f"{player['name']}  ·  {player['position']}  ·  OVR {player['overall']}" + ("  ·  UNAVAILABLE" if unavailable else "")
       combo.addItem(text,player["id"])
      current=starters[i] if i<len(starters) else ""
      idx=combo.findData(current)
      if idx>=0: combo.setCurrentIndex(idx)
      combo.currentIndexChanged.connect(lambda _=0,slot=i,box=combo:self._lineup_player_changed(slot,box.currentData()))
      row.addWidget(combo,3)
      role_box=QComboBox()
      from football_manager.core.squad import ROLE_BY_POSITION
      for role in ROLE_BY_POSITION.get(position,["Standard"]): role_box.addItem(role,role)
      selected_role=sheet.get("roles",{}).get(position,role_box.itemData(0)); role_index=role_box.findData(selected_role)
      if role_index>=0: role_box.setCurrentIndex(role_index)
      role_box.currentIndexChanged.connect(lambda _=0,pos=position,box=role_box:self.state.team_sheet.setdefault("roles",{}).__setitem__(pos,box.currentData()))
      self.role_boxes[position]=role_box; row.addWidget(role_box,2); self.team_rows.addLayout(row)
     for box,field in ((self.captain_box,"captain"),(self.set_piece_box,"set_piece_taker")):
      box.blockSignals(True); box.clear(); box.addItem("— Select —","")
      for pid in starters:
       if pid in by_id: box.addItem(by_id[pid]["name"],pid)
      index=box.findData(sheet.get(field)); box.setCurrentIndex(max(0,index)); box.blockSignals(False)
     self._update_team_validation()

    def _lineup_player_changed(self,slot,player_id):
     starters=list(self.state.team_sheet.get("starters",[])); expected=len(FORMATIONS[self.state.team_sheet.get("formation","4-3-3")])
     starters=(starters+[""]*expected)[:expected]; starters[slot]=player_id
     self.state.team_sheet["starters"]=starters
     self.state.team_sheet["bench"]=[p["id"] for p in sorted(self.state.squad,key=lambda p:p.get("overall",0),reverse=True) if p["id"] not in starters and p.get("injury_days",0)<=0 and not p.get("suspended")][:7]
     self._refresh_leadership_boxes(); self._update_team_validation()

    def _refresh_leadership_boxes(self):
     by_id={p["id"]:p for p in self.state.squad}; starters=self.state.team_sheet.get("starters",[])
     for box,field in ((self.captain_box,"captain"),(self.set_piece_box,"set_piece_taker")):
      previous=self.state.team_sheet.get(field); box.blockSignals(True); box.clear(); box.addItem("— Select —","")
      for pid in starters:
       if pid in by_id: box.addItem(by_id[pid]["name"],pid)
      index=box.findData(previous); box.setCurrentIndex(max(0,index)); box.blockSignals(False)

    def _formation_changed(self):
     if not hasattr(self,"formation_box"): return
     formation=self.formation_box.currentData()
     if formation and formation!=self.state.team_sheet.get("formation"):
      set_formation(self.state,formation); self._build_team_rows()

    def _auto_pick_team(self):
     from football_manager.core.squad import auto_select
     auto_select(self.state); self._build_team_rows(); self._save_team_sheet()

    def _update_team_validation(self):
     check=validate_team_sheet(self.state)
     if check["valid"]: self.team_validation.setText(f"READY  ·  {check['starter_count']} starters selected in {check['formation']}. Bench: {len(self.state.team_sheet.get('bench',[]))}.")
     else: self.team_validation.setText("TEAM SHEET NEEDS ATTENTION  ·  "+" ".join(check["errors"]))

    def _save_team_sheet(self):
     self.state.team_sheet["captain"]=self.captain_box.currentData()
     self.state.team_sheet["set_piece_taker"]=self.set_piece_box.currentData()
     check=validate_team_sheet(self.state); self._update_team_validation()
     if check["valid"]:
      self.state.tactical_familiarity=self.state.tactical_familiarity or {}
      shape=self.state.team_sheet["formation"]; self.state.tactical_familiarity[shape]=min(100,float(self.state.tactical_familiarity.get(shape,35))+1.5)
      self.save_callback(self.state); self.squad_summary.setText("Team sheet saved. Familiarity with this formation has improved slightly.")

    def _tactics_view(self):
     page=QWidget(); root=QVBoxLayout(page); title=QLabel("TACTICAL INSTRUCTIONS"); title.setObjectName("pageTitle"); root.addWidget(title)
     intro=QLabel("Build a coherent match plan. Aggressive combinations can create chances but increase fatigue and space behind your defence."); intro.setObjectName("pageSubtitle"); intro.setWordWrap(True); root.addWidget(intro)
     self.tactic_controls={}; grid=QGridLayout(); grid.setHorizontalSpacing(20); grid.setVerticalSpacing(10)
     fields=list(OPTIONS.items())
     for index,(key,values) in enumerate(fields):
      label=QLabel(key.replace("_"," ").upper()); label.setObjectName("taskEyebrow"); combo=QComboBox()
      for value in values: combo.addItem(value.replace("_"," ").title(),value)
      current=getattr(self.state,"tactics",{}).get(key,TACTICAL_DEFAULTS[key]); ix=combo.findData(current)
      if ix>=0: combo.setCurrentIndex(ix)
      self.tactic_controls[key]=combo; grid.addWidget(label,index//2*2,index%2); grid.addWidget(combo,index//2*2+1,index%2)
     self.offside_box=QCheckBox("Use an offside trap (higher risk against quick forwards)"); self.offside_box.setChecked(bool(self.state.tactics.get("offside_trap",False)))
     root.addLayout(grid); root.addWidget(self.offside_box)
     self.tactics_feedback=QLabel("Changes are saved as your preferred match plan."); self.tactics_feedback.setObjectName("mutedText"); root.addWidget(self.tactics_feedback)
     save=QPushButton("Save tactical plan"); save.setObjectName("primaryButton"); save.clicked.connect(self._save_tactics); root.addWidget(save); root.addStretch(1); return page

    def _save_tactics(self):
     raw={key:combo.currentData() for key,combo in self.tactic_controls.items()}; raw["offside_trap"]=self.offside_box.isChecked()
     self.state.tactics=validate_tactics(raw); self.state.selected_tactic=self.state.tactics.get("mentality","balanced")
     self.save_callback(self.state); self.tactics_feedback.setText("TACTICAL PLAN SAVED  ·  It will influence the next simulated match.")

    def _match_centre_view(self):
     page=QWidget(); root=QVBoxLayout(page); title=QLabel("MATCH CENTRE"); title.setObjectName("pageTitle"); root.addWidget(title)
     self.match_centre_subtitle=QLabel("Full match simulation · 90 minutes · tactical and player-level statistics"); self.match_centre_subtitle.setObjectName("pageSubtitle"); root.addWidget(self.match_centre_subtitle)
     controls=QHBoxLayout(); self.match_opponent=QComboBox(); self.match_opponent.addItems(["York City","Oldham Athletic","FC Schalke 04","Real Zaragoza","US Triestina Calcio","FC Sochaux-Montbéliard","Deportivo de La Coruña","Rot-Weiss Essen"]); controls.addWidget(self.match_opponent,1)
     self.match_home=QCheckBox("Home fixture"); self.match_home.setChecked(True); controls.addWidget(self.match_home)
     play=QPushButton("Simulate match"); play.setObjectName("primaryButton"); play.clicked.connect(self._simulate_match_centre); controls.addWidget(play); root.addLayout(controls)
     self.match_scoreline=QLabel("—  :  —"); self.match_scoreline.setObjectName("pageTitle"); root.addWidget(self.match_scoreline)
     self.match_report_text=QTextEdit(); self.match_report_text.setReadOnly(True); self.match_report_text.setObjectName("matchReport"); root.addWidget(self.match_report_text,1)
     return page

    def _simulate_match_centre(self):
     opponent=self.match_opponent.currentText(); result=MatchEngine.play(self.state,opponent,65,self.tactic.currentData() if hasattr(self,"tactic") else "balanced",self.match_home.isChecked())
     if result.get("status")!="played": self.match_report_text.setPlainText(result.get("message","Match unavailable.")); return
     report=result.get("report",{}); self.match_scoreline.setText(f"{self.state.current_club}  {result['score']}  {opponent}")
     lines=[f"RESULT: {result['result']}   |   FORMATION: {report.get('formation','—')}",f"POSSESSION: {report.get('possession',0)}%   |   EXPECTED GOALS: {report.get('xg_for',0)} – {report.get('xg_against',0)}",f"SHOTS: {report.get('shots',0)} ({report.get('shots_on_target',0)} on target)   |   OPPONENT: {report.get('shots_against',0)}",f"PASS ACCURACY: {report.get('pass_accuracy',0)}%   |   TACKLES: {report.get('tackles',0)}   |   INTERCEPTIONS: {report.get('interceptions',0)}",f"CARDS: {report.get('yellow_cards',0)} yellow, {report.get('red_cards',0)} red","","PLAYER RATINGS"]
     lines += [f"{p['name']}: {p['rating']:.1f}" for p in report.get("player_ratings",[])]
     lines += ["","COMMENTARY"]+[f"{e['minute']}'  {e['description']}" for e in report.get("events",[])]
     self.match_report_text.setPlainText("\n".join(lines)); self.save_callback(self.state); self.refresh()

    def _task_targets(self, kind):
     bank={
      "kit": [("MATCHDAY SHIRT  /  TYPE THE PLAYER NAME", "Mohamed Salah"), ("PRINT THE CAPTAIN'S SHIRT", "Virgil van Dijk"), ("FINAL SHIRT BEFORE KICK-OFF", "Dominik Szoboszlai")],
      "logistics": [("ENTER THE EQUIPMENT STOCK CODE", "MEDICAL-KIT-24"), ("CONFIRM THE DELIVERY LABEL", "MATCHDAY-BALLS-18"), ("RECORD THE INVENTORY LOCATION", "FIRST-TEAM-STORE")],
      "scouting": [("TYPE THE PROSPECT'S NAME FROM YOUR REPORT", "Jude Bellingham"), ("ENTER THE PLAYER PROFILE TAG", "TECHNICAL-POTENTIAL"), ("FILE THE SCOUTING REFERENCE", "REGIONAL-REPORT-07")],
      "analysis": [("ENTER THE OPPONENT'S KEY PATTERN", "HIGH PRESS LEFT CHANNEL"), ("TYPE THE PRESSING TRIGGER", "BACK PASS TO CENTRE BACK"), ("FILE THE MATCH INSIGHT", "OVERLOAD THE RIGHT HALF SPACE")],
      "coaching": [("ENTER THE SESSION FOCUS", "FIRST TOUCH UNDER PRESSURE"), ("TYPE THE DRILL SEQUENCE", "SCAN RECEIVE TURN PLAY"), ("RECORD THE COACHING CUE", "BODY SHAPE BEFORE RECEIVING")],
     }
     return bank.get(kind, bank["analysis"])

    def _start_minigame(self):
     task=self.state.current_task
     if not task or task.get("completed") or self.state.day < getattr(self.state,"task_cooldown_until_day",0): return
     self._mini_targets=self._task_targets(task.get("kind")); self._mini_inputs=[]; self._mini_index=0; self._mini_remaining=45; self._mini_elapsed=0; self._mini_running=True
     self.start_game.setEnabled(False); self.next_round_button.setEnabled(True); self.game_input.setEnabled(True); self.game_input.clear(); self.game_input.setFocus()
     self._show_mini_round(); self._mini_timer.start()

    def _show_mini_round(self):
     prompt,target=self._mini_targets[self._mini_index]
     self.game_round.setText(f"ROUND {self._mini_index+1} OF 3  ·  TYPE ACCURATELY")
     self.game_prompt.setText(prompt); self.game_target.setText(target); self.game_input.clear(); self.game_input.setFocus()

    def _tick_minigame(self):
     if not self._mini_running: return
     self._mini_remaining-=1; self._mini_elapsed+=1
     self.game_timer_label.setText(f"TIME LEFT  ·  {self._mini_remaining:02d}s")
     if self._mini_remaining<=0: self._finish_minigame()

    def _next_round(self):
     if not self._mini_running: return
     self._mini_inputs.append(self.game_input.text())
     if self._mini_index<2:
      self._mini_index+=1; self._show_mini_round()
     else: self._finish_minigame()

    def _finish_minigame(self):
     self._mini_timer.stop(); self._mini_running=False
     while len(self._mini_inputs)<3: self._mini_inputs.append("")
     from difflib import SequenceMatcher
     scores=[]
     for (_,target),typed in zip(self._mini_targets,self._mini_inputs): scores.append(SequenceMatcher(None,target.casefold(),typed.strip().casefold()).ratio())
     accuracy=round(sum(scores)/len(scores)*100); total_chars=sum(len(x) for x in self._mini_inputs)
     wpm=round((total_chars/5)/max(1,self._mini_elapsed)*60)
     speed_score=min(100, round(wpm/72*100))
     performance=round(accuracy*.78 + speed_score*.22)
     choice=0 if performance>=88 else 1 if performance>=66 else 2
     result=CareerService.complete_task(self.state,choice)
     self.state.last_minigame_result={"accuracy":accuracy,"wpm":wpm,"time_seconds":self._mini_elapsed,"scores":scores}
     self.task_feedback.setText(f"CHALLENGE RESULT  ·  {accuracy}% accuracy  ·  {wpm} WPM  ·  PERFORMANCE {performance}/100\n{result['message']}")
     self.game_timer_label.setText("CHALLENGE COMPLETE")
     self.game_input.setEnabled(False); self.next_round_button.setEnabled(False); self.start_game.setEnabled(False)
     self.save_callback(self.state); self.refresh()
     if self.state.pending_call_id: self.phone_call_ready.emit()

    def _recommend_team_sheet(self):
     result=CareerService.recommend_team_sheet(self.state,self.manager_form.currentText(),self.manager_notes.text())
     self.manager_feedback.setText(result["message"]); self.save_callback(self.state)
     if result["status"]=="heard": self.manager_notes.clear()
    def _calendar_view(self):
     page=QWidget(); layout=QVBoxLayout(page); title=QLabel("CAREER CALENDAR"); title.setObjectName("pageTitle"); layout.addWidget(title)
     self.calendar=QCalendarWidget(); self.calendar.setGridVisible(True); self.calendar.clicked.connect(self._calendar_selected); layout.addWidget(self.calendar,1)
     self.calendar_details=QLabel("Select a date to inspect fixtures, calls and task availability."); self.calendar_details.setObjectName("pageSubtitle"); self.calendar_details.setWordWrap(True); layout.addWidget(self.calendar_details)
     return page
    def _calendar_selected(self,qdate):
     day=qdate.toString("yyyy-MM-dd"); entries=[]
     for fixture in getattr(self.state,"fixtures",[]):
      if fixture.get("date")==day: entries.append(f"MATCH  ·  {self.state.current_club} vs {fixture.get('opponent')}  ·  {'HOME' if fixture.get('home') else 'AWAY'}")
     for app in self.state.applications:
      if app.get("response_day")==self.state.day+(qdate.toJulianDay()-QDate.fromString(self.state.current_date,'yyyy-MM-dd').toJulianDay()): entries.append(f"RECRUITMENT  ·  Expected response from {app.get('club')}")
     if self.state.current_job_id and self.state.task_cooldown_until_day:
      from datetime import date
      try:
       target=(date.fromisoformat(self.state.current_date)+(qdate.toJulianDay()-QDate.fromString(self.state.current_date,'yyyy-MM-dd').toJulianDay())*__import__('datetime').timedelta(days=1)).isoformat()
       if target and qdate.toJulianDay()-QDate.fromString(self.state.current_date,'yyyy-MM-dd').toJulianDay()+self.state.day>=self.state.task_cooldown_until_day: entries.append("CAREER  ·  A new assignment can be available")
      except Exception: pass
     self.calendar_details.setText("\n".join(entries) if entries else f"{day}  ·  No scheduled fixture or career event.")
    def refresh(self):
     self.clock.setText(f"{self.state.current_date}  ·  DAY {self.state.day}")
     ensure_squad(self.state)
     self._refresh_overview()
     self.market.refresh()
     for layout,items in [(self.mail_list,list(reversed(self.state.inbox[-30:]))),(self.news_list,list(reversed(self.state.news[-25:])) )]:
      while layout.count():
       item=layout.takeAt(0); w=item.widget()
       if w: w.deleteLater()
      if not items:
       lab=QLabel("Nothing here yet. The football world is quiet."); lab.setObjectName("mutedText"); layout.addWidget(lab)
      for item in items:
       card=QFrame(); card.setObjectName("contentCard"); box=QVBoxLayout(card)
       head=QLabel(f"{item.get('date','')}  ·  {item.get('subject',item.get('category','NEWS'))}"); head.setObjectName("sectionTitle")
       body=QLabel(item.get('body',item.get('headline',''))); body.setObjectName("mutedText"); body.setWordWrap(True)
       box.addWidget(head); box.addWidget(body); layout.addWidget(card)
     task=self.state.current_task
     if task:
      self.task_title.setText(task['title'].upper()); self.task_brief.setText(f"{task['department']}  ·  {task['brief']}\nComplete all three rounds. The first answer is the strongest professional decision; your score affects reputation, experience and morale.")
      self._mini_timer.stop(); self._mini_running=False
      self.game_round.setText("PRACTICAL CHALLENGE  ·  READY")
      self.game_prompt.setText("Start the timed task. Complete three job-specific typing rounds before the clock runs out.")
      self.game_target.setText("Your challenge will appear here.")
      self.game_input.clear(); self.game_input.setEnabled(False)
      self.game_timer_label.setText("45 SECONDS  ·  THREE ROUNDS")
      self.start_game.setEnabled(not task.get('completed',False)); self.next_round_button.setEnabled(False)
      listening, reason=CareerService.manager_listening_window(self.state)
      self.manager_feedback.setText(reason)
      self.manager_submit.setEnabled(listening and bool(self.state.current_job_id))
      self.manager_card.setVisible(bool(self.state.current_job_id))
      if not task.get('completed',False) and self.state.day < getattr(self.state,'task_cooldown_until_day',0):
       self.task_brief.setText(f"Assignment cooldown: available in {self.state.task_cooldown_until_day-self.state.day} day(s). Advance the calendar."); self.start_game.setEnabled(False)
      self.promote.setVisible(CareerService.promotion_available(self.state))
      self._refresh_match_controls()
     else:
      self.task_title.setText("NO ACTIVE ASSIGNMENT"); cooldown=max(0,getattr(self.state,'task_cooldown_until_day',0)-self.state.day)
      self.task_brief.setText(f"No active task. {('A new assignment unlocks in '+str(cooldown)+' day(s). Advance time or check the calendar.') if cooldown else 'Secure a football role to receive practical assignments.'}")
      self.start_game.setEnabled(False); self.next_round_button.setEnabled(False); self.promote.setVisible(False)
      listening, reason=CareerService.manager_listening_window(self.state); self.manager_feedback.setText(reason); self.manager_submit.setEnabled(listening and bool(self.state.current_job_id)); self.manager_card.setVisible(bool(self.state.current_job_id))
     self._refresh_calendar()
    def _refresh_calendar(self):
     from datetime import date
     try: current=QDate.fromString(self.state.current_date,"yyyy-MM-dd"); self.calendar.setSelectedDate(current); self.calendar.setCurrentPage(current.year(),current.month())
     except Exception: pass
     fmt=QTextCharFormat(); fmt.setBackground(QColor("#765638")); fmt.setForeground(QColor("#fff0d3"))
     for fixture in getattr(self.state,"fixtures",[]):
      d=QDate.fromString(fixture.get("date",""),"yyyy-MM-dd")
      if d.isValid(): self.calendar.setDateTextFormat(d,fmt)
     if self.state.current_task is None and getattr(self.state,"task_cooldown_until_day",0)>self.state.day:
      try:
       from datetime import timedelta
       due=date.fromisoformat(self.state.current_date)+timedelta(days=self.state.task_cooldown_until_day-self.state.day)
       self.calendar.setDateTextFormat(QDate(due.year,due.month,due.day),fmt)
      except Exception: pass
     self._calendar_selected(self.calendar.selectedDate())
    def _refresh_match_controls(self):
     unlocked=self.state.current_job_title in ("Head Coach","First-Team Manager")
     self.match_title.setText(f"MATCHDAY MANAGEMENT  ·  {self.state.wins}W {self.state.draws}D {self.state.losses}L  ·  {self.state.league_points} PTS")
     self.play_match.setEnabled(unlocked)
     if not unlocked: self.match_feedback.setText("Unlock matchday management by progressing to Head Coach.")
    def _play_match(self):
     result=MatchEngine.play(self.state,self.opponent.currentText(),65,self.tactic.currentData(),True)
     self.match_feedback.setText(result["message"]); self.save_callback(self.state); self.refresh()
    def _promote(self):
     result=CareerService.promote(self.state); self.task_feedback.setText(result["message"]); self.save_callback(self.state); self.refresh()
    def _advance(self,days):
     outcomes=CareerService.advance_days(self.state,days); self.save_callback(self.state); self.refresh()
     if "call" in outcomes: self.phone_call_ready.emit()
    def _advance_day(self): self._advance(1)
