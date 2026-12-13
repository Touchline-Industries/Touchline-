## 0.11.3 — Swiss Super League mini-update 24

- Added all 12 Swiss Super League clubs and 321 player records from the supplied EA SPORTS FC 26 men ratings export (source league label: Brack Super League).
- Integrated Swiss clubs into shared league loading, club lookup, and real-player squad loading.
- Added source documentation and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 player OVRs; these are not official Football Manager ratings.
- Club badges remain initials because official crest images are not included in the source dataset.

## 0.11.0 — Polish Ekstraklasa mini-update 21

- Added 18 Ekstraklasa clubs and 459 real player records from the supplied EA SPORTS FC 26 dataset.
- Added club ratings based on each club’s top 18 player OVRs, squad loading, and shared club lookup integration.
- Club badges use initials because official crest images are not included in the source dataset.

# Changelog

## 0.10.9 — Scottish Premiership mini-update 20
- Added all 12 Scottish Premiership clubs and 309 player records from the supplied EA SPORTS FC 26 ratings export.
- Integrated Scottish clubs into shared lookup and real-player squad loading, including common club-name aliases.
- Added source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.8 — Italian Serie B mini-update 19
- Added all 20 Serie B clubs and 428 player records from the supplied EA SPORTS FC 26 ratings export.
- Integrated clubs into shared lookup and real-player squad loading, with common Italian club-name aliases.
- Added source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.7 — Spanish LaLiga Hypermotion mini-update 18
- Added all 22 LaLiga Hypermotion clubs and 462 player records from the supplied EA SPORTS FC 26 ratings export.
- Integrated clubs into shared lookup and real-player squad loading, with common Spanish club-name aliases.
- Added source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.6 — Belgian Pro League mini-update 17
- Added all 16 Belgian Pro League clubs and 427 player records from the supplied EA SPORTS FC 26 men dataset.
- Integrated the league into shared club lookup and real-player squad loading.
- Added source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.5 — French Ligue 2 mini-update 16
- Added all 18 Ligue 2 clubs and 438 player records from the supplied EA SPORTS FC 26 men dataset.
- Integrated Ligue 2 clubs into shared club lookup and real-player squad loading.
- Added source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.4 — German 3. Liga mini-update 15
- Added all 20 clubs and 523 player records from the supplied EA SPORTS FC 26 men dataset.
- Integrated 3. Liga clubs into shared club lookup and real-player squad loading.
- Added German club-name aliases, source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.3 — 2. Bundesliga mini-update 14
- Added all 18 clubs and 508 player records from the supplied EA SPORTS FC 26 men dataset.
- Added club-strength estimates calculated from each club's top 18 player overall ratings.
- Integrated the league into shared club and squad lookup.
- Club badges remain initials because official crests were not included in the source dataset.

0.10.1 — EFL League One mini-update 12

- Added 24 clubs and 650 players from the supplied EA FC 26 dataset.

## 0.10.0 — EFL Championship database mini-update 11
- Added all 24 EFL Championship clubs and 650 player records from the supplied EA SPORTS FC 26 men’s ratings export.
- Connected Championship clubs to shared club lookup and real-player squad loading, including common club-name aliases.
- Added database regression tests and source/ratings methodology notes.

## 0.9.9 — MLS database mini-update 10
- Added all 30 MLS clubs and 770 player records from the supplied EA SPORTS FC 26 men’s ratings export.
- Connected MLS clubs to shared lookup and real-player squad loading, including common MLS club aliases.
- Club strength uses the rounded average of each club’s top 18 source OVR ratings.

## 0.9.8 — Saudi Pro League database mini-update 9
- Added all 18 ROSHN Saudi League clubs and 414 player records from the supplied EA SPORTS FC 26 men’s ratings export.
- Connected Saudi clubs to shared club lookup and real-player squad loading, with common Al Hilal, Al Nassr, Al Ittihad and Al Ahli aliases.
- Added source notes, coverage documentation and regression tests for club counts, aliases and squad loading.
- Club strength uses the rounded mean of each club’s top 18 EA FC 26 OVR values; this is not an official Football Manager rating.

## 0.9.7 — Turkish Süper Lig database mini-update 8
- Added all 18 Trendyol Süper Lig clubs and 419 player records from the supplied EA SPORTS FC 26 men’s ratings export.
- Added Turkish club-name aliases and real-player squad loading support.
- Club strength uses the rounded mean of each club’s top 18 EA FC 26 OVR values; this is not an official Football Manager rating.

