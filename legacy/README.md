# Touchline 0.8.9 — Complete youth academy release

Touchline is an office-first football career simulation. You begin with no status in the football industry and work your way through club operations, scouting, coaching and eventually senior management.

## Complete youth academy loop (v0.8.9)

The youth update is a connected management system rather than a single screen. Academy staff can: 

- Manage an 18-player academy squad, inspect player profiles and individual attributes, and track current ability, estimated potential, morale, fitness, injuries and form.
- Set team training focus and intensity, assign individual development plans, manage workload and recovery, and grow players through persistent development traits.
- Scout local, national and international regions, commission reports, compare fictional prospects, invite them to trials and register successful candidates up to the 24-player cap.
- Prepare a youth starting XI, choose formation, mentality and playing style, and compete in a 14-round, eight-team U18 league whose fixtures run on the main career calendar.
- Review youth match reports, events, team statistics, player ratings, appearances, goals, assists, minutes and form. League tables and season history persist.
- Build pathways into senior training, loans, academy contracts and promotion recommendations, with player career histories recording major decisions.

The academy, scouting, match and pathway systems share the same save and calendar. Existing saves migrate with safe defaults; new youth data does not overwrite an existing career. Generated academy and scouting prospects are fictional gameplay data, not licensed real-world player records.

## v0.8.8 — Youth team tactics and match preparation

Academy coaches can now set their own youth-team formation, mentality and playing style from the Starting XI screen. These are not cosmetic settings: they influence possession, attacking volume and chance quality in the youth match engine, and the chosen instructions are saved in each match report. The defaults are 4-3-3, Balanced mentality and Balanced style, so existing careers continue without setup.

## v0.8.9 — Youth scouting and player histories

The academy now has an external recruitment loop. Academy staff can commission regional scouting reports, review estimates and invite selected prospects to trial.

- **Local network:** £450 and four calendar days.
- **National network:** £750 and six calendar days.
- **International network:** £1,150 and eight calendar days.
- Each report identifies three fictional prospects. Reports include current ability, a potential estimate range, scout confidence, preferred foot, origin and position.
- Potential remains an estimate until the player completes a trial assessment. Successful trials reveal a measured in-game potential and may add the player to the academy.
- Trials cost £350 and resolve after three calendar days. The academy registration limit is 24 players; two scouting assignments may be active at once, with a three-day commissioning cooldown.
- Up to eight completed reports are retained in the scouting archive. Prospects can be passed over or invited to trial.
- Added per-player career timelines recording academy intake, training, youth matches, scouting recruitment, pathways, first-team training decisions, loans, contracts and promotion decisions.
- Development now accounts for persistent work rate, professionalism, coachability and injury-proneness traits as well as age, determination, workload and the ability/potential gap.
- Scouting assignments and trial decisions use the shared career calendar and inbox. Scouting and Player History have dedicated routes in the Panda3D laptop interface.
- Player History and Academy roster views support all 24 registered academy places.
- Loan returns, completion of first-team training blocks and contract endings caused by academy budget shortfalls are recorded in the player's history.
- Migrated saves to schema 11. Existing schemas 1–10 retain their career data and receive safe defaults for scouting and player history.

**Data note:** scouting candidates are fictional generated simulation prospects. Regional labels describe the in-game scouting network, not verified real-world player identities or real scouting reports. No licensed youth database is bundled.

## Management interface

- The actual Panda3D laptop interface uses a club masthead, grouped Club / Squad / Matches / Career navigation, a focused page title and a wide central work area.
- The visual system uses deep navy and slate surfaces, pitch-green action states, restrained neutral accents and larger readable type.

## v0.8.6 — Streamlined management interface
The actual Panda3D laptop uses a persistent club header, grouped Club / Squad / Matches / Career navigation and a clear central workspace. The visual language is deliberately restrained: dark navy, slate surfaces, pitch-green highlights and readable type. Existing career and football systems were preserved.

## 0.6.14 final graphics update

