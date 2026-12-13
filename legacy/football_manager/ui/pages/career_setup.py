"""First-time manager profile creation screen."""
from PySide6.QtCore import Qt, Signal
from PySide6.QtWidgets import QComboBox, QFrame, QHBoxLayout, QLabel, QLineEdit, QPushButton, QSpinBox, QVBoxLayout, QWidget
from football_manager.core.game_state import GameState
from football_manager.core.career import CareerService

class CareerSetupPage(QWidget):
    profile_created = Signal(object)
    def __init__(self):
        super().__init__()
        outer=QVBoxLayout(self); outer.setContentsMargins(54,38,54,38); outer.setSpacing(18)
        eyebrow=QLabel("YOUR STORY STARTS HERE"); eyebrow.setObjectName("eyebrow")
        title=QLabel("Create your manager"); title.setObjectName("pageTitle")
        subtitle=QLabel("No reputation. No contacts. Just a chance to get your foot in the door."); subtitle.setObjectName("pageSubtitle")
        outer.addWidget(eyebrow); outer.addWidget(title); outer.addWidget(subtitle)
        card=QFrame(); card.setObjectName("contentCard"); form=QVBoxLayout(card); form.setContentsMargins(28,26,28,26); form.setSpacing(13)
        intro=QLabel("MANAGER PROFILE"); intro.setObjectName("metricLabel"); form.addWidget(intro)
        form.addWidget(self._label("Full name")); self.name=QLineEdit(); self.name.setPlaceholderText("e.g. Alex Morgan"); self.name.setMinimumHeight(42); form.addWidget(self.name)
        row=QHBoxLayout(); row.setSpacing(18)
        age_col=QVBoxLayout(); age_col.addWidget(self._label("Age")); self.age=QSpinBox(); self.age.setRange(16,80); self.age.setValue(24); self.age.setMinimumHeight(42); age_col.addWidget(self.age)
        country_col=QVBoxLayout(); country_col.addWidget(self._label("Country")); self.country=QLineEdit(); self.country.setPlaceholderText("e.g. Saudi Arabia"); self.country.setMinimumHeight(42); country_col.addWidget(self.country)
        row.addLayout(age_col,1); row.addLayout(country_col,3); form.addLayout(row)
        form.addWidget(self._label("Career difficulty"))
        self.mode=QComboBox(); self.mode.setMinimumHeight(42)
        self.mode.addItem("Balanced — fair progression, meaningful setbacks", "balanced")
        self.mode.addItem("Challenging — slower growth and tougher hiring", "challenging")
        self.mode.addItem("Hardcore — extremely difficult career climb", "hardcore")
        form.addWidget(self.mode)
        note=QLabel("You begin without professional experience or coaching badges. Your chosen difficulty affects hiring chances, reputation growth, board patience, and future career pressure."); note.setObjectName("mutedText"); note.setWordWrap(True); form.addSpacing(5); form.addWidget(note)
        self.error=QLabel(""); self.error.setStyleSheet("color:#ff8b83;font-weight:600;"); form.addWidget(self.error)
        button=QPushButton("Create profile & view vacancies  →"); button.setObjectName("primaryButton"); button.setMinimumHeight(46); button.clicked.connect(self._create); form.addWidget(button)
        outer.addWidget(card); outer.addStretch(1)
    @staticmethod
    def _label(text):
        label=QLabel(text); label.setObjectName("sectionTitle"); return label
    def reset_form(self):
        self.name.clear()
        self.age.setValue(24)
        self.country.clear()
        self.mode.setCurrentIndex(0)
        self.error.clear()

    def _create(self):
        error=CareerService.validate_profile(self.name.text(), self.age.value(), self.country.text())
        if error: self.error.setText(error); return
        state=GameState(manager_name=self.name.text().strip(), manager_age=self.age.value(), manager_country=self.country.text().strip(), game_mode=self.mode.currentData())
        self.profile_created.emit(state)
