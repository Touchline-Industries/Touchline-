"""Global visual theme for the Touchline desktop interface."""

APP_STYLESHEET = """
* {
    font-family: "Segoe UI", "Arial", sans-serif;
}
QMainWindow, QWidget#root {
    background: #0b1018;
    color: #edf2f8;
}
QWidget {
    color: #edf2f8;
    font-size: 13px;
}
QFrame#sidebar {
    background: #101824;
    border-right: 1px solid #202d3b;
}
QLabel#brandMark {
    background: #b7f36b;
    color: #10180a;
    border-radius: 12px;
    font-size: 20px;
    font-weight: 900;
}
QLabel#brandName {
    color: #f3f6fb;
    font-size: 15px;
    font-weight: 800;
    letter-spacing: 1px;
}
QLabel#brandSub {
    color: #738396;
    font-size: 9px;
    font-weight: 700;
    letter-spacing: 2px;
}
QPushButton#navButton {
    background: transparent;
    color: #8e9daf;
    border: 0;
    border-radius: 9px;
    text-align: left;
    padding: 12px 14px;
    font-weight: 600;
}
QPushButton#navButton:hover {
    background: #182535;
    color: #f0f5fb;
}
QPushButton#navButton:checked {
    background: #1d2d3d;
    color: #c7ff82;
    border-left: 3px solid #b7f36b;
    padding-left: 11px;
}
QLabel#eyebrow {
    color: #a3d66d;
    font-size: 10px;
    font-weight: 800;
    letter-spacing: 2px;
}
QLabel#pageTitle {
    color: #f3f6fb;
    font-size: 30px;
    font-weight: 800;
}
QLabel#pageSubtitle {
    color: #8797a9;
    font-size: 13px;
}
QFrame#heroCard {
    background: #172535;
    border: 1px solid #27394b;
    border-radius: 18px;
}
QLabel#heroTitle {
    color: #f4f7fb;
    font-size: 25px;
    font-weight: 800;
}
QLabel#heroBody {
    color: #aab8c7;
    font-size: 13px;
}
QLabel#heroTag {
    color: #caff91;
    background: #263b2d;
    border-radius: 6px;
    padding: 6px 9px;
    font-size: 9px;
    font-weight: 800;
    letter-spacing: 1px;
}
QFrame#metricCard, QFrame#contentCard {
    background: #111b27;
    border: 1px solid #202e3d;
    border-radius: 14px;
}
QLabel#metricLabel {
    color: #8292a4;
    font-size: 10px;
    font-weight: 800;
    letter-spacing: 1px;
}
QLabel#metricValue {
    color: #f2f6fb;
    font-size: 23px;
    font-weight: 800;
}
QLabel#metricHint {
    color: #718296;
    font-size: 11px;
}
QLabel#sectionTitle {
    color: #eaf0f6;
    font-size: 15px;
    font-weight: 700;
}
QLabel#mutedText {
    color: #8494a6;
}
QLabel#placeholderIcon {
    color: #b7f36b;
    font-size: 26px;
    font-weight: 800;
}
QPushButton#primaryButton {
    background: #b7f36b;
    color: #11190b;
    border: 0;
    border-radius: 9px;
    padding: 11px 16px;
    font-weight: 800;
}
QPushButton#primaryButton:hover {
    background: #c8ff83;
}
QPushButton#primaryButton:pressed {
    background: #9ed856;
}
QFrame#sidebarFooter {
    background: #14202d;
    border: 1px solid #243345;
    border-radius: 10px;
}
QLabel#footerStatus {
    color: #c8d4df;
    font-size: 11px;
    font-weight: 700;
}
QLabel#footerSub {
    color: #738498;
    font-size: 10px;
}
QLineEdit, QSpinBox, QComboBox {
    background: #0d1621;
    border: 1px solid #2b3b4d;
    border-radius: 8px;
    padding: 9px 11px;
    color: #edf2f8;
    selection-background-color: #547a38;
}
QLineEdit:focus, QSpinBox:focus, QComboBox:focus { border: 1px solid #b7f36b; }
QPushButton:disabled { background: #263342; color: #7d8b99; border: 0; }
QScrollArea { border: 0; background: transparent; }
"""

