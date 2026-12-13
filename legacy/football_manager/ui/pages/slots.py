"""Three independent career save slots."""
from PySide6.QtCore import Qt, Signal
from PySide6.QtWidgets import QWidget, QVBoxLayout, QHBoxLayout, QLabel, QPushButton, QFrame

class SlotSelectionPage(QWidget):
    load_requested = Signal(str)
    new_requested = Signal(str)

    def __init__(self, save_manager):
        super().__init__(); self.save_manager = save_manager
        outer=QVBoxLayout(self); outer.setContentsMargins(58,42,58,42); outer.setSpacing(18)
        eyebrow=QLabel("TOUCHLINE  /  CAREER MODE"); eyebrow.setObjectName("eyebrow")
        title=QLabel("Choose your story"); title.setObjectName("pageTitle")
        subtitle=QLabel("Three separate careers. Three different journeys through the football world."); subtitle.setObjectName("pageSubtitle")
        outer.addWidget(eyebrow); outer.addWidget(title); outer.addWidget(subtitle); outer.addSpacing(14)
        self.cards=QVBoxLayout(); self.cards.setSpacing(14); outer.addLayout(self.cards); outer.addStretch(1)
        self.refresh()

    def refresh(self):
        while self.cards.count():
            item=self.cards.takeAt(0); widget=item.widget()
            if widget: widget.deleteLater()
        for index in range(1,4):
            slot=f"career_{index}"; card=QFrame(); card.setObjectName("contentCard")
            row=QHBoxLayout(card); row.setContentsMargins(22,18,22,18); row.setSpacing(18)
            info=QVBoxLayout(); title=QLabel(f"CAREER SLOT  0{index}"); title.setObjectName("eyebrow")
            try:
                state=self.save_manager.load(slot)
                detail=QLabel(f"{state.manager_name}  ·  {state.manager_country}  ·  {state.current_job_title or 'Looking for a first opportunity'}")
                detail.setObjectName("sectionTitle")
                button=QPushButton("Continue career  →"); button.setObjectName("primaryButton")
                button.clicked.connect(lambda checked=False,s=slot:self.load_requested.emit(s))
            except FileNotFoundError:
                detail=QLabel("Empty slot · Start a new managerial journey")
                detail.setObjectName("mutedText")
                button=QPushButton("Start new career  →"); button.setObjectName("primaryButton")
                button.clicked.connect(lambda checked=False,s=slot:self.new_requested.emit(s))
            info.addWidget(title); info.addWidget(detail); row.addLayout(info,1); row.addWidget(button)
            self.cards.addWidget(card)
