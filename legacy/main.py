"""Touchline launcher with an early-import crash log."""
from __future__ import annotations

import os
import traceback
from pathlib import Path


def main() -> int:
    project = Path(__file__).resolve().parent
    log_candidates = [project / "logs"]
    local_app_data = os.environ.get("LOCALAPPDATA")
    if local_app_data:
        log_candidates.append(Path(local_app_data) / "Touchline" / "logs")
    log_dir = project
    for candidate in log_candidates:
        try:
            candidate.mkdir(parents=True, exist_ok=True)
            log_dir = candidate
            break
        except OSError:
            continue
    try:
        from football_manager.app import main as app_main
        return app_main()
    except BaseException:
        details = traceback.format_exc()
        log_path = log_dir / "game.log"
        try:
            with log_path.open("a", encoding="utf-8") as stream:
                stream.write("\n\n=== EARLY STARTUP FAILURE ===\n")
                stream.write(details)
        except OSError:
            pass
        message = f"Touchline could not start.\n\nPlease send this log file:\n{log_path}"
        if os.name == "nt":
            try:
                import ctypes
                ctypes.windll.user32.MessageBoxW(0, message, "Touchline startup error", 0x10)
            except Exception:
                print(message)
        else:
            print(message)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
