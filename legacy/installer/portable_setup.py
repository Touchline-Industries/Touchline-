#!/usr/bin/env python3
"""Portable, in-place Touchline installer.

All installer logs, temporary files and pip cache are kept under the extracted
Touchline folder. This deliberately avoids the Windows TEMP directory and a
second hidden PowerShell worker process.
"""
from __future__ import annotations

import argparse
import logging
import os
import shutil
import subprocess
import sys
import time
import venv
from pathlib import Path

MIN_PYTHON = (3, 11)


def configure_local_paths(root: Path) -> tuple[Path, Path]:
    logs = root / "logs"
    local_tmp = logs / "tmp"
    pip_cache = logs / "pip-cache"
    for folder in (logs, local_tmp, pip_cache):
        folder.mkdir(parents=True, exist_ok=True)

    # Force child tools (venv/pip) to use folders beside this installer.
    os.environ["TEMP"] = str(local_tmp)
    os.environ["TMP"] = str(local_tmp)
    os.environ["TMPDIR"] = str(local_tmp)
    os.environ["PIP_CACHE_DIR"] = str(pip_cache)
    os.environ["PIP_DISABLE_PIP_VERSION_CHECK"] = "1"
    return logs, local_tmp


def setup_logging(log_file: Path) -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s  %(levelname)s  %(message)s",
        handlers=[
            logging.FileHandler(log_file, mode="a", encoding="utf-8"),
            logging.StreamHandler(sys.stdout),
        ],
        force=True,
    )


def run_command(command: list[str], root: Path, label: str) -> None:
    logging.info("%s", label)
    logging.info("Command: %s", subprocess.list2cmdline(command))
    process = subprocess.Popen(
        command,
        cwd=str(root),
        env=os.environ.copy(),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",
        bufsize=1,
    )
    assert process.stdout is not None
    for line in process.stdout:
        line = line.rstrip()
        if line:
            print(line, flush=True)
            logging.info("%s", line)
    result = process.wait()
    if result != 0:
        raise RuntimeError(f"{label} failed with exit code {result}.")


def python_in_venv(root: Path) -> Path:
    if os.name == "nt":
        return root / ".venv" / "Scripts" / "python.exe"
    return root / ".venv" / "bin" / "python"


def main() -> int:
    parser = argparse.ArgumentParser(description="Install Touchline into this folder")
    parser.add_argument("--root", required=True, help="Extracted Touchline project folder")
    args = parser.parse_args()
    root = Path(args.root).resolve()
    if not root.is_dir():
        print(f"ERROR: Project folder does not exist: {root}")
        return 2

    logs, _ = configure_local_paths(root)
    log_file = logs / "setup.log"
    setup_logging(log_file)
    logging.info("=" * 58)
    logging.info("Touchline portable setup started")
    logging.info("Project folder: %s", root)
    logging.info("Python: %s", sys.version.replace("\n", " "))
    logging.info("Installer log: %s", log_file)

    try:
        if sys.version_info < MIN_PYTHON:
            raise RuntimeError("Python 3.11 or newer is required. Current version: " + sys.version)

        requirements = root / "requirements.txt"
        if not requirements.is_file():
            raise RuntimeError(f"requirements.txt is missing from {root}")
        if not (root / "main.py").is_file():
            raise RuntimeError(f"main.py is missing from {root}. Extract the entire ZIP before installing.")

        venv_dir = root / ".venv"
        venv_python = python_in_venv(root)
        healthy = False
        if venv_python.is_file():
            check = subprocess.run(
                [str(venv_python), "-c", "import panda3d.core; print('Panda3D import OK')"],
                cwd=str(root), env=os.environ.copy(), capture_output=True, text=True,
            )
            healthy = check.returncode == 0
            if healthy:
                logging.info("Existing virtual environment is healthy; reusing it.")
            else:
                logging.warning("Existing virtual environment is incomplete; rebuilding it.")
                logging.warning("Previous check: %s", (check.stderr or check.stdout).strip())

        if not healthy:
            if venv_dir.exists():
                logging.info("Removing incomplete virtual environment…")
                shutil.rmtree(venv_dir, ignore_errors=False)
            logging.info("Creating private Python environment in %s", venv_dir)
            venv.EnvBuilder(with_pip=True, clear=True).create(venv_dir)

        if not venv_python.is_file():
            raise RuntimeError(f"Virtual environment creation did not produce {venv_python}")

        run_command(
            [str(venv_python), "-m", "pip", "install", "--disable-pip-version-check",
             "--no-input", "--retries", "3", "--timeout", "30", "-r", str(requirements)],
            root,
            "Installing Touchline's 3D engine",
        )

        run_command(
            [str(venv_python), "-c",
             "import panda3d.core; from direct.showbase.ShowBase import ShowBase; print('Touchline engine check passed')"],
            root,
            "Checking Panda3D installation",
        )

        marker = root / ".touchline-installed"
        marker.write_text(f"installed={time.strftime('%Y-%m-%d %H:%M:%S')}\npython={sys.version.split()[0]}\n", encoding="utf-8")
        logging.info("INSTALLATION SUCCESSFUL")
        logging.info("Launch the game with run.bat")
        print("\nSUCCESS: Touchline is installed. Run run.bat to play.")
        print(f"Setup log: {log_file}")
        return 0
    except Exception as exc:  # Keep the complete reason in the local log.
        logging.exception("INSTALLATION FAILED: %s", exc)
        print("\nINSTALLATION FAILED. No files were written to the Windows TEMP folder.")
        print(f"Read the detailed log here: {log_file}")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