## 0.8.9 — Complete youth academy release
- Consolidated the academy systems into one complete playable career loop: academy roster and player profiles, team and individual development, scouting assignments, generated prospect reports, trials and registration, youth league fixtures and standings, editable youth XI and tactics, match simulation and reports, player career histories, and academy-to-senior pathways.
- Verified save migration and round-trip persistence for youth roster, training, scouting, trials, fixtures, standings, match reports, player histories and pathway decisions.
- Corrected the displayed application version across the launcher, setup scripts, package metadata and UI.
- Cleaned generated caches from the release archive.
- Automated verification: 162 tests passed (12 subtests); Python compilation passed.


## 0.8.8 — Youth team tactics and match preparation
- Added independent youth-team tactical controls for formation (4-3-3, 4-2-3-1, 4-4-2, 3-5-2), mentality (Cautious, Balanced, Attacking) and playing style (Possession, Balanced, Direct).
- Added a compact tactics strip to the youth starting-XI workspace so academy coaches can prepare the team without leaving selection.
- Connected mentality, style and formation choices to youth match simulation: they influence attacking volume, possession and chance quality, and are recorded in each match report.
- Preserved old saves with safe defaults for the new instructions.
- Added regression coverage for tactical cycling, persistence and match-report recording.

## 0.8.7 — Youth scouting, intake and player career histories

- Added local, national and international youth scouting assignments with different costs, report turnaround times and candidate quality modifiers.
- Added three-prospect reports with current ability, estimated potential ranges, scout confidence, age, position, preferred foot and fictional scouting origin.
- Added delayed three-day academy trials, trial decisions, a 24-player registration cap, a £350 assessment cost, two concurrent assignments and a commissioning cooldown.
- Added archive management for completed scouting reports and prospect pass-over decisions.
- Added persistent player career timelines for academy intake, training, youth matches, recruitment, development pathways, senior training, loans, contracts and promotion decisions.
- Added individualized growth modelling using work rate, professionalism, coachability and injury-proneness alongside age, determination and potential gap.
- Added scouting and player-history workspaces to the live Panda3D laptop navigation; expanded academy and history registers to all 24 player slots.
- Added career-history entries for completed first-team training blocks, loan returns and contracts ended by academy budget shortfalls.
- Added scouting report and trial decision dates to the shared career calendar and notification inbox.
- Advanced save schema to 11 with backwards-compatible defaults for schemas 1–10.
- Updated README and release notes with scouting costs, timings, squad cap and the fictional-prospect data policy.

## 0.10.2 — EFL League Two mini-update 13

- Added all 24 EFL League Two clubs and 605 player records from the supplied EA SPORTS FC 26 men’s ratings export.
- Connected League Two clubs to shared lookup and real-player squad loading, including common club-name aliases.
- Added source notes and regression tests; club strength uses the rounded mean of each club’s top 18 source OVRs.

# Changelog

## 0.10.8 — Italian Serie B mini-update 19
- Added all 20 Serie B clubs and 428 player records from the supplied EA SPORTS FC 26 ratings export.
- Integrated clubs into shared lookup and real-player squad loading, with common Italian club-name aliases.
- Added source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.7 — Spanish LaLiga Hypermotion mini-update 18
- Added all 22 LaLiga Hypermotion clubs and 462 player records from the supplied EA SPORTS FC 26 ratings export.
- Integrated clubs into shared lookup and real-player squad loading, with common Spanish club-name aliases.
- Added source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.5 — French Ligue 2 mini-update 16
- Added all 18 Ligue 2 clubs and 438 player records from the supplied EA SPORTS FC 26 men dataset.
- Integrated Ligue 2 clubs into shared club lookup and real-player squad loading.
- Added source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.10.4 — German 3. Liga mini-update 15
- Added all 20 clubs and 523 player records from the supplied EA SPORTS FC 26 men dataset.
- Integrated 3. Liga clubs into shared club lookup and real-player squad loading.
- Added German club-name aliases, source notes and regression tests.
- Club-strength estimates use the rounded mean of each club’s top 18 EA FC 26 player OVRs; these are not official Football Manager ratings.