- Rebuilt the right-wall bookcase as an assembled piece of furniture with a back, end panels and horizontal shelves; each book is positioned from its own height so its base sits on the shelf surface.
- Wall trophy display now has wall contact and support brackets; trophies and medals sit on the shelf rather than hovering.
- Moved both wall sconces onto their respective side walls and gave each a correctly positioned warm practical light.
- Rebalanced lighting around restrained neutral ambient bounce, warm desk practical, cool window fill, wall sconces and a lower-power overhead bounce. Geometry now relies on its face normals and the lighting rig instead of baked dark face tints.
- Re-authored the floor tile with narrow, staggered boards and mapped one complete room-sized tile across the floor to prevent oversized slabs or repeated banding.
- Increased game-wide label/button typography and font raster resolution. Manager name and country entry fields now use left-aligned text with a visible inset.
- Reworked the new-career screen with a wider form column, clearer label/field grouping, larger text and more generous spacing.

## 0.6.13 graphics and UI update

- Replaced the original low-detail textures with a seamless 1024px office material set and face-size-aware UV mapping.
- Added mipmapped / anisotropic texture filtering, differentiated wood / metal / fabric material response, 2048px shadow maps with fallback, warmer local desk lighting, cool window fill and conservative 2× MSAA.
- Enlarged UI text and font raster quality. The career selection screen now uses three larger save cards; manager creation uses a split narrative/profile form with larger entry fields.
- To regenerate materials during development, run `python tools/generate_textures.py` from the project folder (Pillow and NumPy are build-time tools only; neither is required by the shipped game).

## 0.6.12 hotfix

- Fixed the missing `Touchline3D._collision_setup` method that caused the reported AttributeError.
- Added centralised room and furniture collision geometry with regression tests.

## 0.6.11 improvements

- Added a career calendar that is now the simulation clock: advancing dates automatically processes scheduled club fixtures, delayed recruitment responses, fatigue recovery and assignment availability. Calendar dates can be selected and simulated forward in chunks.
- Replaced manually triggered future matches with automatic fixture-day simulation. Results are stored against their scheduled fixtures and shown on the calendar / matchday workspace. Senior managers can save a preferred tactic which the calendar uses for match simulation.
- Added an upper-left office stats panel for reputation, popularity, morale and fitness, plus manager role, club and current date.
- Added persistent `logs\game.log`, startup exception reporting and a guarded update loop that shows a recoverable error panel rather than silently exiting on Python runtime errors.
- Windows now uses native WAV playback directly and avoids loading the OpenAL plugin during startup; non-Windows platforms retain Panda3D/OpenAL. This isolates audio-device failures from the main game process.
- Disabled multisample framebuffer requirements and reduced the real-time shadow map to 1024px with a no-shadow fallback if the graphics driver rejects allocation. Improved material highlights without adding expensive post-processing.


- Reworked the laptop workspace with a softer warm-charcoal palette, muted sage and brass accents, more readable type and a cleaner top bar / sidebar / work-area hierarchy.
- Replaced the normal setup script with the same direct virtual-environment and pip flow used by the previously working developer setup. It no longer overrides Windows TEMP/TMP paths. Setup diagnostics are written to `logs\setup.log`.
- Corrected Panda3D audio initialization to call `ShowBase.enableSoundEffects()` before loading WAVs, and added explicit backend / asset diagnostics.
- Reworked first-person motion with frame-rate independent acceleration, weighted deceleration, small gait bob, idle breathing, strafing lean, turn inertia and footstep timing based on actual distance travelled.
- Increased UI scale on normal widescreen displays and improved layout scaling for narrower aspect ratios.
- Switched the UI to Segoe UI on Windows (with safe font fallback) and increased text sizes for legibility.
- Removed the repeated cross-room floor trim that was making the walking surface look like horizontal bars. Wall skirting now runs only around the room perimeter.
- Replaced the floor material with a quiet low-contrast wood grain that doesn't read as raised slats.
- Improved scene brightness, shadow-map resolution, ambient fill and warm/cool lighting balance.
- Moved the laptop interaction camera farther back so the full lid, display and keyboard deck fit inside the view.
- Improved return-from-interaction collision recovery and added an audio test chime on the menu (`V`).
- Activates Panda3D's OpenAL SFX manager using the supported ShowBase API. If OpenAL cannot create a manager, Windows falls back to native WAV playback for effects and phone calls; the menu reports the selected audio mode.

