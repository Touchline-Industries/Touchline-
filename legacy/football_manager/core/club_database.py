"""Bundled club and player data for the Touchline league mini-updates."""
from __future__ import annotations
import json
import unicodedata
from functools import lru_cache
from pathlib import Path
from football_manager.config import PROJECT_ROOT

DATA_DIR = PROJECT_ROOT / "football_manager" / "data" / "players"
PREMIER_LEAGUE_FILE = DATA_DIR / "premier_league_eafc26.json"
LA_LIGA_FILE = DATA_DIR / "la_liga_eafc26.json"
SERIE_A_FILE = DATA_DIR / "serie_a_eafc26.json"
BUNDESLIGA_FILE = DATA_DIR / "bundesliga_eafc26.json"
LIGUE_1_FILE = DATA_DIR / "ligue_1_eafc26.json"
EREDIVISIE_FILE = DATA_DIR / "eredivisie_eafc26.json"
LIGA_PORTUGAL_FILE = DATA_DIR / "ligaportugal_eafc26.json"
TURKISH_SUPER_LIG_FILE = DATA_DIR / "turkish_super_lig_eafc26.json"
SAUDI_PRO_LEAGUE_FILE = DATA_DIR / "saudi_pro_league_eafc26.json"
MLS_FILE = DATA_DIR / "mls_eafc26.json"
EFL_CHAMPIONSHIP_FILE = DATA_DIR / "efl_championship_eafc26.json"
EFL_LEAGUE_ONE_FILE = DATA_DIR / "efl_league_one_eafc26.json"
EFL_LEAGUE_TWO_FILE = DATA_DIR / "efl_league_two_eafc26.json"
BUNDESLIGA_2_FILE = DATA_DIR / "2_bundesliga_eafc26.json"
THIRD_LIGA_FILE = DATA_DIR / "3_liga_eafc26.json"
LIGUE_2_FILE = DATA_DIR / "ligue_2_eafc26.json"
BELGIAN_PRO_LEAGUE_FILE = DATA_DIR / "belgian_pro_league_eafc26.json"
LALIGA_HYPERMOTION_FILE = DATA_DIR / "laliga_hypermotion_eafc26.json"
SERIE_B_FILE = DATA_DIR / "serie_b_eafc26.json"
SCOTTISH_PREMIERSHIP_FILE = DATA_DIR / "scottish_premiership_eafc26.json"
EKSTRAKLASA_FILE = DATA_DIR / "ekstraklasa_eafc26.json"
CHINESE_SUPER_LEAGUE_FILE = DATA_DIR / "chinese_super_league_eafc26.json"
K_LEAGUE_1_FILE = DATA_DIR / "k_league_1_eafc26.json"
SWISS_SUPER_LEAGUE_FILE = DATA_DIR / "swiss_super_league_eafc26.json"

def _load_file(path: Path, league: str):
    if not path.exists():
        return {"clubs": [], "league": league}
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)

@lru_cache(maxsize=1)
def load_premier_league_database():
    return _load_file(PREMIER_LEAGUE_FILE, "Premier League")

@lru_cache(maxsize=1)
def load_la_liga_database():
    return _load_file(LA_LIGA_FILE, "La Liga")

@lru_cache(maxsize=1)
def load_serie_a_database():
    return _load_file(SERIE_A_FILE, "Serie A")

@lru_cache(maxsize=1)
def load_bundesliga_database():
    return _load_file(BUNDESLIGA_FILE, "Bundesliga")

@lru_cache(maxsize=1)
def load_ligue_1_database():
    return _load_file(LIGUE_1_FILE, "Ligue 1")

@lru_cache(maxsize=1)
def load_eredivisie_database():
    return _load_file(EREDIVISIE_FILE, "Eredivisie")

@lru_cache(maxsize=1)
def load_liga_portugal_database():
    return _load_file(LIGA_PORTUGAL_FILE, "Liga Portugal")

@lru_cache(maxsize=1)
def load_turkish_super_lig_database():
    return _load_file(TURKISH_SUPER_LIG_FILE, "Trendyol Süper Lig")

@lru_cache(maxsize=1)
def load_saudi_pro_league_database():
    return _load_file(SAUDI_PRO_LEAGUE_FILE, "ROSHN Saudi League")

@lru_cache(maxsize=1)
def load_mls_database():
    return _load_file(MLS_FILE, "MLS")

@lru_cache(maxsize=1)
def load_efl_championship_database():
    return _load_file(EFL_CHAMPIONSHIP_FILE, "EFL Championship")

@lru_cache(maxsize=1)
def load_efl_league_one_database():
    return _load_file(EFL_LEAGUE_ONE_FILE, "EFL League One")

@lru_cache(maxsize=1)
def load_efl_league_two_database():
    return _load_file(EFL_LEAGUE_TWO_FILE, "EFL League Two")

@lru_cache(maxsize=1)
def load_bundesliga_2_database():
    return _load_file(BUNDESLIGA_2_FILE, "2. Bundesliga")