## 0.9.6 — Liga Portugal database mini-update 7
- Added all 18 Liga Portugal clubs and 387 player records from the supplied EA SPORTS FC 26 men’s ratings export.
- Connected the league database to shared club lookup and real-player squad loading, including common Sporting, Benfica, Porto and Braga aliases.
- Added source notes, coverage documentation and regression tests for club counts, aliases and squad loading.
- Club ratings use the rounded mean of each club’s top 18 source OVRs; this is an EA FC 26 snapshot, not an official Football Manager rating or live 2026/27 roster.


## 0.8.6 — Streamlined football-management layout
- Simplified the live laptop into a persistent club masthead, grouped Club / Squad / Matches / Career navigation and a spacious central workspace.
- Applied a clean football-game visual language with dark navy, slate panels and pitch-green active states; retained the detailed management information architecture.
- Kept the 3D office and existing career, tactical, match, academy and save systems intact.

## 0.8.5 — Management UI redesign
- Rebuilt the live Panda3D laptop shell with a professional club-management masthead, grouped navigation, clearer active states and a consistent dark navy / pitch-green / brass palette.
- Increased DirectGUI typography and input readability across all laptop workspaces.
- Reworked the club overview into a club identity hero, performance metric cards, recent results and football news panels.
- Redesigned the Academy and Player Pathways screens around readable player profiles, attribute bars, potential, development progress and clearly grouped actions.
- Added direct navigation to Youth Team selection alongside Academy, Youth League and Player Pathways.
- Retained the existing simulation, academy, pathway, save and calendar services.


## v0.8.4 — Academy-to-senior pathways
- Added persistent development paths, senior training invitations, loan opportunities, academy contracts and calendar integration.
- Added a dedicated Player Pathways workspace and schema 10 migration.

# Touchline changelog

## v0.6.14 — Final graphics lock

- Fixed the wall bookcase construction: horizontal shelf boards, full-height end panels, and per-book vertical placement calculated from shelf top plus half the book height.
- Rebuilt the left-wall trophy display so its shelf is flush-mounted, supported by brackets, and its trophy/medals physically contact the shelf surface.
- Anchored both wall sconces to the left/right walls and added one warm local light per sconce.
- Rebalanced the cabin lighting into a restrained warm/cool setup with lower ambient energy and less overdriven point lights.
- Removed baked per-face darkness and let the geometry normals/material response interact with the live lighting.
- Re-authored floorboards as narrow staggered planks and mapped one full-room tile across the floor, avoiding repeated broad bands.
- Enlarged global text and improved DirectEntry field height, font size, left alignment and inner padding.
- Redesigned the initial manager-profile screen for a clearer form hierarchy and larger, better-spaced controls.


## v0.6.13 — Final graphics and readability pass

- Rebuilt all nine office materials as seamless 1024×1024 textures with finer wood grain, staggered floorboard joints, aged plaster, woven rug, paper fibres, cork grain, brushed aluminium and rain-darkened glass.
- Texture filtering now uses mipmaps and up to 16× anisotropic filtering to reduce shimmer and blur on long surfaces.
- UV repetition follows the physical dimensions of each mesh face, preventing giant blurry stretches on floors, walls and furniture.
- Reduced excessive per-face dark tinting and differentiated material response: timber gets a restrained satin sheen, metal gets stronger highlights and fabrics/paper remain matte.
- Increased directional shadow-map resolution to 2048px with safe fallback, added a cool window fill light, strengthened warm desk-lamp pools and improved the balance between ambient and directional light.
- Enabled conservative 2× MSAA for cleaner object edges.
- Increased the global UI type scale and font raster resolution.
- Reworked the three-career selection screen into larger, spaced cards and redesigned manager creation as a split story/profile layout with bigger fields and clearer difficulty selection.
- Added a reproducible build-time texture generator; the game itself still only needs Panda3D at runtime.

## 0.6.12 — First-person collision hotfix

- Fixed startup/runtime crash caused by `Touchline3D._collision_setup` being called by movement and camera-return logic without the method existing.
- Added a central, tested collision map for the room, desk, chair, bookcase and trophy shelf.
- Verified that the default spawn and laptop/phone approach positions are valid, while the desk and room boundaries correctly block the player.

## v0.6.10 — First-person feel, desktop UI and audio