## Windows installation (portable folder)

1. Extract the complete ZIP into a writable folder, preferably `C:\Games\Touchline` or a folder under your user profile. Do not extract it into `Program Files`.
2. Run **`setup.bat`**. It uses the same direct `python -m venv` and `pip install` sequence as the developer setup that was confirmed to work.
3. It installs Panda3D from `requirements.txt` and verifies the engine import.
4. Run **`run.bat`** whenever you want to play.

The normal installer uses Windows' standard Python and pip temporary-file handling; it does not override TEMP/TMP. Setup output is captured in `logs\setup.log`. It can be rerun to repair the runtime. The first install needs Python 3.11+ and an internet connection to download Panda3D. It does not require administrator rights.

If setup fails, send `logs\setup.log`. If the game closes or crashes, send `logs\game.log` and `logs\game-console.log`; both are kept beside the game where possible.

### Developer install

To create a development environment directly in the extracted project folder instead of installing to the default Windows app location, run `setup_developer.bat`, then `run.bat`.

The developer setup additionally installs PyInstaller from `build_requirements.txt` for building a Windows distribution. The normal game installation does not install that extra tool.

## 3D office and controls

- Panda3D engine with real perspective camera, procedural meshes, UV-mapped textures and scene lighting.
- First-person movement: click to capture mouse, WASD / arrows to walk, Shift to sprint, mouse to look, E to interact, Escape to release mouse. Motion has weighty acceleration / deceleration, gentle gait bob, idle breathing and subtle lean.
- The laptop opens a modern Touchline OS; the phone handles email sending and incoming calls; the physical board stores career history.
- The room uses dark timber, aged plaster, rainy window light, warm desk lamps, subtle dust and lightweight contact shadows.
- Original audio: footsteps, rain ambience, UI clicks, wood interaction creaks, a notification chime and phone ringing. Press `V` at the career-slot screen to test the sound output. The menu reports whether Panda3D audio or the Windows compatibility fallback is active; the console also reports the number of loaded sound assets.

## Core career loop retained

- Three independent career slots and three difficulty modes.
- Manager profile, delayed job application responses and physical phone interactions.
- Reputation, experience, contacts, qualifications, morale, promotions and a persistent career history board.
- Role-specific assignments with decision mini-games, cooldowns and automatic day advancement on completion.
- Inbox, football news, calendar, fixtures, matchday decisions and a lightweight match simulator.

## Development checks

Run from the project folder:

```bat
.venv\Scripts\python.exe -m unittest discover -s tests -v
.venv\Scripts\python.exe -m compileall -q main.py football_manager tests tools
```

## Honest scope notes

- The office is a real Panda3D 3D environment. The controller uses lightweight custom swept collision rather than a full rigid-body solver.
- The laptop interface is a 2D desktop UI opened when interacting with the physical 3D laptop; it is not yet a live off-screen-rendered texture mapped to the laptop screen.
- The soundscape is original local WAV audio. Windows uses the built-in WinMM/WAV playback path to avoid OpenAL initialization crashes; other platforms use Panda3D/OpenAL. Playback still requires a working audio output device.
- The game world, vacancies, generated headlines and match results are simulated data. The current match schedule is a compact prototype schedule using the real clubs already present in the project, not yet a complete verified league database.
- Automated tests and Python compilation run in the build environment, but the Panda3D graphical window and Windows installer were not launched in this environment. Test the actual installer and 3D window on Windows; if an error appears, send the screenshot / traceback so it can be fixed precisely.


### v0.6.15 update
This release introduces timed role-specific typing challenges and a manager-contact proposal feature that only opens after the club has a poor recent run. The deeper tactics engine, match simulation model and editable team-sheet system are intentionally split into the next release.


## v0.8.0 — Football systems foundation

