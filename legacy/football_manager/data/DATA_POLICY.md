# Touchline football-world data policy

## Identity rules
- Use real clubs, real competitions, and real players as the default database content.
- Fictional players are a last resort for gaps that cannot reasonably be filled with verified real-player data.
- Do not silently invent real-world player attributes, biographies, transfers, contracts, or club histories. Mark generated gameplay ratings as estimates/game values, not official facts.
- Simulated job vacancies, salaries, staff changes, match outcomes, and news are game events. They must not be presented as real current-world announcements.

## Database architecture
- Keep clubs, competitions, seasons, players, staff, and fixtures in separate data files/tables with stable IDs.
- Store source/provenance and a last-verified date for factual records.
- Separate factual identity fields (name, date of birth, nationality, club) from gameplay attributes (ability, potential, morale, form).
- Support data updates without changing save-game IDs.

## Initial scope
The first world build targets England, Spain, Italy, Germany, and France, with multi-tier domestic structures added progressively. Avoid claiming a complete pyramid until every included tier and its promotion/relegation rules are implemented.


## Youth scouting simulation
- Youth scouting reports in v0.8.9 generate fictional gameplay prospects. Their names, origins, ages, ratings and potential estimates are not factual player records.
- Local, national and international are gameplay regions with different in-game costs, delivery times and quality modifiers. They do not imply that a real scouting network or real-world scouting report exists.
- Do not present a generated prospect as a real footballer. A future verified database should store provenance and last-verified dates separately from editable gameplay ratings.


## Premier League mini-update 1 (EA FC 26 snapshot)
- Bundled file: `players/premier_league_eafc26.json`.
- Source: the user-supplied `EAFC26-Men.csv` from an EA SPORTS FC 26 ratings archive.
- Scope: 20 Premier League clubs and 540 player records in that source snapshot.
- Player overall starts from the source EA FC 26 OVR; broad technical, physical and mental values are derived from the source's listed sub-attributes.
- Club strength is the mean OVR of the club's 18 highest-rated listed players, rounded to an integer.
- These are Touchline estimates based on EA FC data, not official Football Manager ratings. The archive does not provide potential ability or official club badge images.
- The dataset is a snapshot, not a live transfer feed; check squads before describing it as current for a later season.


## La Liga mini-update 2
- Bundled file: `players/la_liga_eafc26.json`.
- Source: the user-supplied `EAFC26-Men.csv`, filtered to `LALIGA EA SPORTS`.
- Scope: 20 clubs and 500 player records.
- Player overall starts from the source EA FC 26 OVR; club strength is the rounded mean of each club’s top 18 OVR values.
- The same source limitations apply: no verified official crests, no potential ratings, and no independent live 2026/27 roster verification.