@lru_cache(maxsize=1)
def load_3_liga_database():
    return _load_file(THIRD_LIGA_FILE, "3. Liga")

@lru_cache(maxsize=1)
def load_ligue_2_database():
    return _load_file(LIGUE_2_FILE, "Ligue 2")

@lru_cache(maxsize=1)
def load_belgian_pro_league_database():
    return _load_file(BELGIAN_PRO_LEAGUE_FILE, "Belgian Pro League")

@lru_cache(maxsize=1)
def load_laliga_hypermotion_database():
    return _load_file(LALIGA_HYPERMOTION_FILE, "LaLiga Hypermotion")

@lru_cache(maxsize=1)
def load_serie_b_database():
    return _load_file(SERIE_B_FILE, "Serie B")

@lru_cache(maxsize=1)
def load_scottish_premiership_database():
    return _load_file(SCOTTISH_PREMIERSHIP_FILE, "Scottish Premiership")

@lru_cache(maxsize=1)
def load_ekstraklasa_database():
    return _load_file(EKSTRAKLASA_FILE, "Ekstraklasa")

@lru_cache(maxsize=1)
def load_chinese_super_league_database():
    return _load_file(CHINESE_SUPER_LEAGUE_FILE, "Chinese Super League")

@lru_cache(maxsize=1)
def load_k_league_1_database():
    return _load_file(K_LEAGUE_1_FILE, "K League 1")

@lru_cache(maxsize=1)
def load_swiss_super_league_database():
    return _load_file(SWISS_SUPER_LEAGUE_FILE, "Swiss Super League")

def load_all_league_databases():
    return [load_premier_league_database(), load_la_liga_database(), load_serie_a_database(), load_bundesliga_database(), load_ligue_1_database(), load_eredivisie_database(), load_liga_portugal_database(), load_turkish_super_lig_database(), load_saudi_pro_league_database(), load_mls_database(), load_efl_championship_database(), load_efl_league_one_database(), load_efl_league_two_database(), load_bundesliga_2_database(), load_3_liga_database(), load_ligue_2_database(), load_belgian_pro_league_database(), load_laliga_hypermotion_database(), load_serie_b_database(), load_scottish_premiership_database(), load_ekstraklasa_database(), load_chinese_super_league_database(), load_k_league_1_database(), load_swiss_super_league_database()]