- Added a persistent squad register and editable matchday team sheet with eight formations, XI validation, seven-player bench, availability checks, auto-selection, captain / set-piece defaults and formation familiarity.
- Added a tactical instruction model covering mentality, build-up, passing directness, tempo, attacking width, creative freedom, pressing block/intensity, defensive line, transitions, marking, offside trap, time management, focus and set-piece risk.
- Tactical effects are calculated together, including risk / fatigue costs and opposition-style matchup modifiers.
- Replaced the simple score-only match outcome with a 90-minute phase-based event simulation. Reports include possession, expected goals, shots, passing accuracy, tackles, interceptions, cards, commentary events, player ratings, automatic substitutions and injury knocks.
- Calendar-driven fixtures use the same team sheet and tactical plan, and store their detailed match report in the fixture record.
- Added laptop workspaces for Team Sheet, Tactics and Match Centre. Legacy saves migrate to schema 7 and receive a provisional squad register when first entering the football systems.
- Staff team-sheet recommendations now retain the proposed XI, bench and captain when the selected formation matches the saved team sheet.

### Important roster-data note

The v0.8.0 build does not contain a verified, licensed real-player roster database. If a save has no squad data, it creates clearly labelled editable `Squad Player 01` placeholders with provisional attributes so the tactical and match systems can be tested. These are not presented as real footballers. A verified club-by-club roster import is a separate data milestone.

### v0.8.0 scope

This is the first integrated foundation for the three systems, not the final depth pass. The next update can expand player roles / individual instructions, opposition manager AI and scouting, detailed substitution controls, league-wide simulation and more comprehensive player development / injury models.


## v0.8.1 — Football management interface refresh

- Rebuilt the laptop navigation around a clear football-management hierarchy: Overview, Squad & Team, Tactics, Fixtures, Match Centre, Recruitment, Inbox, Football News and Assignments.
- Added a club overview dashboard with club identity, role/season/date, points, recent form, next fixture, recent results and current headlines.
- Reworked the digital workspace into a deep navy / pitch-green management interface with stronger contrast, more readable typography, cleaner navigation states and consistent panel styling.
- Increased sidebar width and navigation text size to avoid cramped or truncated labels.
- Kept the 3D office, career loop, calendar, team-sheet, tactical and match simulation systems intact.

This is the first UI mini-release. Youth academy systems and the Windows executable / branded launcher are separate planned releases, not included in v0.8.1.

## Youth academy (v0.8.2)

A Youth Coach, Lead Youth Coach or Academy Manager receives an 18-player U18 academy squad. Open the **Academy** section from the laptop to inspect prospects, view their current ability and potential, set an individual development plan, and select the team's training focus and intensity.

- Team focus: technical, tactical, physical, finishing, defending or goalkeeping.
- Intensity: light, balanced or intense. More intense sessions create greater workload and carry a higher injury risk.
- Individual plans: a player can follow a development focus separate from the team focus.
- Training is subject to a two-day cooldown. Running a session advances the career calendar by one day; normal calendar events and senior fixtures continue to process.
- Players recover fitness over time. Injury knocks count down with the career calendar.
- Eligible players aged 16 or older with an overall rating of at least 50 can be recommended to the senior staff. A decision arrives after two calendar days. Approval adds the player to the saved senior squad; rejection keeps the player in the academy.

The roster uses generic, clearly-labelled `Academy Prospect` placeholders until a verified roster database is bundled. Youth fixtures and youth match simulation were added in v0.8.3; see the Youth competition section below.

## Youth competition (v0.8.3)

Youth Coach careers now enter a separate eight-team provisional U18 league. The season uses a 14-round home-and-away double round-robin: four fixtures are played on each matchday, for 56 league fixtures in total. The user's academy has one match each round; the other three games are simulated to maintain a complete league table.

Open **Academy** on the laptop and select **Youth Fixtures** to view the league table, next fixture and latest result. **Edit Starting XI** opens the youth team sheet. The game selects a balanced eleven by default; coaches can swap fit players, but an XI must retain a goalkeeper. If a selected player becomes injured before matchday, the match engine fills that vacant place with the best available fit prospect. If fewer than eleven fit players exist, the fixture is postponed rather than simulated with an incomplete team.