- Reworked the laptop workspace with warm charcoal surfaces, softened parchment text, muted sage highlights and a clearer top bar / sidebar / work-area hierarchy.
- Increased UI text rendering resolution and general label/button scale for more comfortable reading.
- Replaced the normal setup script with the direct venv + pip flow used by the developer setup, without overriding Windows TEMP/TMP.
- Fixed audio initialization to use Panda3D ShowBase's `enableSoundEffects()` API.
- Added a native Windows WAV playback fallback if Panda3D cannot create an OpenAL SFX manager. In that single-channel fallback, rain ambience is disabled so important effects remain audible.
- Added a visible audio mode indicator and retained the `V` audio test.
- Reworked first-person motion with frame-rate-independent acceleration, weighted deceleration, gait bob, idle breathing, strafing lean, turn inertia and distance-based alternating footsteps.
- Kept the existing career simulation, save slots, office geometry, floor and furniture collision.

## v0.6.9 — Portable setup and floor repair

- Rebuilt the floor material and removed the trim geometry that looked like raised bars.
- Added the portable in-folder developer setup workflow and asset checks.


## 0.6.11 — Stability & calendar simulation

- Calendar-driven fixture simulation: fixtures are processed exactly once when the career date reaches their scheduled date.
- Added calendar date selection and simulate-to-date controls.
- Added automatic fixture result records and recent results on the matchday page.
- Persisted preferred tactics for senior managers and used them in calendar match simulation.
- Added an upper-left office HUD with reputation, popularity, morale and fitness.
- Added guarded runtime updates and persistent startup/runtime crash logging.
- Windows native WAV backend no longer initializes OpenAL at launch, reducing audio-driver instability.
- Conservative 1024px shadow maps, no mandatory MSAA, and graceful shadow/shader fallbacks.

## v0.6.15 — Career gameplay foundation
- Rebuilt the left-side bookcase as a grounded cabinet with seated books and full support geometry.
- Increased and redesigned the office manager HUD.
- Replaced multiple-choice role tasks with timed, job-specific typing challenges.
- Added poor-form-gated manager contact and team-sheet proposal records.
- Refreshed laptop UI typography, contrast, spacing and task cards.
- Tactical, simulation and full team-sheet systems are deliberately reserved for the next major update.

## 0.8.0 — Tactical, squad and match simulation foundation
- Added squad register, team-sheet editor, formation validation and bench management.
- Added multi-dimensional tactical instructions and tactical matchup calculations.
- Added phase-based 90-minute match simulation, match events, statistics, ratings, substitutions and injury knocks.
- Connected calendar fixtures and staff recommendations to the saved team sheet and tactics.
- Migrated save schema to version 7.

## v0.8.2 — Youth academy foundation
- Added a persistent 18-player U18 academy squad for Youth Coach, Lead Youth Coach and Academy Manager careers.
- Added youth player profiles with age, position, preferred foot, current ability, potential, technical / physical / mental ratings, detailed attributes, fitness, morale, determination and development progress.
- Added team training focus across technical, tactical, physical, finishing, defending and goalkeeping disciplines.
- Added light, balanced and intense training workloads with player recovery, fatigue costs, injury risk and a two-day session cooldown.
- Added individual player development plans and potential-aware attribute / overall progression.
- Added senior-squad promotion recommendations for eligible prospects. Senior staff decide after two calendar days; approved players are added to the saved senior squad and the decision arrives in the inbox.
- Added academy events and pending promotion decisions to the career history and calendar.
- Added a dedicated Academy workspace in the laptop navigation with an 18-player roster selector, player profile, development plan and team training controls.
- Migrated saves from schema 7 to schema 8 without discarding existing career data.
- Youth roster entries are clearly-labelled generic placeholders because this build does not include a verified youth-player database.
- Youth fixtures and their dedicated match simulation are reserved for v0.8.3.

## v0.8.3 — Youth competition and matchday simulation