# Office-first visual language: warm walnut, aged paper and muted brass.
APP_STYLESHEET += """
QMainWindow, QWidget#root { background: #17120f; color: #e8dcc7; }
QLabel#pageTitle { color: #eadcc2; }
QLabel#eyebrow { color: #b99a6b; }
QLabel#mutedText, QLabel#pageSubtitle { color: #a4937c; }
QFrame#contentCard { background: #282019; border: 1px solid #57432f; border-radius: 8px; }
QPushButton { background: #382b20; color: #e8dcc7; border: 1px solid #70563b; border-radius: 5px; padding: 9px 13px; }
QPushButton:hover { background: #4b3828; border-color: #b18b5c; }
QPushButton#primaryButton { background: #a47b49; color: #17120f; border: 1px solid #c39b65; border-radius: 5px; padding: 11px 16px; font-weight: 800; }
QPushButton#primaryButton:hover { background: #c29a63; }
QFrame#careerBoard { background: #493526; border: 8px solid #775638; border-radius: 5px; }
QLabel#boardEntry { color: #e5d3ad; background: #30251d; border: 1px solid #816342; padding: 12px; font-family: Georgia, serif; font-size: 14px; }
QLabel#laptopTab { color: #c9b48e; background: #222d2e; border: 1px solid #52605a; border-radius: 4px; padding: 8px 14px; font-weight: 700; }
QLineEdit, QSpinBox, QComboBox { background: #211a15; border: 1px solid #70563b; border-radius: 5px; color: #eadcc2; }
QLineEdit:focus, QSpinBox:focus, QComboBox:focus { border: 1px solid #c29a63; }
"""

# v0.6 visual pass: aged timber outside, clean high-contrast digital workspace inside.
APP_STYLESHEET += r"""
QMainWindow { background: #111512; }
QWidget { selection-background-color: #789b55; selection-color: #10150e; }
QLabel#pageTitle { color: #e9e5d8; font-size: 26px; font-weight: 800; }
QLabel#pageSubtitle { color: #9ba89e; }
QLabel#eyebrow { color: #b8d58b; }
QLabel#mutedText { color: #98a49b; }
QFrame#contentCard { background: #17211e; border: 1px solid #33443a; border-radius: 10px; }
QPushButton#primaryButton { background: #a9d46e; color: #182014; border: 0; border-radius: 7px; padding: 10px 15px; font-weight: 800; }
QPushButton#primaryButton:hover { background: #c0e98b; }
QLineEdit, QSpinBox, QComboBox { background: #121b19; border: 1px solid #394d42; color: #e4e9dc; border-radius: 7px; padding: 8px 10px; }
QLineEdit:focus, QSpinBox:focus, QComboBox:focus { border: 1px solid #a9d46e; }

/* Laptop display / Touchline OS */
QWidget#laptopPage { background: #111715; }
QFrame#laptopDisplay {
    background: #0b1118;
    border: 1px solid #41505b;
    border-radius: 17px;
}
QLabel#laptopStatusLight { color: #b6e579; font-size: 13px; }
QLabel#laptopBrand { color: #f1f5f3; font-size: 15px; font-weight: 900; letter-spacing: 2px; }
QLabel#laptopBrandSub { color: #71818c; font-size: 9px; font-weight: 800; letter-spacing: 1.5px; }
QLabel#laptopClock { color: #9dafb7; font-size: 11px; font-weight: 700; }
QFrame#laptopDivider { background: #25323d; border: 0; }
QFrame#laptopSidebar { background: #101a22; border: 1px solid #243440; border-radius: 12px; }
QLabel#laptopSectionLabel { color: #70838e; font-size: 9px; font-weight: 900; letter-spacing: 1.5px; padding: 4px 7px 8px 7px; }
QPushButton#laptopNavButton {
    background: transparent; color: #91a2aa; border: 1px solid transparent;
    border-radius: 8px; text-align: left; padding: 11px 9px; font-size: 11px; font-weight: 700;
}
QPushButton#laptopNavButton:hover { background: #1b2a32; color: #edf2ec; }
QPushButton#laptopNavButton:checked { background: #263a35; color: #c7f28e; border: 1px solid #48644a; }
QLabel#laptopProfile { color: #b1c2b5; background: #17251f; border: 1px solid #2f4739; border-radius: 8px; padding: 10px; font-size: 10px; font-weight: 800; }
QStackedWidget#laptopAppSurface { background: #111b25; border: 1px solid #253744; border-radius: 12px; }
QStackedWidget#laptopAppSurface QWidget { background: transparent; }
QStackedWidget#laptopAppSurface QLabel#pageTitle { color: #edf3f2; font-size: 24px; }
QStackedWidget#laptopAppSurface QLabel#pageSubtitle { color: #92a2ac; }
QStackedWidget#laptopAppSurface QLabel#sectionTitle { color: #dbe6e4; }
QStackedWidget#laptopAppSurface QLabel#mutedText { color: #94a4ac; }
QStackedWidget#laptopAppSurface QFrame#contentCard { background: #172531; border: 1px solid #2b404d; border-radius: 10px; }
QStackedWidget#laptopAppSurface QComboBox, QLineEdit { background: #0d1720; border: 1px solid #314653; color: #e5eeeb; border-radius: 7px; padding: 9px; }
QLabel#laptopSystemStatus { color: #647782; font-size: 9px; font-weight: 800; letter-spacing: 1px; }
QPushButton#laptopExit { background: #18242d; color: #b8c7ca; border: 1px solid #344752; border-radius: 7px; padding: 8px 12px; font-weight: 700; }
QPushButton#laptopExit:hover { background: #263945; color: #ffffff; }
QPushButton#laptopSecondary { background: #182630; color: #afc0c5; border: 1px solid #344b57; border-radius: 7px; padding: 8px 12px; font-weight: 700; }
QPushButton#laptopSecondary:hover { background: #223843; }
QPushButton#laptopAdvance { background: #b7e77e; color: #14200e; border: 0; border-radius: 7px; padding: 9px 14px; font-weight: 900; }
QPushButton#laptopAdvance:hover { background: #d0f59d; }
QCalendarWidget QWidget { background: #111b25; color: #e1e9e5; }
QCalendarWidget QToolButton { background: #1c2d37; color: #e7f0ed; border: 0; padding: 7px; }
QCalendarWidget QAbstractItemView { background: #0f1922; color: #d7e2df; selection-background-color: #638b4c; selection-color: #10170e; }
"""


