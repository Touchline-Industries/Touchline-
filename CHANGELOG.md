# Changelog

## Unreleased

## 0.21.0 (BUILD 12) — 2026-12-29
- Added: unified Touchline visual design system (`scripts/ui/ui_theme.gd`) with dark stadium-obsidian palette, floodlight-emerald and gold accents, safe font fallbacks, reusable pills, placeholder-initial crests, KPI cards, and subtle hover/fade transitions.
- Changed: redesigned Main Menu and Career hub (`scripts/laptop_ui.gd`) with cinematic hero banner, horizontal underline navigation tabs, club identity header, KPI cards, and restyled squad/league/academy/scouting/inbox/job views.
- Changed: redesigned Team Lineup (`scripts/lineup.gd`, `scripts/ui/pitch_lineup_view.gd`) with a custom-drawn vertical football pitch and formation-positioned player cards displaying shirt number, position, surname, EA FC OVR, and role/RL.
- Added: dark Post-Match Analytics Dashboard (`scripts/ui/post_match_dashboard.gd`) showing scoreline centerpiece, comparative team stat bars (possession, shots, shots on target, passes, pass accuracy, tackles, fouls, corners, cards), and match events timeline; wired into both Exhibition and Career engine matches.
- Added: isolated **temporary Exhibition Match Mode** (`scripts/exhibition.gd`, `scripts/ui/exhibition_screen.gd`) reading all 454 real EA FC 26 clubs and squads, with featured major-club quick picks, formation/tactics controls, editable deterministic simulation seed, rematch loop, and zero Career save impact.
- Added: `tests/test_exhibition.gd` headless regression tests for Exhibition club lookup, deterministic match building, stats finalization, save isolation, and `UITheme` helpers.
- Added: offline StatsBomb Open Data importer with per-match metrics and per-90 reference distributions.
- Added: calibration methodology, source attribution and event-data limitations documentation.
- Added: automated tests for event counting, pass completion, per-90 aggregation and approximate possession timing.


## 0.20.5.11
- Changed: Youth Coach and Scout U18 fixtures now run through the deterministic match engine.
- Added: youth-specific player profiles derived from ability, position and fitness, plus youth benches.
- Added: Academy style and mentality influence on youth match tactics.
- Changed: Academy standings, appearances, goals, fitness, injuries and reports update from completed engine results.
- Added: actual engine goal scorers are recorded in Academy reports and live commentary.
- Added: deterministic headless resolution for skipped youth fixtures.
- Improved: small senior squads receive reserve bench profiles when roster data is incomplete.

## 0.20.5.10
- Added: five-substitution match command with bench profiles and slot-preserving replacements.
- Added: match-view substitution selectors and substitution count.
- Added: penalty-area detection, penalty spot staging, goalkeeper positioning and seeded penalty outcomes.
- Improved: composure now influences open-play finishing and penalty conversion.
- Improved: restart staging positions the taker at the ball and keeps players outside the penalty area/arc for spot kicks.

## 0.20.5.9
- Added: snapshot-driven 2D match renderer with live players and ball.
- Added: match clock, score, commentary, possession and shot statistics.
- Added: live tempo, passing-style and pressing commands.
- Changed: first-team user fixtures for Kit Staff and Manager careers use the deterministic engine.
- Changed: league standings and rewards use the engine's completed score; skipped fixtures resolve deterministically.
