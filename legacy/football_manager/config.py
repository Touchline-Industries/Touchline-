"""Application configuration and project paths."""

from pathlib import Path
import sys

APP_NAME = "Touchline"
APP_VERSION = "0.11.3"
APP_ORGANIZATION = "Touchline Project"

# During development this is the directory containing main.py. In a packaged
# Windows build, keep user-created saves alongside the executable instead of
# inside PyInstaller's internal application bundle.
if getattr(sys, "frozen", False):
    PROJECT_ROOT = Path(sys.executable).resolve().parent
else:
    PROJECT_ROOT = Path(__file__).resolve().parents[1]
SAVE_DIR = PROJECT_ROOT / "saves"
ASSET_DIR = PROJECT_ROOT / "assets"

WINDOW_MIN_WIDTH = 980
WINDOW_MIN_HEIGHT = 620