# Final global readability pass: keep secondary metadata comfortably readable.
APP_STYLESHEET += r"""
QWidget { font-size: 15px; }
QLabel#pageTitle { font-size: 32px; }
QLabel#pageSubtitle { font-size: 15px; }
QLabel#eyebrow { font-size: 12px; }
QLabel#brandName { font-size: 17px; }
QLabel#brandSub { font-size: 11px; }
QLabel#metricLabel { font-size: 12px; }
QLabel#metricValue { font-size: 26px; }
QLabel#metricHint { font-size: 13px; }
QLabel#sectionTitle { font-size: 17px; }
QPushButton { font-size: 14px; }
QLineEdit, QSpinBox, QComboBox { font-size: 15px; min-height: 22px; }
QLabel#laptopBrand { font-size: 17px; }
QLabel#laptopBrandSub { font-size: 11px; }
QLabel#laptopClock { font-size: 13px; }
QLabel#laptopSectionLabel { font-size: 11px; }
QPushButton#laptopNavButton { font-size: 13px; }
QLabel#laptopProfile { font-size: 12px; }
"""


# v0.6.15: restrained premium desktop UI. Higher contrast without the
# eye-searing neon palette; typography and controls share one spacing system.
APP_STYLESHEET += """
QWidget { font-size: 15px; color: #e8e9e5; }
QFrame#laptopDisplay { background: #111817; border: 1px solid #34413c; border-radius: 15px; }
QFrame#laptopSidebar { background: #17211e; border: 1px solid #2b3933; border-radius: 11px; }
QFrame#laptopAppSurface { background: #1a2421; border: 1px solid #303e38; border-radius: 12px; }
QLabel#laptopBrand { color: #e6e7df; font-size: 18px; font-weight: 800; letter-spacing: 2px; }
QLabel#laptopBrandSub, QLabel#laptopSectionLabel, QLabel#laptopSystemStatus { color: #9ba99e; font-size: 12px; font-weight: 700; letter-spacing: 1px; }
QLabel#laptopClock { color: #c5cbbb; font-size: 14px; font-weight: 600; }
QPushButton#laptopNavButton { text-align: left; padding: 14px 15px; border: 0; border-radius: 8px; background: transparent; color: #b4c0b7; font-size: 15px; font-weight: 600; }
QPushButton#laptopNavButton:hover { background: #26332e; color: #f0f0e8; }
QPushButton#laptopNavButton:checked { background: #34443b; color: #e4d6ad; border-left: 3px solid #b49a66; padding-left: 12px; }
QLabel#pageTitle { font-size: 32px; color: #ece8dc; font-weight: 750; }
QLabel#pageSubtitle { font-size: 16px; color: #aeb9ae; }
QLabel#sectionTitle { font-size: 19px; color: #e8e8df; font-weight: 700; }
QLabel#mutedText { color: #b2bcb2; font-size: 14px; }
QFrame#contentCard, QFrame#taskGameCard { background: #202b26; border: 1px solid #39483f; border-radius: 12px; }
QLabel#taskEyebrow { color: #c4ad78; font-size: 13px; font-weight: 800; letter-spacing: 1.5px; }
QLabel#taskPrompt { color: #e5e8df; font-size: 20px; font-weight: 650; }
QLabel#typingTarget { background: #141d19; color: #e2d6b8; border: 1px solid #53604f; border-radius: 9px; padding: 17px; font-size: 23px; font-weight: 700; letter-spacing: 1px; }
QLineEdit#typingInput { background: #0e1512; border: 2px solid #65745f; border-radius: 9px; padding: 15px 17px; color: #f3f2e9; font-size: 21px; selection-background-color: #65745f; }
QLineEdit#typingInput:focus { border-color: #c2a66e; }
QLabel#taskTimer { color: #d2bc88; font-size: 16px; font-weight: 800; }
QPushButton#primaryButton { background: #b69b67; color: #151914; border: 0; border-radius: 8px; padding: 14px 19px; font-size: 15px; font-weight: 800; }
QPushButton#primaryButton:hover { background: #c8b17f; }
QPushButton#secondaryButton { background: #2b3932; color: #e5e5da; border: 1px solid #566656; border-radius: 8px; padding: 13px 17px; font-size: 15px; font-weight: 700; }
QPushButton#secondaryButton:hover { background: #394a40; border-color: #b69b67; }
QLineEdit, QSpinBox, QComboBox { min-height: 25px; padding: 10px 13px; font-size: 15px; }
QCalendarWidget QWidget { background: #1a2420; color: #e6e8df; font-size: 14px; }
QPushButton#laptopExit, QPushButton#laptopSecondary { padding: 10px 14px; font-size: 13px; }
"""


