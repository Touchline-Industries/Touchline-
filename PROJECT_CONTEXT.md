# Touchline Project Context

## Concept
A football career-management game combining first-person club-office exploration with a deep football-management interface and career progression.

## Career
The player creates a character (name, age, country) and starts with accessible lower-level jobs such as kit staff, youth coach, scout, or training coach. First-team manager jobs are gated by experience and reputation. Job applications, interviews, contracts, inbox messages, calls, tasks, and a calendar form the career loop.

## Intended modes and saves
- Balanced, Challenging, and Hardcore difficulty.
- Three save slots.
- Reliable save/load with versioned save data.

## Football systems
Long-term systems include real clubs and players, squad selection, youth teams and fixtures, training, scouting, transfers, finances, tactics, match simulation, competition tables, player development, and career progression.

Youth coaches should have an actual youth squad and youth fixtures. Manager authority and board decisions should depend on context and club performance.

## Presentation
- Godot 4.5, Compatibility renderer.
- Stylized 3D.
- First-person movement around a detailed but optimized office.
- Interactable laptop, phone, calendar, and career board.
- Clean, readable Football Manager-inspired interface.
- Avoid excessive popups; use integrated panels and contextual notifications.
- Environmental polish: lighting, shadows, sound, readable typography, and coherent scale.

## Data integrity
EA SPORTS FC 26 ratings are not official Football Manager ratings. Any derived club rating must be labeled an estimate and its formula documented. Initials/placeholders are not official club crests. Never claim a club, player, league, logo, or feature is included unless the corresponding files are present.

## Legacy project
A Python/Panda3D version existed and is the legacy reference. It is kept in `legacy/` (version 0.11.3). Preserve it while migrating systems to Godot, and check claims about legacy counts or results against that source.

## Performance target
Developer machine: Intel Core i7-13620H, Intel UHD integrated graphics, 16 GB RAM, 1920x1080 60 Hz. Keep the art direction stylized and provide scalable settings. Do not require expensive rendering effects (real-time global illumination, heavy post-processing) for core gameplay; the Compatibility renderer is the baseline.

## Collaboration
The GitHub repository is the source of truth. Keep the roadmap, changelog, decisions log and GitHub issues updated. Working rules are in CONTRIBUTING.md. Never fabricate builds, tests, data counts, or release artifacts.