Youth matches are processed automatically when the main career calendar reaches the scheduled date. Each user's youth fixture records possession, shots, expected goals, match events and individual player ratings. Youth players accumulate appearances, starts, goals, assists, minutes, average rating, form, fitness, morale and development experience. Match performance now contributes to the senior staff's promotion decision alongside ability, potential and the manager's career standing.

The final league table remains visible after the 14 rounds are complete. The coach can explicitly start the next youth league cycle; it is not silently reset. Youth fixtures, standings, line-up choices and match history are stored in save schema 9. Saves from schema 1–8 migrate with the new youth competition fields initialized safely.

**Youth data note:** the seven opposing academies are provisional competition clubs with simulated strength values. The project still does not ship a verified/licensed real-world youth league or player database.


## v0.8.4 — Academy-to-senior pathways

This update connects the youth academy to the senior club's football operations. Open **Academy → Player Pathways** to select a prospect and manage their longer-term development route.

- **Development pathways:** Academy graduate, First-team bridge, Loan development and Specialist development. Each has a target and a progress stage that updates with ability, senior exposure and loan performance.
- **First-team training invitations:** academy staff can request a five-day first-team training block for an eligible prospect aged 16+ and overall 45+. Senior staff respond after two calendar days. Accepted invitations provide a short development / workload block and a 21-day request cooldown. A player cannot be on loan and in a first-team training block at the same time.
- **Loan opportunities:** eligible prospects aged 16+ and overall 43+ can be offered four-, six- or eight-week simulated loans. A provisional destination responds after three days. Active loans generate weekly selection / performance reports, appearances, minutes, goals, assists, average rating, fitness and development changes. Players return to the academy at the end of the agreed spell. Loan destinations are provisional simulation clubs, not a verified real-world loan market.
- **Youth contracts:** eligible prospects can receive scholarship or youth-professional offers for 90, 180 or 365 days. Player decisions arrive after three days. Offers include a signing cost and weekly wage; the academy budget is reserved only when a contract is accepted, and wages are charged seven days after the previous payment. Expired or unaffordable contracts are marked accordingly.
- **Senior promotion continuity:** approved promotions transition an active academy contract to senior status so academy payroll stops. Existing promotion recommendations remain based on readiness, career standing and youth-match performance.
- **Calendar and inbox:** pending training, loan and contract decisions appear on the shared career calendar. Weekly loan reports, decisions and loan-return dates are recorded in the inbox and event history.
- **Save schema 10:** pathway plans, offers, loan spells, training invitations, contracts and history are persisted. Saves from schemas 1–9 migrate with empty pathway records and safe defaults.

**Data limitation:** academy prospects and loan destinations are still generic, provisional simulation data. The release does not claim to contain verified real-world youth players, club academies or an authentic transfer / loan database.


## Version 0.9.0 — Premier League database mini-update
- Added 20 Premier League clubs and 540 men's player records from the user-supplied EA SPORTS FC 26 dataset.
- Added player positions, age, nationality, preferred foot, alternative positions, source OVR and detailed attributes.
- Added Touchline club-strength estimates based on each club's top 18 source OVRs.
- Premier League squads now load automatically when the current club matches a club in this dataset. Legacy generic placeholder squads are replaced on first load for those clubs. User-edited/non-placeholder squads are preserved.
- Other leagues remain on the existing placeholder system until their individual mini-updates are added.
- Official club badge images and potential ability were not present in the supplied data and have not been fabricated.


## Version 0.9.1 — La Liga database mini-update
Adds 20 La Liga clubs and 500 player records from the user-provided EA SPORTS FC 26 men’s CSV, alongside the existing Premier League data. Player OVRs are carried across as Touchline starting ratings; club ratings are the rounded average of each club’s top 18 listed players. This is a dated EA FC 26 snapshot, not official Football Manager data or a verified live 2026/27 squad list.

