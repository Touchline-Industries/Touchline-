"""Reusable placeholder page for screens not implemented yet."""

from PySide6.QtCore import Qt
from PySide6.QtWidgets import QFrame, QLabel, QVBoxLayout, QWidget


class PlaceholderPage(QWidget):
    def __init__(self, title: str, description: str, category: str) -> None:
        super().__init__()
        layout = QVBoxLayout(self)
        layout.setContentsMargins(38, 30, 38, 30)
        layout.setSpacing(16)

        eyebrow = QLabel(category)
        eyebrow.setObjectName("eyebrow")
        heading = QLabel(title)
        heading.setObjectName("pageTitle")
        subtitle = QLabel(description)
        subtitle.setObjectName("pageSubtitle")
        subtitle.setWordWrap(True)

        panel = QFrame()
        panel.setObjectName("contentCard")
        panel_layout = QVBoxLayout(panel)
        panel_layout.setContentsMargins(28, 28, 28, 28)
        panel_layout.setAlignment(Qt.AlignmentFlag.AlignCenter)
        icon = QLabel("✳")
        icon.setObjectName("placeholderIcon")
        icon.setAlignment(Qt.AlignmentFlag.AlignCenter)
        panel_title = QLabel("This workspace is ready for its first system.")
        panel_title.setObjectName("sectionTitle")
        panel_title.setAlignment(Qt.AlignmentFlag.AlignCenter)
        panel_text = QLabel("We'll build this screen together after the project foundation.")
        panel_text.setObjectName("mutedText")
        panel_text.setAlignment(Qt.AlignmentFlag.AlignCenter)
        panel_layout.addStretch(1)
        panel_layout.addWidget(icon)
        panel_layout.addSpacing(10)
        panel_layout.addWidget(panel_title)
        panel_layout.addWidget(panel_text)
        panel_layout.addStretch(1)

        layout.addWidget(eyebrow)
        layout.addWidget(heading)
        layout.addWidget(subtitle)
        layout.addSpacing(12)
        layout.addWidget(panel, 1)
