"""First dashboard screen for the project foundation."""

from PySide6.QtCore import Qt
from PySide6.QtWidgets import (
    QFrame,
    QHBoxLayout,
    QLabel,
    QPushButton,
    QSizePolicy,
    QVBoxLayout,
    QWidget,
)


class DashboardPage(QWidget):
    def __init__(self) -> None:
        super().__init__()
        outer = QVBoxLayout(self)
        outer.setContentsMargins(38, 30, 38, 30)
        outer.setSpacing(22)

        eyebrow = QLabel("YOUR CLUB. YOUR CALL.")
        eyebrow.setObjectName("eyebrow")
        title = QLabel("Overview")
        title.setObjectName("pageTitle")
        subtitle = QLabel("The foundations are in place. The football starts with your vision.")
        subtitle.setObjectName("pageSubtitle")
        outer.addWidget(eyebrow)
        outer.addWidget(title)
        outer.addWidget(subtitle)

        hero = QFrame()
        hero.setObjectName("heroCard")
        hero_layout = QHBoxLayout(hero)
        hero_layout.setContentsMargins(26, 25, 26, 25)
        hero_layout.setSpacing(24)

        hero_text = QVBoxLayout()
        tag = QLabel("FOUNDATION BUILD  ·  0.1.0")
        tag.setObjectName("heroTag")
        tag.setSizePolicy(QSizePolicy.Policy.Fixed, QSizePolicy.Policy.Fixed)
        hero_title = QLabel("Every great club\nstarts with a plan.")
        hero_title.setObjectName("heroTitle")
        hero_title.setWordWrap(True)
        hero_body = QLabel(
            "We're building an original football management experience, one system at a time. "
            "This is your command center's first version."
        )
        hero_body.setObjectName("heroBody")
        hero_body.setWordWrap(True)
        hero_body.setMaximumWidth(540)
        hero_text.addWidget(tag, 0, Qt.AlignmentFlag.AlignLeft)
        hero_text.addSpacing(8)
        hero_text.addWidget(hero_title)
        hero_text.addSpacing(3)
        hero_text.addWidget(hero_body)
        hero_text.addStretch(1)

        hero_art = QFrame()
        hero_art.setMinimumWidth(175)
        hero_art.setMaximumWidth(210)
        hero_art.setStyleSheet(
            "QFrame { background: #203346; border: 1px solid #355069; border-radius: 16px; }"
        )
        art_layout = QVBoxLayout(hero_art)
        art_layout.setAlignment(Qt.AlignmentFlag.AlignCenter)
        art_symbol = QLabel("11")
        art_symbol.setAlignment(Qt.AlignmentFlag.AlignCenter)
        art_symbol.setStyleSheet("color: #caff91; font-size: 68px; font-weight: 900;")
        art_caption = QLabel("A NEW ERA")
        art_caption.setAlignment(Qt.AlignmentFlag.AlignCenter)
        art_caption.setStyleSheet("color: #a9bac9; font-size: 10px; font-weight: 800; letter-spacing: 2px;")
        art_layout.addWidget(art_symbol)
        art_layout.addWidget(art_caption)

        hero_layout.addLayout(hero_text, 1)
        hero_layout.addWidget(hero_art)
        outer.addWidget(hero)

        metrics = QHBoxLayout()
        metrics.setSpacing(14)
        metrics.addWidget(self._metric_card("SQUAD SIZE", "—", "No players loaded yet"))
        metrics.addWidget(self._metric_card("NEXT FIXTURE", "—", "Match engine not built"))
        metrics.addWidget(self._metric_card("TRANSFER BUDGET", "—", "Club finances not configured"))
        outer.addLayout(metrics)

        lower = QHBoxLayout()
        lower.setSpacing(14)
        lower.addWidget(self._build_content_card(
            "THE ROADMAP",
            "Project foundation is ready",
            "Next, we'll design the club creation flow and decide how the world of the game is structured: leagues, clubs, players, and the starting season.",
            "01  /  NEXT MILESTONE",
        ), 3)
        lower.addWidget(self._build_content_card(
            "BUILD STATUS",
            "Core systems: not started",
            "Interface shell  ·  Ready\nProject structure  ·  Ready\nSave foundation  ·  Ready",
            "DEVELOPMENT",
        ), 2)
        outer.addLayout(lower)
        outer.addStretch(1)

    @staticmethod
    def _metric_card(label: str, value: str, hint: str) -> QFrame:
        card = QFrame()
        card.setObjectName("metricCard")
        layout = QVBoxLayout(card)
        layout.setContentsMargins(18, 16, 18, 16)
        layout.setSpacing(7)
        title = QLabel(label)
        title.setObjectName("metricLabel")
        number = QLabel(value)
        number.setObjectName("metricValue")
        note = QLabel(hint)
        note.setObjectName("metricHint")
        layout.addWidget(title)
        layout.addWidget(number)
        layout.addWidget(note)
        return card

    @staticmethod
    def _build_content_card(eyebrow: str, title: str, body: str, footer: str) -> QFrame:
        card = QFrame()
        card.setObjectName("contentCard")
        layout = QVBoxLayout(card)
        layout.setContentsMargins(19, 17, 19, 17)
        layout.setSpacing(10)
        top = QLabel(eyebrow)
        top.setObjectName("eyebrow")
        heading = QLabel(title)
        heading.setObjectName("sectionTitle")
        description = QLabel(body)
        description.setObjectName("mutedText")
        description.setWordWrap(True)
        foot = QLabel(footer)
        foot.setObjectName("metricLabel")
        layout.addWidget(top)
        layout.addWidget(heading)
        layout.addWidget(description, 1)
        layout.addSpacing(4)
        layout.addWidget(foot)
        return card