### League database mini-updates
The bundled player database currently includes the Premier League, La Liga and Serie A, sourced from the user-provided EA SPORTS FC 26 men's ratings CSV. Individual player OVR values are carried over as Touchline starting estimates; club strength is calculated from the top 18 listed players. These are not official Football Manager ratings and the source is not a live 2026/27 roster verification. Official club crests and potential ability are not included in the source.

### League database coverage
Touchline currently bundles Premier League, La Liga, Serie A, Bundesliga, Ligue 1, Eredivisie Liga Portugal and Trendyol Süper Lig and ROSHN Saudi League MLS and EFL Championship player datasets sourced from the user-provided EA SPORTS FC 26 men's ratings export. Player ability starts from EA FC 26 OVR; club strength is the rounded average of the top 18 player OVRs. These are Touchline estimates, not official Football Manager ratings or a live 2026/27 roster. Official crests and player potential are not present in the supplied source.


### Bundled real-player league data

Touchline currently includes EA SPORTS FC 26 snapshot player databases for the Premier League, La Liga, Serie A, Bundesliga, Ligue 1, Eredivisie Liga Portugal and Trendyol Süper Lig, ROSHN Saudi League MLS and EFL Championship. Player starting ability uses the source EA FC 26 overall rating; club strength is the rounded average of each club’s top 18 source ratings. These are not official Football Manager ratings or verified live 2026/27 squads. Official club crests and player potential are not included in the supplied source.


### League database coverage

- EFL League One: 24 clubs and 650 players (EA SPORTS FC 26 snapshot; club strength is the rounded mean of each club's top 18 player OVRs).
- EFL League Two: 24 clubs and 605 players (EA SPORTS FC 26 snapshot; club strength is the rounded mean of each club's top 18 player OVRs).
- 2. Bundesliga: 18 clubs and 508 players (EA SPORTS FC 26 snapshot; club strength is the rounded mean of each club's top 18 player OVRs).
- German 3. Liga: 20 clubs and 523 players (EA SPORTS FC 26 snapshot; club strength is the rounded mean of each club's top 18 player OVRs).

- French Ligue 2: 18 clubs and 438 players (EA SPORTS FC 26 snapshot; club strength is the rounded mean of each club's top 18 player OVRs).


### League database update — 0.10.7
- Spanish LaLiga Hypermotion: 22 clubs and 462 players from the EA SPORTS FC 26 snapshot. Club ratings are estimates from the top 18 player OVRs, not official Football Manager ratings.


### League database update — 0.10.8
- Italian Serie B: 20 clubs and 428 players from the EA SPORTS FC 26 snapshot. Club ratings are estimates from the top 18 player OVRs, not official Football Manager ratings.


### League database update — 0.10.9
- Scottish Premiership: 12 clubs and 309 players from the EA SPORTS FC 26 snapshot. Club ratings are estimates from the top 18 player OVRs, not official Football Manager ratings.


### League database update — 0.11.0

Added Poland’s Ekstraklasa: 18 clubs and 459 player records from the supplied EA SPORTS FC 26 ratings export. Club ratings are estimated from the mean OVR of each club’s top 18 players; these are not official Football Manager ratings.

### Chinese Super League database (0.11.1)
Includes 16 clubs and 444 player records from the EA SPORTS FC 26 ratings snapshot. Club ratings are calculated from each club's top 18 player overall ratings and are estimates, not official Football Manager ratings. Official club badge images are not present in the source dataset.

### K League 1 database (0.11.2)
Includes 12 South Korean clubs and 416 player records from the supplied EA SPORTS FC 26 ratings snapshot. Club ratings are calculated from each club's top 18 player overall ratings and are estimates, not official Football Manager ratings. Official club badge images are not present in the source dataset.


### Swiss Super League database (0.11.3)
Includes all 12 Swiss Super League clubs and 321 player records from the supplied EA SPORTS FC 26 ratings snapshot (listed as “Brack Super League” in the source CSV). Club ratings use the rounded mean of each club’s top 18 player OVRs; they are estimates, not official Football Manager ratings. Official crest images are not included.