# v0.8.1 — coherent football-management desktop inspired by the clarity of
# professional management sims: deep navy, pitch green, restrained accent colour.
APP_STYLESHEET += r"""
QWidget#laptopPage { background: #0b1119; }
QFrame#laptopDisplay { background: #0d151f; border: 1px solid #263746; border-radius: 13px; }
QFrame#laptopSidebar { background: #101b27; border: 1px solid #263848; border-radius: 9px; }
QPushButton#laptopNavButton { color: #a9b8c6; font-size: 13px; padding: 13px 12px; border-radius: 5px; text-align: left; }
QPushButton#laptopNavButton:hover { background: #1a2b38; color: #f4f7f8; }
QPushButton#laptopNavButton:checked { background: #203d35; color: #b9e6a0; border-left: 3px solid #65b47a; padding-left: 9px; }
QStackedWidget#laptopAppSurface { background: #111d29; border: 1px solid #293b4b; border-radius: 8px; }
QStackedWidget#laptopAppSurface QLabel#pageTitle { font-size: 28px; color: #f0f4f5; }
QStackedWidget#laptopAppSurface QLabel#pageSubtitle { font-size: 14px; color: #a2b0bc; }
QStackedWidget#laptopAppSurface QLineEdit, QComboBox, QTextEdit { background: #0d1721; border: 1px solid #344a5c; color: #edf3f5; border-radius: 5px; padding: 10px; font-size: 14px; }
QStackedWidget#laptopAppSurface QLineEdit:focus, QComboBox:focus { border: 1px solid #72bd88; }
QStackedWidget#laptopAppSurface QFrame#contentCard, QFrame#taskGameCard { background: #172635; border: 1px solid #304658; border-radius: 7px; }
QPushButton#primaryButton { background: #6dbb83; color: #07140d; border: 0; border-radius: 5px; padding: 11px 17px; font-size: 14px; font-weight: 800; }
QPushButton#primaryButton:hover { background: #85d49a; }
QPushButton#secondaryButton { background: #203747; color: #e2edf1; border: 1px solid #3d596b; border-radius: 5px; padding: 10px 15px; }
QLabel#fmEyebrow { color: #86c99a; font-size: 12px; font-weight: 800; letter-spacing: 1.5px; }
QLabel#fmClubTitle { color: #f4f6f4; font-size: 31px; font-weight: 800; }
QLabel#fmMeta { color: #a8b8c3; font-size: 14px; }
QFrame#fmHero { background: #1b3040; border: 1px solid #385366; border-radius: 8px; }
QLabel#fmCrest { background: #e7eee8; color: #163324; border: 3px solid #8fb89a; border-radius: 43px; font-size: 22px; font-weight: 900; }
QFrame#fmMetric { background: #172633; border: 1px solid #304656; border-radius: 6px; }
QLabel#fmMetricLabel { color: #9cafba; font-size: 11px; font-weight: 800; letter-spacing: 1px; }
QLabel#fmMetricValue { color: #f1f5f2; font-size: 22px; font-weight: 800; }
QFrame#fmPanel { background: #15232f; border: 1px solid #2c4151; border-radius: 7px; }
QLabel#fmPanelTitle { color: #e6efeb; font-size: 15px; font-weight: 800; }
QLabel#fmBody { color: #b4c1c8; font-size: 14px; }
QLabel#laptopSystemStatus { color: #82969f; font-size: 11px; }
QPushButton#laptopExit, QPushButton#laptopSecondary { font-size: 13px; padding: 9px 13px; }
"""
