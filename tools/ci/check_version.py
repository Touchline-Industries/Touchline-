"""Checks that every place holding the game version agrees with the VERSION file.

Rules are in VERSIONING.md. Run: python3 tools/ci/check_version.py
"""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parents[2]
version = (root / "VERSION").read_text().strip()
errors = []

if not re.fullmatch(r"\d+\.\d+\.\d+\.\d+", version):
    errors.append(f"VERSION '{version}' is not MAJOR.MINOR.PATCH.BUILD")

godot = (root / "project.godot").read_text()
m = re.search(r'^config/version="([^"]*)"', godot, re.M)
if not m or m.group(1) != version:
    errors.append(f"project.godot config/version is {m.group(1) if m else 'missing'}, VERSION is {version}")

nsi = (root / "installer" / "touchline.nsi").read_text()
m = re.search(r'^!define VERSION "([^"]*)"', nsi, re.M)
if not m or m.group(1) != version:
    errors.append(f"installer/touchline.nsi VERSION is {m.group(1) if m else 'missing'}, VERSION is {version}")

release = ".".join(version.split(".")[:3])
changelog = (root / "CHANGELOG.md").read_text()
if not re.search(rf"^## (Unreleased|{re.escape(release)}\b)", changelog, re.M):
    errors.append(f"CHANGELOG.md has neither an Unreleased section nor a {release} section")

for e in errors:
    print("version check:", e)
print("version check:", "FAILED" if errors else f"OK ({version})")
sys.exit(1 if errors else 0)