- Added an eight-team provisional U18 league with a 14-round double round-robin schedule (56 fixtures, four fixtures per matchday).
- Added a separate youth league table with played, wins, draws, losses, goals for/against, goal difference and points. League results are sorted by points, goal difference, goals scored and wins.
- Added a dedicated Youth League laptop workspace linked from the Academy page, showing the table, next youth fixture, latest result and season status.
- Added an editable youth starting XI screen with goalkeeper protection, injury eligibility, strongest-XI selection and safe replacement of players who become unavailable.
- Added a separate youth match simulator. All four league fixtures on each matchday are simulated; the user's academy receives a detailed report with possession, shots, xG, events and player ratings.
- Added youth player appearances, starts, goals, assists, minutes, average match rating, form, fitness, morale, match-development XP and injury records. Match performances influence senior promotion recommendations.
- Youth fixtures are displayed on the main career calendar and are processed by the same career date used by senior fixtures, training, cooldowns and recruitment.
- Completed youth seasons preserve their final table and results until the coach explicitly starts the next cycle.
- Bumped save schema to 9. Existing schema 1–8 saves migrate with empty youth competition fields and retain their current careers.
- Opposing academies and their initial strength ratings are provisional simulation clubs, not verified real-world youth academies or licensed squads.

## 0.9.1 — La Liga mini-update 2
- Added all 20 La Liga clubs and 500 player records from the user-provided EA FC 26 men’s database.
- Added La Liga club strength ratings using the same top-18-player average as the Premier League update.
- Generalized club and squad lookup so both supported leagues load real-player squads.
- Preserved Premier League data and existing custom saves/squads.
- Club crests remain initials because the supplied dataset contains no official badge image files.

## 0.9.2 — Serie A mini-update 3
- Added all 20 Serie A clubs and 531 player records from the user-supplied EA FC 26 men's database.
- Mapped EA FC licensing substitutes to real club names: Bergamo Calcio → Atalanta, Latium → Lazio, Lombardia FC → Inter, and Milano FC → AC Milan.
- Added estimated club strength ratings based on each club's top 18 listed players.
- Integrated Serie A into the shared club lookup and real-player squad loader; existing custom squads remain protected.
- Ratings remain EA FC 26-derived Touchline estimates, not official Football Manager ratings or a verified live 2026/27 roster.

## 0.9.3 — Bundesliga database mini-update 4
- Added all 18 Bundesliga clubs and 515 player records from the supplied EA SPORTS FC 26 men's ratings export.
- Included player positions, age, nationality, preferred foot, EA FC overall, core ratings and detailed attributes.
- Added club strength ratings calculated as the rounded mean of each club's 18 highest EA FC OVR values.
- Normalized EA source short names for Eintracht Frankfurt, Borussia Mönchengladbach and Bayer 04 Leverkusen.
- Integrated Bundesliga clubs into shared club lookup and real-player squad loading while preserving the earlier league datasets.
- Documented the EA FC 26 snapshot, estimated Touchline ratings, and missing official crest/potential data.


## 0.9.4 — Ligue 1 database mini-update 5
- Added all 18 Ligue 1 clubs and 457 player records from the supplied EA SPORTS FC 26 men's ratings export.
- Added real-player squad lookup and source-name aliases for Paris Saint-Germain, Olympique de Marseille, Olympique Lyonnais, RC Strasbourg Alsace and Le Havre AC.
- Club strength uses the rounded mean of each club's top 18 EA FC 26 OVR values; player starting ability uses the source OVR.
- Kept the source limitations explicit: these are not official Football Manager ratings, verified live 2026/27 rosters, official crests or player-potential data.


## 0.9.5 — Eredivisie database mini-update 6
- Added all 18 Eredivisie clubs and 458 player records from the supplied EA SPORTS FC 26 men’s ratings export.
- Added real-player squad lookup for Eredivisie clubs and common name aliases for AZ, Ajax, PSV, Feyenoord and NEC Nijmegen.
- Club strength uses the rounded mean of each club’s top 18 EA FC 26 OVR values; player starting ability uses the source OVR.
- Preserved the source limitations: these are not official Football Manager ratings, verified live 2026/27 rosters, official crests or player-potential data.

## 0.11.1 — Chinese Super League
- Added all 16 CSL clubs and 444 EA SPORTS FC 26 player records.
- Added club lookup, squad loading, club ratings, and source/limitations metadata.
- Club ratings use the rounded mean of each club's top 18 player OVRs; these are not official Football Manager ratings.

## 0.11.2 — K League 1
- Added all 12 K League 1 clubs and 416 player records from the supplied EA SPORTS FC 26 men’s ratings export.
- Added shared club lookup and real-player squad loading for K League 1.
- Club strength uses the rounded mean of each club’s top 18 EA FC 26 OVR values; these are estimates, not official Football Manager ratings.
- Recorded source and roster/crest limitations alongside the database.