def normalize_club_name(name: str) -> str:
    value = " ".join(str(name or "").strip().lower().replace("&", "and").split())
    value = "".join(ch for ch in unicodedata.normalize("NFKD", value) if not unicodedata.combining(ch))
    aliases = {
        "brighton": "brighton and hove albion", "man utd": "manchester united",
        "newcastle utd": "newcastle united", "nott'm forest": "nottingham forest",
        "spurs": "tottenham hotspur", "west ham": "west ham united",
        "wolves": "wolverhampton wanderers",
        "celta": "celta de vigo", "alaves": "deportivo alaves",
        "d. alaves": "deportivo alaves", "r. oviedo": "real oviedo",
        "atletico madrid": "atletico de madrid",
        "psg": "paris saint-germain", "paris sg": "paris saint-germain",
        "ol": "olympique lyonnais", "lyon": "olympique lyonnais",
        "om": "olympique de marseille", "marseille": "olympique de marseille",
        "strasbourg": "rc strasbourg alsace", "havre ac": "le havre ac",
        "nec nijmegen": "n.e.c. nijmegen", "az alkmaar": "az",
        "afc ajax": "ajax", "psv eindhoven": "psv",
        "feyenoord rotterdam": "feyenoord",
        "sporting lisbon": "sporting cp", "sporting clube de portugal": "sporting cp",
        "benfica": "sl benfica", "sport lisboa e benfica": "sl benfica",
        "porto": "fc porto", "futebol clube do porto": "fc porto",
        "braga": "sc braga", "sporting clube de braga": "sc braga",
        "vitoria guimaraes": "vitoria sc", "vitória de guimarães": "vitória sc",
        "besiktas": "besiktas", "besiktas jk": "besiktas", "beşiktaş jk": "besiktas",
        "galatasaray sk": "galatasaray", "galatasaray istanbul": "galatasaray",
        "fenerbahce": "fenerbahce", "fenerbahce sk": "fenerbahce",
        "istanbul basaksehir": "basaksehir", "istanbul başakşehir": "basaksehir",
        "trabzonspor fk": "trabzonspor", "goztepe": "goztepe",
        "fatih karagumruk": "karagumruk sk", "fatih karagümrük": "karagumruk sk",
        "caykur rizespor": "caykur rizespor", "genclerbirligi": "genclerbirligi",
        "al hilal saudi": "al hilal", "al hilal sfc": "al hilal", "al-hilal": "al hilal",
        "al nassr fc": "al nassr", "al-nassr": "al nassr", "al ittihad fc": "al ittihad",
        "al-ittihad": "al ittihad", "al ahli saudi": "al ahli", "al-ahli": "al ahli",
        "al qadsiah fc": "al qadsiah", "al qadisiya": "al qadsiah",
        "al shabab fc": "al shabab", "al taawoun fc": "al taawoun",
        "ny red bulls": "new york red bulls", "new york rb": "new york red bulls",
        "san jose earthquakes": "san jose earthquakes", "sj earthquakes": "san jose earthquakes",
        "seattle sounders": "seattle sounders fc", "vancouver whitecaps": "vancouver whitecaps fc",
        "sporting kc": "sporting kansas city", "philadelphia": "philadelphia union",
        "new england": "new england revolution", "la fc": "los angeles fc",
        "ipswich": "ipswich town", "norwich": "norwich city", "west brom": "west bromwich albion",
        "west bromwich": "west bromwich albion", "qpr": "queens park rangers",
        "sheffield utd": "sheffield united", "sheffield wed": "sheffield wednesday",
        "bolton": "bolton wanderers", "doncaster": "doncaster rovers",
        "huddersfield": "huddersfield town", "northampton": "northampton town",
        "peterborough": "peterborough united", "rotherham utd": "rotherham united",
        "stockport": "stockport county", "wycombe": "wycombe wanderers",
        "charlton ath": "charlton athletic", "preston": "preston north end",
        "accrington": "accrington stanley", "cambridge utd": "cambridge united",
        "colchester": "colchester united", "mk dons": "milton keynes dons",
        "milton keynes": "milton keynes dons", "bromley fc": "bromley",
        "shrewsbury": "shrewsbury town",
        "fortuna dusseldorf": "dusseldorf", "eintracht braunschweig": "braunschweig",
        "greuther furth": "furth", "spvgg greuther furth": "furth",
        "1. fc kaiserslautern": "kaiserslautern", "fc kaiserslautern": "kaiserslautern",
        "1. fc nurnberg": "1. fc nurnberg", "1. fc magdeburg": "1. fc magdeburg",
        "arminia bielefeld": "arminia bielefeld", "dynamo dresden": "dynamo dresden",
        "1860 munich": "1860 munchen", "tsv 1860 munchen": "1860 munchen",
        "alemannia aachen": "aleman. aachen", "aachen": "aleman. aachen",
        "hansa rostock": "fc hansa rostock", "saarbrucken": "saarbrucken",
        "wehen": "wehen wiesbaden", "wehen wiesbaden": "wehen wiesbaden",
        "viktoria koln": "viktoria koln", "stuttgart ii": "vfb stuttgart ii",
        "hoffenheim ii": "tsg hoffenheim ii",
        "celtic fc": "celtic", "rangers fc": "rangers",
        "heart of midlothian": "hearts", "heart of midlothian fc": "hearts",
        "hibs": "hibernian", "hibernian fc": "hibernian",
        "aberdeen fc": "aberdeen", "motherwell fc": "motherwell",
        "dundee united fc": "dundee united", "dundee fc": "dundee fc",
        "st mirren fc": "st. mirren", "kilmarnock fc": "kilmarnock",
        "union saint-gilloise": "r. union st.-g.", "union sg": "r. union st.-g.",
        "anderlecht": "rsc anderlecht", "club brugge kv": "club brugge",
        "kaa gent": "kaa gent", "krc genk": "krc genk",
        "sporting gijon": "r. sporting", "real sporting": "r. sporting",
        "racing santander": "r. racing club", "real racing club": "r. racing club",
        "deportivo la coruna": "rc deportivo", "deportivo": "rc deportivo",
        "real valladolid": "r. valladolid cf", "valladolid": "r. valladolid cf",
        "las palmas": "ud las palmas", "almeria": "ud almeria",
        "leganes": "cd leganes", "malaga": "malaga cf", "cadiz": "cadiz cf",
        "sociedad b": "real sociedad b", "real sociedad b": "real sociedad b",
        "ceuta": "ad ceuta fc", "cultural y deportiva leonesa": "cultural leonesa",
        "us avellino": "avellino", "ssc bari": "bari", "empoli fc": "empoli",
        "virtus entella": "entella", "ac monza": "monza", "palermo fc": "palermo",
        "uc sampdoria": "sampdoria", "sudtirol": "sudtirol", "fc sudtirol": "sudtirol",
        "ulsan": "ulsan hd fc", "ulsan hyundai": "ulsan hd fc",
        "jeonbuk": "jeonbuk hyundai", "jeonbuk motors": "jeonbuk hyundai",
        "daejeon": "daejeon hana", "fc seoul": "fc seoul",
        "spezia calcio": "spezia", "venezia fc": "venezia", "venezia": "venezia",
        "juve stabia": "ss juve stabia", "mantova 1911": "mantova",
    }
    return aliases.get(value, value)

def get_club_record(name: str):
    target = normalize_club_name(name)
    for database in load_all_league_databases():
        for club in database.get("clubs", []):
            if normalize_club_name(club.get("name")) == target or normalize_club_name(club.get("source_team_name")) == target:
                return club
    return None

def get_club_squad(name: str):
    club = get_club_record(name)
    if not club:
        return None
    return [dict(player) for player in club.get("players", [])]
