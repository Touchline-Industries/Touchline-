"""Touchline 0.9.1 — La Liga database mini-update."""
from __future__ import annotations

import calendar
import logging
import math
import os
import sys
from datetime import date, timedelta
from pathlib import Path

try:
    import winsound  # Native Windows WAV fallback when OpenAL is unavailable.
except ImportError:  # pragma: no cover - only available on Windows
    winsound = None

from direct.gui import DirectGuiGlobals as DGG
from direct.gui.DirectGui import DirectButton, DirectEntry, DirectFrame, DirectLabel
from direct.showbase.ShowBase import ShowBase
from direct.task import Task
from panda3d.core import (
    AntialiasAttrib, ClockObject, TextNode, Vec3, Vec4, WindowProperties, loadPrcFileData,
)

from football_manager.config import APP_VERSION, ASSET_DIR, SAVE_DIR
from football_manager.core.career import CareerService, OPENINGS
from football_manager.core.game_state import GameState
from football_manager.core.matches import MatchEngine
from football_manager.core.world_calendar import WorldCalendar
from football_manager.core.youth_academy import (
    YouthAcademyService, FOCUS_LABELS, FOCUS_ATTRIBUTES, INTENSITIES,
    can_view_academy, can_manage_academy,
)
from football_manager.core.youth_competition import YouthCompetitionService
from football_manager.core.youth_pathways import YouthPathwayService, PATHWAYS
from football_manager.core.youth_scouting import YouthScoutingService, REGIONS as YOUTH_SCOUT_REGIONS
from football_manager.core.save_manager import SaveManager
from football_manager.engine3d.scene import OfficeScene
from football_manager.engine3d.physics import (
    can_occupy, recover_position, slide_move, office_collision_setup,
)


loadPrcFileData("", f"""
window-title Touchline 0.9.1 | Football Career
win-size 1600 900
sync-video true
show-frame-rate-meter false
# Conservative default graphics avoid driver-specific crashes on integrated GPUs.
# 2x MSAA is a modest edge-quality improvement on integrated GPUs.
framebuffer-multisample 1
multisamples 2
texture-minfilter linear-mipmap-linear
texture-magfilter linear
texture-anisotropic-degree 8
audio-library-name {"null" if os.name == "nt" else "p3openal_audio"}
audio-volume 1.0
sfx-volume 1.0
music-volume 0.0
notify-level warning
""")

def _prepare_log_path():
    candidates = [SAVE_DIR.parent / "logs"]
    local_app_data = os.environ.get("LOCALAPPDATA")
    if local_app_data:
        candidates.append(Path(local_app_data) / "Touchline" / "logs")
    candidates.append(Path.home() / ".touchline" / "logs")
    for candidate in candidates:
        try:
            candidate.mkdir(parents=True, exist_ok=True)
            probe = candidate / ".write_test"
            probe.write_text("ok", encoding="utf-8")
            probe.unlink(missing_ok=True)
            return candidate
        except OSError:
            continue
    return Path.cwd()


LOG_DIR = _prepare_log_path()
GAME_LOG_PATH = LOG_DIR / "game.log"
LOGGER = logging.getLogger("Touchline")
LOGGER.setLevel(logging.INFO)
try:
    _file_handler = logging.FileHandler(GAME_LOG_PATH, encoding="utf-8")
    _file_handler.setFormatter(logging.Formatter("%(asctime)s | %(levelname)s | %(message)s"))
    LOGGER.addHandler(_file_handler)
except OSError:
    logging.basicConfig(level=logging.INFO)
    LOGGER.warning("Could not create game.log at %s", GAME_LOG_PATH)


def _log_uncaught_exception(exc_type, exc_value, exc_tb):
    LOGGER.critical("Uncaught application exception", exc_info=(exc_type, exc_value, exc_tb))
    sys.__excepthook__(exc_type, exc_value, exc_tb)


sys.excepthook = _log_uncaught_exception


PALETTE = {
    # A restrained stadium-night palette: deep navy, slate surfaces, pitch green
    # for primary actions, and warm neutral accents for hierarchy.
    "bg": (0.025, 0.043, 0.067, .997),
    "panel": (0.061, 0.092, 0.128, .997),
    "panel2": (0.091, 0.137, 0.177, 1.0),
    "line": (0.19, 0.265, 0.31, 1),
    "text": (0.945, 0.958, 0.963, 1),
    "muted": (0.68, 0.745, 0.78, 1),
    "accent": (0.35, 0.75, 0.48, 1),
    "gold": (0.82, 0.72, 0.49, 1),
    "red": (0.82, 0.38, 0.36, 1),
    "green": (0.37, 0.76, 0.50, 1),
    "work": (0.045, 0.071, 0.101, .995),
    "nav": (0.035, 0.056, 0.083, .995),
    "header": (0.035, 0.057, 0.082, 1),
}

TASK_ROUNDS = {
    "kit": [
        ("The away kit clashes with the referee. What is your first move?", ["Check the approved alternate kit and confirm with officials", "Ask the referee to change", "Proceed and hope nobody notices"], 0),
        ("The captain's shirt is missing before kick-off.", ["Check spares and update the kit inventory", "Borrow an unapproved shirt", "Wait for the captain to find one"], 0),
        ("How should matchday equipment be checked?", ["Use a checklist and verify every item before departure", "Only check the shirts", "Assume the previous staff member did it"], 0),
    ],
    "logistics": [
        ("Only one delivery can arrive before training. Prioritise…", ["Essential balls, bibs and medical supplies", "Optional presentation material", "Decorations for the reception"], 0),
        ("A key item is out of stock. First step?", ["Check approved alternatives and update the inventory", "Delete the stock record", "Wait until staff complain"], 0),
        ("How should equipment be allocated?", ["By session needs, availability and squad size", "Randomly across groups", "Reserve everything for senior staff"], 0),
    ],
    "scouting": [
        ("A prospect has one spectacular highlight but little data. You…", ["Gather more full-match evidence before recommending", "Recommend a signing immediately", "Reject the player without another look"], 0),
        ("Which scouting profile is most useful?", ["Potential, consistency, role fit and development context", "Only social-media popularity", "One match rating"], 0),
        ("A second scout disagrees with your report.", ["Compare evidence and arrange another observation", "Ignore the report", "Choose whichever scout is senior"], 0),
    ],
    "analysis": [
        ("The opponent builds through a dominant midfielder. Your report should…", ["Explain how to limit their time and passing lanes", "List unrelated possession statistics", "Focus only on their goalkeeper"], 0),
        ("A pattern appears in three matches. You…", ["Check the sample and identify a repeatable trigger", "Treat one clip as proof", "Remove the evidence"], 0),
        ("The manager needs a useful report. Lead with…", ["A clear finding and an actionable recommendation", "A long unstructured data dump", "A guess without context"], 0),
    ],
    "coaching": [
        ("Players look fatigued before training. You…", ["Adjust intensity and protect recovery", "Increase every drill's duration", "Ignore their condition"], 0),
        ("The session goal is improving first touch. Choose…", ["Progressive receiving drills under realistic pressure", "Long-distance running only", "Unrelated set-piece practice"], 0),
        ("How do you evaluate the session?", ["Observe execution and adapt based on outcomes", "Assume it worked", "Only count attendance"], 0),
    ],
}


class Touchline3D(ShowBase):
    def __init__(self):
        super().__init__()
        self.disableMouse()
        try:
            self.render.setAntialias(AntialiasAttrib.MAuto)
        except Exception:
            pass
        self.setBackgroundColor(.022, .030, .039, 1)
        self.setFrameRateMeter(False)
        self.save_manager = SaveManager(SAVE_DIR)
        self.active_slot: str | None = None
        self.state: GameState | None = None
        self.mode = "menu"
        self.screen_nodes = []
        self.hud_nodes = []
        # All desktop/profile screens are composed inside one responsive root.
        # Panda's aspect2d spans +/- aspect horizontally, so the root scales to
        # keep wide panels and fields centred at 16:10, 16:9 and 4:3 sizes.
        self.screen_root = self.aspect2d.attachNewNode("touchline_screen_ui")
        self.ui_font = self._load_ui_font()
        self._update_screen_scale()
        self.mouse_captured = False
        self.keys = {k: False for k in ("forward", "back", "left", "right", "sprint")}
        self.velocity = Vec3(0, 0, 0)
        self.walk_phase = 0.0
        self.footstep_timer = 0.0
        self.footstep_index = 0
        self.step_distance_accum = 0.0
        self.walk_distance = 0.0
        self.idle_breathe_phase = 0.0
        self.look_pitch = 0.0
        self.turn_impulse = 0.0
        self.camera_effect_roll = 0.0
        self.last_safe_xy = (0.0, -4.35)
        self.interaction_name: str | None = None
        self.instruction = "Click to enter your office"
        self.pending_email_opening = None
        self.transition = None
        self.restore_camera = None
        self.ui_tab = "overview"
        self.calendar_month_offset = 0
        self.calendar_selected = None
        self.task_round = 0
        self.task_score = 0
        self.task_answered = False
        self.tactic = "balanced"
        self.selected_youth_player_id = None
        self.youth_notice = ""
        self.youth_competition_notice = ""
        self.youth_pathway_notice = ""
        self.youth_contract_choice = "scholarship"
        self.selected_scouting_prospect_id = None
        self.youth_scout_page = 0
        self.youth_scouting_notice = ""
        self.selected_history_player_id = None
        self._last_ring_state = False
        self._ring_audio_active = False
        self._setup_camera()
        self.scene = OfficeScene(self, ASSET_DIR)
        self._setup_audio()
        self._bind_input()
        self._runtime_failed = False
        self.taskMgr.add(self._guarded_update, "touchline_update")
        self.show_slots()

    # ------------------------------- startup ------------------------------
    def _setup_camera(self):
        self.camera.setPos(0, -4.35, OfficeScene.EYE_HEIGHT)
        self.camera.setHpr(0, 0, 0)
        self.look_pitch = 0.0
        self.camera_effect_roll = 0.0
        self.camLens.setFov(74)
        self.camLens.setNearFar(.06, 90)

    def _collision_setup(self):
        """Provide the office's tested room bounds and furniture colliders.

        This method is intentionally defined on Touchline3D because both the
        movement controller and return-from-screen transition call it. Keeping
        the geometry data in physics.py makes it independently unit-testable.
        """
        return office_collision_setup()

    def _setup_audio(self):
        """Initialize audio without allowing an audio driver to crash Windows startup.

        Windows uses the native WinMM WAV player directly. Other platforms use
        Panda3D/OpenAL. This avoids loading an OpenAL device plugin during
        ShowBase construction on machines where that plugin is unstable.
        """
        self.ring_sound = None
        self.footstep_sounds = [None, None]
        self.ambient_sound = None
        self.ui_click_sound = None
        self.wood_creak_sound = None
        self.notification_sound = None
        required = (
            "phone_ring.wav", "footstep_wood_1.wav", "footstep_wood_2.wav",
            "rain_ambience.wav", "ui_click.wav", "wood_creak.wav", "soft_chime.wav",
        )
        available = sum((ASSET_DIR / name).is_file() for name in required)
        if os.name == "nt" and winsound is not None:
            self.audio_output_mode = "windows" if available == len(required) else "windows_partial"
            self.audio_ready = available > 0
            self._audio_asset_count = available
            LOGGER.info("Audio backend: Windows native WAV; assets: %d/%d", available, len(required))
            return

        managers = []
        try:
            self.enableSoundEffects()
            managers = list(getattr(self, "sfxManagerList", []) or [])
            for manager in managers:
                try:
                    manager.setActive(True)
                    manager.setVolume(1.0)
                except Exception:
                    LOGGER.exception("Could not activate Panda3D sound manager")
        except Exception:
            LOGGER.exception("Could not initialize Panda3D sound effects")

        self.ring_sound = self._load_sound("phone_ring.wav", .86, True)
        self.footstep_sounds = [self._load_sound("footstep_wood_1.wav", .82),
                                self._load_sound("footstep_wood_2.wav", .82)]
        self.ambient_sound = self._load_sound("rain_ambience.wav", .22, True)
        self.ui_click_sound = self._load_sound("ui_click.wav", .60)
        self.wood_creak_sound = self._load_sound("wood_creak.wav", .68)
        self.notification_sound = self._load_sound("soft_chime.wav", .72)
        loaded_count = sum(x is not None for x in (
            self.ring_sound, self.ambient_sound, self.ui_click_sound,
            self.wood_creak_sound, self.notification_sound, *self.footstep_sounds
        ))
        self.audio_output_mode = "panda3d" if managers and loaded_count >= 5 else "unavailable"
        self.audio_ready = self.audio_output_mode != "unavailable"
        self._audio_asset_count = available
        LOGGER.info("Audio backend: %s; managers=%d; loaded=%d/7", self.audio_output_mode, len(managers), loaded_count)

    def _load_sound(self, filename, volume=1.0, loop=False):
        path = ASSET_DIR / filename
        if not path.is_file():
            print(f"[Touchline][Audio] Missing sound asset: {path}")
            return None
        try:
            sound = self.loader.loadSfx(path.as_posix())
            if sound:
                sound.setVolume(max(0.0, min(1.0, volume)))
                sound.setLoop(loop)
                sound.setPlayRate(1.0)
                try:
                    sound.setTime(0.0)
                except Exception:
                    pass
            else:
                print(f"[Touchline][Audio] Audio loader returned no sound for {filename}")
            return sound
        except Exception as exc:
            print(f"[Touchline][Audio] Sound '{filename}' unavailable: {exc}")
            return None

    def _play_sound(self, sound, filename=None, loop=False):
        if self.audio_output_mode.startswith("windows") and winsound is not None and filename:
            # The WinMM fallback is single-channel. Once a call starts ringing,
            # preserve that loop until the player answers instead of letting
            # footsteps or interface clicks cut it off.
            if self._ring_audio_active and filename != "phone_ring.wav":
                return
            path = ASSET_DIR / filename
            if path.is_file():
                flags = winsound.SND_ASYNC | winsound.SND_FILENAME
                if loop:
                    flags |= winsound.SND_LOOP
                try:
                    winsound.PlaySound(str(path), flags)
                except RuntimeError as exc:
                    print(f"[Touchline][Audio] Windows WAV playback failed for {filename}: {exc}")
            return
        if sound:
            try:
                sound.stop()
                sound.setTime(0.0)
                sound.play()
            except Exception as exc:
                print(f"[Touchline][Audio] Could not play sound: {exc}")

    def _stop_sound(self, sound, filename=None):
        if self.audio_output_mode.startswith("windows") and winsound is not None:
            try:
                winsound.PlaySound(None, 0)
            except RuntimeError:
                pass
            return
        if sound:
            try:
                sound.stop()
            except Exception as exc:
                print(f"[Touchline][Audio] Could not stop sound: {exc}")

    def _load_ui_font(self):
        # A modern sans-serif face is easier to read than Panda3D's tiny
        # default Computer Modern face. Windows has Segoe UI on supported PCs.
        candidates = (
            Path("C:/Windows/Fonts/segoeui.ttf"),
            Path("C:/Windows/Fonts/arial.ttf"),
            Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"),
        )
        for candidate in candidates:
            try:
                if candidate.is_file():
                    font = self.loader.loadFont(candidate.as_posix())
                    if font:
                        try:
                            font.setPixelsPerUnit(160)
                            font.setPageSize(2048, 2048)
                        except Exception:
                            pass
                        print(f"[Touchline] UI font: {candidate.name}")
                        return font
            except Exception as exc:
                print(f"[Touchline] Could not load UI font {candidate}: {exc}")
        print("[Touchline] Using Panda3D's fallback UI font")
        return None

    def test_audio(self):
        """Play an audible test chime; V is available in the office and menu."""
        if self.mode in ("menu", "office"):
            self._play_sound(self.notification_sound, "soft_chime.wav")
            print("[Touchline] Audio test requested")

    def _run_button_action(self, command):
        self._play_sound(self.ui_click_sound, "ui_click.wav")
        try:
            command()
        except Exception as exc:
            LOGGER.exception("UI action failed")
            self.instruction = f"That action could not be completed. See logs/game.log. ({str(exc)[:70]})"
            if self.mode in ("office", "transition"):
                self.refresh_hud()
            else:
                # Keep the active workspace open; show a non-blocking inline error.
                try:
                    self.label(f"ACTION FAILED  ·  {str(exc)[:100]}", -.72, -.90,
                               .019, PALETTE["red"], wordwrap=80)
                except Exception:
                    pass

    def _bind_input(self):
        for key, movement in (("w", "forward"), ("arrow_up", "forward"),
                              ("s", "back"), ("arrow_down", "back"),
                              ("a", "left"), ("arrow_left", "left"),
                              ("d", "right"), ("arrow_right", "right"),
                              ("shift", "sprint")):
            self.accept(key, self._set_key, [movement, True])
            self.accept(key + "-up", self._set_key, [movement, False])
        self.accept("e", self.interact)
        self.accept("escape", self.escape_action)
        self.accept("mouse1", self._mouse_click)
        self.accept("v", self.test_audio)
        self.accept("window-event", self._window_event)

    def _window_event(self, window):
        if window is not None and window == self.win:
            self._update_screen_scale()
            if self.mouse_captured:
                self._center_pointer()

    def _update_screen_scale(self):
        if not getattr(self, "screen_root", None) or not self.win:
            return
        width = max(1, self.win.getXSize())
        height = max(1, self.win.getYSize())
        aspect = width / height
        # The widest authored screen frame is 3.65 units; reserve a small
        # margin on both sides so no buttons or title text sit off-screen.
        # Author UI against a 16:9-safe frame. Wide monitors get a little more
        # breathing room while 4:3 windows shrink proportionally to avoid clips.
        sx = min(1.0, max(.70, (aspect - .12) / 1.72))
        self.screen_root.setScale(sx, 1.0, .94)

    # ------------------------------- controls -----------------------------
    def _set_key(self, key, value):
        if key in self.keys:
            self.keys[key] = value

    def _mouse_click(self):
        if self.mode == "office" and not self.mouse_captured:
            self.capture_mouse()

    def _center_pointer(self):
        if not self.win: return
        cx, cy = self.win.getXSize() // 2, self.win.getYSize() // 2
        self.win.movePointer(0, cx, cy)

    def capture_mouse(self):
        props = WindowProperties()
        props.setCursorHidden(True)
        self.win.requestProperties(props)
        self.mouse_captured = True
        self._center_pointer()
        self.instruction = "WASD move  ·  Mouse look  ·  E interact  ·  Esc release mouse"
        self.refresh_hud()

    def release_mouse(self):
        props = WindowProperties()
        props.setCursorHidden(False)
        self.win.requestProperties(props)
        self.mouse_captured = False

    def escape_action(self):
        if self.mode == "office" and self.mouse_captured:
            self.release_mouse()
            self.instruction = "Mouse released · click the room to look around again"
            self.refresh_hud()
        elif self.mode in ("laptop", "phone", "board"):
            self.close_screen()
        elif self.mode == "profile":
            self.show_slots()

    def _read_mouse(self, dt):
        if not self.mouse_captured or not self.win:
            return
        pointer = self.win.getPointer(0)
        cx, cy = self.win.getXSize() // 2, self.win.getYSize() // 2
        dx, dy = pointer.getX() - cx, pointer.getY() - cy
        if dx or dy:
            yaw_delta = -dx * .105
            self.camera.setH(self.camera.getH() + yaw_delta)
            self.turn_impulse = max(-1.0, min(1.0, self.turn_impulse + yaw_delta * .42))
            self.look_pitch = max(-62.0, min(56.0, self.look_pitch - dy * .095))
            self._center_pointer()

    @staticmethod
    def _approach_vec(current, target, response, dt):
        """Frame-rate independent velocity easing."""
        blend = 1.0 - math.exp(-max(.0, response) * max(.0, dt))
        return current + (target - current) * blend

    def _move_player(self, dt):
        if self.mode != "office" or not self.mouse_captured or self.transition:
            return

        dt = max(0.0, min(float(dt), .05))
        heading = math.radians(self.camera.getH())
        forward = Vec3(-math.sin(heading), math.cos(heading), 0)
        right = Vec3(math.cos(heading), math.sin(heading), 0)
        wish = Vec3(0, 0, 0)
        if self.keys["forward"]: wish += forward
        if self.keys["back"]: wish -= forward
        if self.keys["right"]: wish += right
        if self.keys["left"]: wish -= right
        has_input = wish.lengthSquared() > .0001
        if has_input:
            wish.normalize()
            sprinting = self.keys["sprint"]
            max_speed = 4.10 if sprinting else 2.65
            # Weighty acceleration: build speed rather than snapping instantly,
            # while preserving responsive strafing and direction changes.
            response = 8.4 if sprinting else 7.2
            target = wish * max_speed
            self.velocity = self._approach_vec(self.velocity, target, response, dt)
        else:
            # Ground friction lets the player glide to a stop naturally.
            self.velocity = self._approach_vec(self.velocity, Vec3(0, 0, 0), 5.2, dt)
            if self.velocity.lengthSquared() < .0025:
                self.velocity = Vec3(0, 0, 0)

        pos = self.camera.getPos()
        room, obstacles = self._collision_setup()
        px, py, blocked_x, blocked_y = slide_move(
            pos.x, pos.y, self.velocity.x * dt, self.velocity.y * dt,
            .29, room, obstacles
        )

        # If a collider blocks one axis, remove only the blocked velocity so
        # the character slides along furniture instead of vibrating in place.
        if blocked_x:
            self.velocity.x = 0.0
        if blocked_y:
            self.velocity.y = 0.0
        if not can_occupy(px, py, .29, room, obstacles):
            recovered = recover_position(pos.x, pos.y, .29, room, obstacles)
            px, py = recovered if recovered is not None else self.last_safe_xy
            self.velocity = Vec3(0, 0, 0)
        else:
            self.last_safe_xy = (px, py)

        dx, dy = px - pos.x, py - pos.y
        actual_distance = math.hypot(dx, dy)
        actual_speed = actual_distance / max(dt, .0001)
        moving = actual_speed > .055
        self.walk_distance += actual_distance

        # A restrained Inscryption-like physical response: small gait sway,
        # momentum in starts/stops, slight torso lean on turns and a calm idle
        # breathing motion. The camera never accumulates positional drift.
        self.idle_breathe_phase += dt * 1.15
        if moving:
            stride_length = .94 if self.keys["sprint"] else .78
            gait_phase = (self.walk_distance / stride_length) * math.tau
            bob_amplitude = .032 if self.keys["sprint"] else .019
            bob = abs(math.sin(gait_phase)) * bob_amplitude
            pitch_sway = math.sin(gait_phase * .5) * (.48 if self.keys["sprint"] else .28)
        else:
            gait_phase = 0.0
            bob = math.sin(self.idle_breathe_phase) * .004
            pitch_sway = 0.0

        # Strafing and abrupt mouse turns gently tilt the view, then settle.
        lateral_speed = self.velocity.dot(right)
        target_roll = max(-2.0, min(2.0, -lateral_speed * .34 - self.turn_impulse * .7))
        self.camera_effect_roll += (target_roll - self.camera_effect_roll) * (1.0 - math.exp(-5.5 * dt))
        self.turn_impulse *= math.exp(-4.8 * dt)
        speed_lean = min(actual_speed, 4.2) * .13
        self.camera.setPos(px, py, OfficeScene.EYE_HEIGHT + bob)
        self.camera.setP(self.look_pitch - speed_lean + pitch_sway)
        self.camera.setR(self.camera_effect_roll)

        # Footsteps are tied to distance travelled, not a timer, so they react
        # to speed and never play while pushing against a wall or desk.
        if moving:
            self.step_distance_accum += actual_distance
            step_stride = .92 if self.keys["sprint"] else .76
            if self.step_distance_accum >= step_stride:
                self.step_distance_accum %= step_stride
                if self.footstep_sounds:
                    sound_index = self.footstep_index % len(self.footstep_sounds)
                    sound = self.footstep_sounds[sound_index]
                    self.footstep_index += 1
                    self._play_sound(sound, f"footstep_wood_{sound_index + 1}.wav")
        else:
            self.step_distance_accum = min(self.step_distance_accum, .24)

    # ---------------------------- object interaction ----------------------
    def _nearest_interactable(self):
        if not self.state: return None
        pos = self.camera.getPos()
        forward = self.camera.getQuat(self.render).getForward()
        choices=[]
        for name, target in self.scene.interactables.items():
            delta=target-pos; distance=delta.length()
            if distance <= (3.6 if name == "board" else 2.8):
                direction=Vec3(delta); direction.normalize()
                facing=forward.dot(direction)
                if facing > -.05:
                    choices.append((distance - max(0,facing)*.30,name))
        return min(choices)[1] if choices else None

    def interact(self):
        if self.mode != "office" or not self.state or self.transition:
            return
        target = self._nearest_interactable()
        if not target:
            self.instruction = "Move closer and face an object to interact"
            self.refresh_hud(); return
        self._play_sound(self.wood_creak_sound, "wood_creak.wav")
        if target == "laptop":
            # Step back to a comfortable viewing distance; the old close-up
            # clipped the laptop lid and keyboard at common window sizes.
            self._begin_camera_transition("laptop", Vec3(0,-1.72,1.78), 0, -6)
        elif target == "phone":
            pos=self.camera.getPos(); f=self.camera.getQuat(self.render).getForward()
            destination=Vec3(pos.x+f.x*.34,pos.y+f.y*.34,1.70)
            self._begin_camera_transition("phone",destination,self.camera.getH(),-7)
        elif target == "board":
            pos=self.camera.getPos(); delta=self.scene.interactables["board"]-pos
            h=math.degrees(math.atan2(-delta.x,delta.y))
            self._begin_camera_transition("board",Vec3(pos.x,pos.y,1.72),h,-2)

    def _begin_camera_transition(self, target, pos, heading, pitch):
        self.clear_hud()
        self.release_mouse()
        self.mode="transition"
        self.restore_camera=(Vec3(self.camera.getPos()),self.camera.getH(),self.camera.getP())
        self.transition={"target":target,"elapsed":0.0,"duration":.38,
                         "start":Vec3(self.camera.getPos()),"end":Vec3(pos),
                         "start_h":self.camera.getH(),"end_h":heading,
                         "start_p":self.camera.getP(),"end_p":pitch}
        self.instruction=""

    def _finish_transition(self, target):
        if target == "laptop":
            self.mode="laptop"; self.ui_tab="overview"; self.show_laptop("overview")
        elif target == "phone":
            self.mode="phone"; self._handle_phone(); self.refresh_hud()
        elif target == "board":
            self.mode="board"; self.show_board()

    def close_screen(self):
        self.clear_screen()
        if self.restore_camera:
            start_pos,start_h,start_p=self.restore_camera
            self.transition={"target":"return","elapsed":0.0,"duration":.30,
                             "start":Vec3(self.camera.getPos()),"end":Vec3(start_pos),
                             "start_h":self.camera.getH(),"end_h":start_h,
                             "start_p":self.camera.getP(),"end_p":start_p}
            self.mode="transition"
        else:
            self.mode="office"; self.capture_mouse(); self.refresh_hud()

    def _handle_phone(self):
        if not self.state: return
        if self.pending_email_opening is not None:
            self.phone_screen_state="compose"
            self.phone_result=("NEW EMAIL", f"To: Recruitment team at {self.pending_email_opening.club}\nSubject: Application for {self.pending_email_opening.role}")
        elif self.state.pending_call_id:
            call=next((c for c in self.state.calls if c.get("id")==self.state.pending_call_id),None)
            club=call.get("club","Unknown club") if call else "Unknown club"
            role=call.get("role","the position") if call else "the position"
            self.phone_screen_state="incoming"
            self.phone_result=("INCOMING CALL", f"{club} is calling about the {role} position. The phone is still ringing.")
        else:
            self.phone_screen_state="idle"
            self.phone_result=("PHONE", "No incoming call or outgoing email. Your recent communications are listed below.")
        self.show_phone()

    def send_phone_email(self):
        if self.pending_email_opening is None: return
        result=CareerService.apply(self.state,self.pending_email_opening)
        self.pending_email_opening=None
        self.phone_screen_state="sent"
        self.phone_result=("EMAIL SENT",result["message"])
        self.instruction="EMAIL SENT  ·  Walk back to your laptop and press E to check your inbox."
        self.save_state(); self._play_sound(self.notification_sound, "soft_chime.wav"); self.show_phone()

    def answer_phone_call(self):
        result=CareerService.answer_call(self.state)
        self.phone_screen_state="answered"
        self.phone_result=("CALL ANSWERED",result["message"])
        self.instruction="CALL COMPLETE  ·  Walk back to your laptop and review the offer."
        self.save_state()
        self._stop_sound(self.ring_sound, "phone_ring.wav")
        self._ring_audio_active=False
        self._play_sound(self.notification_sound, "soft_chime.wav")
        self.show_phone()

    # ------------------------------ transitions --------------------------
    def _update_transition(self, dt):
        if not self.transition: return
        tr=self.transition; tr["elapsed"]+=dt
        t=min(1.0,tr["elapsed"]/tr["duration"]); eased=t*t*(3-2*t)
        self.camera.setPos(tr["start"]+(tr["end"]-tr["start"])*eased)
        dh=(tr["end_h"]-tr["start_h"]+180)%360-180
        self.camera.setH(tr["start_h"]+dh*eased)
        self.camera.setP(tr["start_p"]+(tr["end_p"]-tr["start_p"])*eased)
        if t >= 1:
            target=tr["target"]; self.transition=None
            if target == "return":
                self.mode="office"; self.restore_camera=None
                room, obstacles = self._collision_setup()
                safe = recover_position(self.camera.getX(), self.camera.getY(), .29, room, obstacles)
                if safe is not None:
                    self.camera.setX(safe[0]); self.camera.setY(safe[1])
                    self.last_safe_xy = safe
                self.velocity = Vec3(0, 0, 0)
                self.capture_mouse(); self.refresh_hud()
            else:
                self._finish_transition(target)

    # ------------------------------ GUI helpers ---------------------------
    def clear_screen(self):
        for node in reversed(self.screen_nodes):
            try: node.destroy()
            except Exception: pass
        self.screen_nodes=[]

    def _remember(self,node):
        self.screen_nodes.append(node); return node

    def clear_hud(self):
        for node in self.hud_nodes:
            try: node.destroy()
            except Exception: pass
        self.hud_nodes=[]

    def panel(self, x, z, width, height, color=None, parent=None):
        color=color or PALETTE["panel"]
        return self._remember(DirectFrame(parent=parent or self.screen_root,
            frameColor=color, frameSize=(-width/2,width/2,-height/2,height/2),
            pos=(x,0,z), relief=DGG.FLAT))

    def label(self, text, x, z, scale=.035, color=None, align=TextNode.ALeft,
              parent=None, wordwrap=0, may_change=False):
        options = dict(parent=parent or self.screen_root, text=text,
            text_fg=color or PALETTE["text"], text_scale=max(.024, scale * 1.72),
            text_align=align, text_wordwrap=wordwrap,
            frameColor=(0,0,0,0), pos=(x,0,z), relief=DGG.FLAT)
        if self.ui_font:
            options["text_font"] = self.ui_font
        node=DirectLabel(**options)
        return self._remember(node)

    def button(self, text, x, z, command, width=.32, height=.085,
               color=None, text_color=None, scale=.029):
        options = dict(parent=self.screen_root, text=text,
            command=lambda:self._run_button_action(command), pos=(x,0,z), scale=1,
            frameSize=(-width/2,width/2,-height/2,height/2),
            frameColor=color or PALETTE["panel2"],
            text_fg=text_color or PALETTE["text"], text_scale=max(.027, scale * 1.70),
            text_align=TextNode.ACenter, relief=DGG.FLAT,
            rolloverSound=None, clickSound=None, pressEffect=True)
        if self.ui_font:
            options["text_font"] = self.ui_font
        node=DirectButton(**options)
        return self._remember(node)

    def entry(self, placeholder, x, z, width=.58, initial=""):
        options = dict(parent=self.screen_root, scale=1, pos=(x,0,z),
            width=max(8, int(width * 23)), numLines=1, initialText=initial,
            frameSize=(-width/2,width/2,-.078,.078),
            frameColor=(.105,.14,.15,1), text_fg=PALETTE["text"],
            # Keep typed content visibly anchored to the left inset, not centred
            # in the field. This is important for long manager names/countries.
            text_align=TextNode.ALeft,
            text_pos=(-width/2 + .065, -.026),
            text_scale=.088, focus=0, relief=DGG.FLAT)
        if self.ui_font:
            options["text_font"] = self.ui_font
        node=DirectEntry(**options)
        node.placeholder=placeholder
        self._remember(node)
        return node

    def _screen_background(self, title, subtitle=""):
        """Draw the streamlined Touchline management shell.

        The layout borrows the clarity of modern football games: a club header,
        short grouped navigation, a strong page title and one generous workspace.
        Simulation information stays detailed, but the chrome stays quiet.
        """
        self.clear_screen()
        # Base display and two clean work surfaces.
        self.panel(0, 0, 3.65, 2.08, PALETTE["bg"])
        self.panel(0, .925, 3.57, .19, PALETTE["header"])
        # Header hairline and left navigation rail.
        self.panel(0, .817, 3.53, .009, PALETTE["line"])
        self.panel(-1.385, -.055, .565, 1.72, PALETTE["nav"])
        self.panel(.305, -.055, 2.80, 1.72, PALETTE["work"])
        self.panel(-1.101, -.055, .012, 1.70, PALETTE["line"])

        # Header: brand, club identity, career role, date and return action.
        self.panel(-1.68, .925, .105, .105, PALETTE["accent"])
        self.label("T", -1.68, .902, .035, (.035, .075, .048, 1), TextNode.ACenter)
        self.label("TOUCHLINE", -1.59, .952, .025, PALETTE["text"])
        self.label("CAREER MODE", -1.59, .911, .0115, PALETTE["muted"])

        club = self.state.current_club if self.state and self.state.current_club else "Independent"
        role = self.state.current_job_title if self.state else "Career applicant"
        season = getattr(self.state, "season", "") if self.state else ""
        crest = "".join(part[:1] for part in club.split()[:2]).upper() or "FC"
        self.panel(-.72, .925, .105, .105, (.88, .92, .90, 1))
        self.label(crest, -.72, .904, .020, (.07, .17, .13, 1), TextNode.ACenter)
        self.label(club, -.62, .948, .021, PALETTE["text"])
        self.label(f"{role}  ·  {season}" if season else role, -.62, .908, .0115, PALETTE["muted"])
        self.label(self.state.current_date if self.state else "", 1.10, .944, .017,
                   PALETTE["text"], TextNode.ARight)
        self.button("OFFICE", 1.48, .944, self.close_screen, .34, .067,
                    PALETTE["panel2"], PALETTE["text"], .016)

        # Page heading and a simple pitch-green marker.
        self.label(title, -.82, .735, .047, PALETTE["text"])
        if subtitle:
            self.label(subtitle, -.81, .620, .017, PALETTE["muted"], wordwrap=91)
        self.panel(-.80, .575, .30, .012, PALETTE["accent"])

        # Grouped navigation. Each destination remains one click away, but the
        # section labels make the information architecture easier to scan.
        groups = [
            ("CLUB", [("overview", "Overview")]),
            ("SQUAD", [("academy", "Academy"), ("youth_scouting", "Scouting network"),
                       ("youth_xi", "Youth team"), ("youth_pathways", "Player pathways"),
                       ("youth_history", "Player history")]),
            ("MATCHES", [("youth_matches", "Youth league"), ("matchday", "Match centre"),
                          ("calendar", "Calendar")]),
            ("CAREER", [("vacancies", "Career roles"), ("inbox", "Inbox"),
                         ("task", "Assignments")]),
        ]
        z = .665
        for group_name, items in groups:
            self.label(group_name, -1.62, z, .0125, PALETTE["muted"])
            z -= .082
            for tab, name in items:
                selected = self.ui_tab == tab
                if selected:
                    self.panel(-1.385, z, .505, .074, (.105, .245, .167, 1))
                    self.panel(-1.625, z, .010, .074, PALETTE["accent"])
                self.button(name, -1.385, z, lambda t=tab: self.show_laptop(t),
                            .485, .069,
                            (.105, .245, .167, 1) if selected else PALETTE["nav"],
                            PALETTE["text"] if selected else PALETTE["muted"], .015)
                z -= .087
            z -= .018

        # Persistent manager identity footer in the rail.
        self.panel(-1.385, -.822, .505, .145, (.073, .111, .142, 1))
        profile = self.state.manager_name if self.state else "Manager"
        self.label(profile, -1.60, -.803, .0145, PALETTE["text"], wordwrap=24)
        self.label(f"DAY {getattr(self.state, 'day', 0):03d}  ·  PROFILE", -1.60, -.857,
                   .0115, PALETTE["gold"])

        # Small workspace footer; reinforces that actions happen in the club UI.
        self.label("TOUCHLINE  /  CLUB WORKSPACE", 1.60, -.92, .0105,
                   PALETTE["muted"], TextNode.ARight)

    # ------------------------------- start menu ---------------------------
    def show_slots(self):
        self.mode="menu"; self.release_mouse(); self.clear_screen(); self.clear_hud()
        self._stop_sound(getattr(self, "ambient_sound", None), "rain_ambience.wav")
        self._stop_sound(getattr(self, "ring_sound", None), "phone_ring.wav")
        self._ring_audio_active=False

        # A clearer title hierarchy and three independent, generously spaced
        # career cards. All elements stay within the responsive screen root.
        self.panel(0,0,3.65,2.08,(.026,.034,.036,1))
        self.panel(0,.91,3.65,.17,(.043,.060,.059,1))
        self.panel(-1.68,.02,.025,1.82,PALETTE["accent"])
        self.label("TOUCHLINE   /   FOOTBALL CAREER",-1.55,.91,.027,PALETTE["accent"])
        self.label("The long way to the top",-1.54,.62,.091,PALETTE["text"])
        self.label("Three careers. One football world. Nothing is handed to you.",-1.52,.45,.031,PALETTE["muted"])
        self.panel(0,-.16,3.46,1.12,(.052,.068,.069,1))
        saved=set(self.save_manager.list_saves())
        for i in range(1,4):
            slot=f"career_{i}"; z=.20-(i-1)*.36
            self.panel(0,z,3.30,.315,(.074,.091,.090,1))
            try:
                if slot in saved:
                    s=self.save_manager.load(slot)
                    desc=f"{s.manager_name}  ·  {s.manager_country}  ·  {s.current_job_title or 'Seeking first opportunity'}"
                    action=lambda slot=slot:self.load_slot(slot)
                    c=PALETTE["accent"]; action_text="CONTINUE"
                else:
                    desc="Empty slot  ·  Begin at the bottom of the football world"
                    action=lambda slot=slot:self.new_slot(slot)
                    c=PALETTE["gold"]; action_text="NEW CAREER"
            except Exception:
                desc="Save needs attention  ·  Try to recover this career"
                action=lambda slot=slot:self.load_slot(slot)
                c=PALETTE["red"]; action_text="OPEN"
            self.label(f"CAREER  0{i}",-1.48,z+.038,.030,PALETTE["gold"])
            self.label(desc,-.78,z+.038,.026,PALETTE["text"],wordwrap=29)
            self.button(action_text,1.27,z,action,.54,.115,c,(.035,.045,.04,1) if c==PALETTE["accent"] else PALETTE["text"],.025)

        self.panel(0,-.91,3.46,.15,(.038,.050,.051,1))
        self.label(f"VERSION {APP_VERSION}  ·  PANDA3D EDITION",-1.50,-.93,.022,PALETTE["muted"])
        audio_status = ("SOUND READY" if self.audio_output_mode == "panda3d" else
                        "SOUND READY  ·  COMPATIBILITY MODE" if self.audio_output_mode.startswith("windows") else
                        "SOUND SYSTEM UNAVAILABLE")
        audio_color = PALETTE["green"] if self.audio_ready else PALETTE["gold"]
        self.label(audio_status,.38,-.93,.020,audio_color,TextNode.ARight)
        self.button("TEST AUDIO  ·  V",1.34,-.93,self.test_audio,.54,.085,PALETTE["panel2"],PALETTE["text"],.021)

    def new_slot(self, slot):
        self.active_slot=slot; self.mode="profile"; self.clear_screen(); self.clear_hud()
        # Final profile layout: larger type, clearer left-to-right reading order,
        # generous field spacing and a dedicated form column.
        self.panel(0,0,3.65,2.08,(.026,.034,.036,1))
        self.panel(0,.91,3.65,.17,(.043,.060,.059,1))
        self.panel(-1.68,.02,.025,1.82,PALETTE["accent"])
        self.label("CAREER SETUP  /  STEP 01 OF 01",-1.55,.91,.030,PALETTE["accent"])
        self.label("Create your manager",-1.54,.62,.094,PALETTE["text"])
        self.label("Your career begins with a name, a decision and one opportunity.",-1.52,.435,.032,PALETTE["muted"])

        self.panel(0,-.025,3.46,1.27,(.052,.068,.069,1))
        self.panel(-1.16,-.025,1.00,1.14,(.064,.081,.080,1))
        self.panel(-.60,-.025,.012,1.08,PALETTE["line"])
        self.panel(.54,-.025,2.20,1.14,(.064,.081,.080,1))

        self.label("THE LONG WAY UP",-1.55,.34,.028,PALETTE["gold"])
        self.label("Earn your\nplace.",-1.55,.055,.060,PALETTE["text"])
        self.label("No reputation.\nNo contacts.\nNo shortcuts.",-1.55,-.29,.030,PALETTE["muted"],wordwrap=18)
        self.label("YOUR FIRST CHAPTER",-1.55,-.52,.023,PALETTE["accent"])

        # Full name: label above a wide, left-aligned input.
        self.label("FULL NAME",-.43,.365,.032,PALETTE["gold"])
        self.name_entry=self.entry("Manager name",.56,.185,1.88,"")
        # Age and country sit in a balanced two-column row.
        self.label("AGE",-.43,-.035,.031,PALETTE["gold"])
        self.label("COUNTRY",.27,-.035,.031,PALETTE["gold"])
        self.age_entry=self.entry("24",-.13,-.215,.52,"24")
        self.country_entry=self.entry("Country",1.00,-.215,1.20,"")

        self.label("DIFFICULTY",-.43,-.48,.030,PALETTE["gold"])
        self.mode_choice="balanced"
        self.mode_description="BALANCED  ·  fair progression"
        self.mode_label=self.label(self.mode_description,.17,-.48,.028,PALETTE["text"])
        self.button("CHANGE",1.39,-.48,self.cycle_mode,.36,.10,PALETTE["panel2"],PALETTE["text"],.024)
        self.profile_error=self.label("",-.43,-.615,.027,PALETTE["red"],wordwrap=57)

        self.panel(0,-.83,3.46,.205,(.038,.050,.051,1))
        self.button("CANCEL",-.96,-.83,self.show_slots,.58,.13,PALETTE["panel2"],PALETTE["muted"],.029)
        self.button("CREATE CAREER  →",.91,-.83,self.create_profile,.98,.14,PALETTE["accent"],(.02,.055,.05,1),.036)

    def cycle_mode(self):
        modes=[("balanced","BALANCED  ·  fair progression"),
               ("challenging","CHALLENGING  ·  slower growth"),
               ("hardcore","HARDCORE  ·  unforgiving" )]
        i=next((i for i,x in enumerate(modes) if x[0]==self.mode_choice),0)
        self.mode_choice,self.mode_description=modes[(i+1)%len(modes)]
        self.mode_label["text"]=self.mode_description

    def create_profile(self):
        name=self.name_entry.get().strip(); country=self.country_entry.get().strip()
        try: age=int(self.age_entry.get().strip())
        except ValueError: age=0
        error=CareerService.validate_profile(name,age,country)
        if error:
            self.profile_error["text"]=error; return
        self.state=GameState(manager_name=name,manager_age=age,manager_country=country,game_mode=self.mode_choice)
        CareerService._event(self.state,"Career started","A new journey into professional football began.","milestone")
        self.save_state(); self.enter_office()

    def load_slot(self, slot):
        try:
            self.state=self.save_manager.load(slot); self.active_slot=slot
            self.tactic = getattr(self.state, "selected_tactic", "balanced")
            self.enter_office()
        except Exception as exc:
            self.clear_screen(); self.panel(0,0,2.8,1.0,PALETTE["bg"])
            self.label("COULD NOT LOAD CAREER",-1.2,.27,.045,PALETTE["red"])
            self.label(str(exc),-1.2,.06,.024,PALETTE["text"],wordwrap=55)
            self.button("BACK TO SLOTS",0,-.30,self.show_slots,.55,.10)

    def save_state(self):
        if self.state is not None and self.active_slot:
            try:
                self.save_manager.save(self.active_slot, self.state)
            except Exception:
                LOGGER.exception("Could not save career slot %s", self.active_slot)
                raise

    # ------------------------------- office HUD ---------------------------
    def enter_office(self):
        self.clear_screen(); self.mode="office"; self.velocity=Vec3(0,0,0)
        if self.state and self.state.current_job_id:
            if can_manage_academy(self.state):
                YouthAcademyService.ensure(self.state)
            WorldCalendar.ensure_schedule(self.state)
        self.camera.setPos(0,-4.35,OfficeScene.EYE_HEIGHT); self.camera.setHpr(0,0,0)
        self.look_pitch=0.0; self.camera_effect_roll=0.0; self.turn_impulse=0.0
        self.velocity=Vec3(0,0,0); self.step_distance_accum=0.0; self.walk_distance=0.0
        self.last_safe_xy=(0.0,-4.35); self.footstep_timer=0.0
        if self.ambient_sound and self.audio_output_mode == "panda3d":
            self.ambient_sound.play()
        self.restore_camera=None; self.pending_email_opening=None
        self.calendar_selected=self.state.current_date
        self.calendar_month_offset=0; self.task_round=0; self.task_score=0
        if self.tactic not in ("balanced", "press", "counter", "possession"):
            self.tactic = "balanced"
        self.instruction="Click inside the room to capture the mouse. Walk to the laptop and press E."
        self.refresh_hud(); self.release_mouse()

    def refresh_hud(self):
        self.clear_hud()
        if self.mode not in ("office", "transition"):
            return
        s = self.state
        name = s.manager_name if s else "Manager"
        role = (s.current_job_title or "Career applicant") if s else ""
        club = s.current_club if s and s.current_club else "Independent"
        # Compact manager dashboard in the upper-left. The stat bars are
        # deliberately restrained so they remain readable without obscuring
        # the first-person scene.
        self.hud_nodes.append(DirectFrame(
            parent=self.screen_root, frameColor=(.018, .022, .021, .83),
            frameSize=(-.91, .91, -.205, .205), pos=(-.91, 0, .765), relief=DGG.FLAT))
        def hud_label(text, pos, scale, colour, align=TextNode.ALeft):
            node = DirectLabel(parent=self.screen_root, text=text, text_fg=colour,
                               text_scale=scale, frameColor=(0, 0, 0, 0),
                               pos=pos, text_align=align, relief=DGG.FLAT)
            if self.ui_font:
                node["text_font"] = self.ui_font
            self.hud_nodes.append(node)
        hud_label(f"{name.upper()}  ·  {role.upper()}", (-1.76, 0, .925), .034,
                  (.91, .84, .69, 1))
        hud_label(f"{club}  /  {s.current_date if s else ''}", (-1.76, 0, .855), .029,
                  (.78, .81, .76, 1))
        if s:
            stats = [("REP", s.reputation, (.70, .57, .39, 1), s.reputation),
                     ("XP", s.experience, (.57, .62, .70, 1), min(100, s.experience)),
                     ("POP", s.popularity, (.46, .66, .57, 1), s.popularity),
                     ("MOR", s.morale, (.73, .67, .48, 1), s.morale),
                     ("FIT", 100 - s.fatigue, (.54, .66, .72, 1), 100 - s.fatigue)]
            for index, (label, value, colour, fill_value) in enumerate(stats):
                x = -1.75 + index * .335
                hud_label(f"{label} {max(0, int(value))}", (x, 0, .790), .024,
                          (.83, .83, .78, 1))
                back = DirectFrame(parent=self.screen_root, frameColor=(.15, .16, .15, .95),
                                   frameSize=(0, .255, 0, .029), pos=(x, 0, .746), relief=DGG.FLAT)
                self.hud_nodes.append(back)
                front_width = .255 * max(0.0, min(100.0, float(fill_value))) / 100.0
                if front_width > 0:
                    front = DirectFrame(parent=self.screen_root, frameColor=colour,
                                        frameSize=(0, front_width, 0, .024),
                                        pos=(x, 0, .746), relief=DGG.FLAT)
                    self.hud_nodes.append(front)
        hud_label("+", (0, 0, 0), .022, (.90, .86, .73, .8), TextNode.ACenter)
        if self.instruction:
            hud_label(self.instruction, (0, 0, -.91), .031,
                      (.98, .95, .87, 1), TextNode.ACenter)
        if s and s.pending_call_id:
            hud_label("INCOMING CALL  ·  PHONE IS RINGING", (1.20, 0, .88), .024,
                      (1, .52, .38, 1), TextNode.ACenter)

    def refresh_interaction_hint(self):
        if self.mode != "office": return
        nearby=self._nearest_interactable()
        if nearby != self.interaction_name:
            self.interaction_name=nearby
            if nearby:
                self.instruction=f"E  ·  INTERACT WITH {nearby.upper()}"
            else:
                self.instruction="WASD move  ·  Mouse look  ·  E interact  ·  Esc release mouse"
            self.refresh_hud()

    # -------------------------------- laptop -------------------------------
    def show_laptop(self, tab="overview"):
        self.mode="laptop"; self.ui_tab=tab
        if tab in ("academy", "youth_pathways", "youth_scouting", "youth_history") and can_manage_academy(self.state):
            YouthAcademyService.ensure(self.state)
            YouthCompetitionService.ensure_schedule(self.state)
            YouthScoutingService.ensure(self.state)
        if tab in ("youth_matches", "youth_xi", "youth_pathways"):
            YouthCompetitionService.ensure_schedule(self.state)
        if tab in ("youth_pathways", "youth_history"):
            YouthPathwayService.ensure(self.state)
        titles={"overview":"Club overview","academy":"Youth academy","youth_scouting":"Scouting network","youth_history":"Player history","youth_matches":"Youth league","youth_xi":"Youth team selection","youth_pathways":"Player pathways","vacancies":"Club vacancies","inbox":"Inbox",
                "task":"Assignments","calendar":"Career calendar","matchday":"Matchday control"}
        subtitles={"overview":"Your club, your work, your next step.","academy":"Develop prospects. Prepare them for senior football.","youth_scouting":"Find new talent, commission reports and invite prospects to trial.","youth_history":"A complete record of training, matches, recruitment and career decisions.","youth_matches":"Fixtures, results and the academy league table.","youth_xi":"Choose the eleven who represent your academy.","youth_pathways":"Senior training, loans, contracts and progression plans.","vacancies":"Entry-level opportunities across Europe",
                   "inbox":"Club correspondence and career updates","task":"Practical work is how you build a reputation",
                   "calendar":"Fixtures, expected replies and career deadlines","matchday":"Tactical decisions and the result simulator"}
        self._screen_background(titles.get(tab,"Your workspace"),subtitles.get(tab,""))
        if tab=="overview": self._draw_overview()
        elif tab=="academy": self._draw_academy()
        elif tab=="youth_scouting": self._draw_youth_scouting()
        elif tab=="youth_history": self._draw_youth_history()
        elif tab=="youth_matches": self._draw_youth_matches()
        elif tab=="youth_xi": self._draw_youth_team_sheet()
        elif tab=="youth_pathways": self._draw_youth_pathways()
        elif tab=="vacancies": self._draw_vacancies()
        elif tab=="inbox": self._draw_inbox()
        elif tab=="task": self._draw_task()
        elif tab=="calendar": self._draw_calendar()
        elif tab=="matchday": self._draw_matchday()
        self.mode="laptop"

    # ---------------------------- youth academy ---------------------------
    def _draw_academy(self):
        s = self.state
        if not can_view_academy(s):
            self.panel(.31, -.02, 2.55, 1.28, PALETTE["panel"])
            self.label("ACADEMY ACCESS NOT YET AVAILABLE", -.78, .31, .028, PALETTE["gold"])
            self.label("Youth squad management is part of the Youth Coach career path.",
                       -.78, .13, .020, PALETTE["text"], wordwrap=70)
            self.button("VIEW AVAILABLE ROLES", .38, -.24, lambda: self.show_laptop("vacancies"),
                        .72, .082, PALETTE["accent"], (.025,.06,.04,1), .017)
            return
        if not s.youth_squad:
            self.panel(.31, -.02, 2.55, 1.28, PALETTE["panel"])
            self.label("NO ACADEMY SQUAD ASSIGNED", -.78, .31, .028, PALETTE["gold"])
            self.label("Your role can review academy reports, but a managed U18 squad has not been created.",
                       -.78, .13, .020, PALETTE["muted"], wordwrap=72)
            return

        overview = YouthAcademyService.overview(s)
        YouthCompetitionService.ensure_schedule(s)
        self.button("YOUTH FIXTURES  →", 1.18, .535,
                    lambda: self.show_laptop("youth_matches"), .66, .066,
                    PALETTE["accent"], (.025,.06,.04,1), .014)
        self.button("PLAYER PATHWAYS  →", 1.18, .455,
                    lambda: self.show_laptop("youth_pathways"), .66, .066,
                    PALETTE["panel2"], PALETTE["gold"], .014)
        self.button("SCOUTING NETWORK  →", 1.18, .375,
                    lambda: self.show_laptop("youth_scouting"), .66, .066,
                    PALETTE["panel2"], PALETTE["text"], .014)
        self.button("PLAYER HISTORY  →", 1.18, .295,
                    lambda: self.show_laptop("youth_history"), .66, .066,
                    PALETTE["panel2"], PALETTE["text"], .014)

        players = sorted(s.youth_squad,
                         key=lambda p: (p.get("status") != "academy", -int(p.get("overall", 0))))
        active = [p for p in players if p.get("status", "academy") == "academy"]
        selected = next((p for p in players if p.get("id") == self.selected_youth_player_id), None)
        if selected is None and active:
            selected = active[0]
            self.selected_youth_player_id = selected.get("id")

        # Left: a clean roster register.
        self.panel(-.43, -.06, 1.25, 1.35, PALETTE["panel"])
        self.label(s.youth_team_name or "ACADEMY SQUAD", -.92, .515, .016, PALETTE["gold"])
        self.label(f"{overview['players']} active  ·  {overview['promoted']} promoted",
                   -.92, .425, .0125, PALETTE["muted"])
        self.label(f"AVG OVR  {overview['average_ability']}     POT  {overview['average_potential']}     FIT  {overview['average_fitness']}%",
                   -.92, .345, .0115, PALETTE["muted"])
        for index, player in enumerate(players[:24]):
            col, row = divmod(index, 12)
            x = -.72 + col*.57
            z = .235 - row*.082
            status = player.get("status", "academy")
            marker = "SEN" if status == "promoted" else "LOAN" if status == "loaned" else ""
            surname = player.get("name", "Prospect").split()[-1][:8].upper()
            chosen = bool(selected and player.get("id") == selected.get("id"))
            caption = f"{player.get('position','CM')}  {int(player.get('overall',40)):02d}  {surname}"
            self.button(caption, x, z, lambda pid=player.get("id"): self.select_youth_player(pid),
                        .535, .063, (.15,.29,.23,1) if chosen else PALETTE["panel2"],
                        PALETTE["text"] if chosen else PALETTE["muted"], .0125)
            if marker:
                self.label(marker, x+.20, z-.035, .0085, PALETTE["gold"])
        last_session = next((item for item in reversed(s.youth_history) if item.get("kind") == "training"), None)
        if last_session:
            self.label(f"LAST SESSION  ·  {last_session.get('date','')}  ·  {last_session.get('players_trained',0)} trained",
                       -.92, -.585, .0105, PALETTE["muted"])
        if self.youth_notice:
            self.label(self.youth_notice, -.92, -.665, .0105, PALETTE["accent"], wordwrap=55)

        # Right: player profile.
        self.panel(1.00, .045, 1.35, .99, PALETTE["panel"])
        if selected:
            name = selected.get("name", "Academy prospect")
            initials = "".join(part[:1] for part in name.split()[:2]).upper() or "—"
            self.panel(.48, .385, .26, .26, (.12,.20,.22,1))
            self.label(initials, .48, .355, .030, PALETTE["accent"], TextNode.ACenter)
            self.label("PLAYER PROFILE", .68, .49, .0115, PALETTE["accent"])
            self.label(name, .68, .385, .025, PALETTE["text"], wordwrap=34)
            self.label(f"AGE {selected.get('age',17)}  ·  {selected.get('position','CM')}  ·  {selected.get('preferred_foot','Right').upper()} FOOT",
                       .68, .295, .0105, PALETTE["muted"], wordwrap=48)
            self.label(str(selected.get("overall",40)), 1.60, .385, .043, PALETTE["gold"], TextNode.ACenter)
            self.label(f"POT {selected.get('potential',60)}", 1.60, .31, .0105, PALETTE["muted"], TextNode.ACenter)
            self.label(f"TECH  {selected.get('technical',40)}   PHYS  {selected.get('physical',40)}   MENTAL  {selected.get('mental',40)}",
                       .48, .18, .0115, PALETTE["text"], wordwrap=62)
            attrs = selected.get("attributes", {}) or {}
            for index, (caption, key) in enumerate((("PASSING","passing"),("FINISHING","finishing"),
                                                     ("PACE","pace"),("DECISIONS","decisions"))):
                col, row = index % 2, index // 2
                x = .48 + col*.62
                z = .075 - row*.095
                value = int(attrs.get(key, 40))
                self.label(f"{caption}  {value}", x, z, .0095, PALETTE["muted"])
                self.panel(x+.24, z-.035, .48, .014, (.15,.19,.20,1))
                fill = max(.02, min(1.0, value/100))
                self.panel(x+.24-.24+.48*fill/2, z-.035, .48*fill, .014,
                           PALETTE["accent"] if value >= 60 else PALETTE["gold"])
            progress = min(100, int(float(selected.get("development_xp",0))))
            self.label(f"DEVELOPMENT  {progress}%   ·   {int(selected.get('fitness',75))}% FIT",
                       .48, -.145, .0105, PALETTE["gold"])
            self.panel(1.05, -.205, 1.05, .016, (.15,.19,.20,1))
            if progress:
                self.panel(.525 + 1.05*progress/200, -.205, 1.05*progress/100, .016, PALETTE["accent"])
            plan = FOCUS_LABELS.get(selected.get("individual_focus","technical"),"Technical")
            self.label(f"INDIVIDUAL PLAN  ·  {plan.upper()}", .48, -.255, .0105, PALETTE["muted"])
            if can_manage_academy(s) and selected.get("status","academy") == "academy":
                self.button("CHANGE DEVELOPMENT PLAN", .77, -.355, self.cycle_youth_player_focus,
                            .72, .061, PALETTE["panel2"], PALETTE["text"], .0105)
                self.button("RECOMMEND FOR SENIORS", 1.43, -.355, self.recommend_youth_player,
                            .58, .061, PALETTE["gold"], (.065,.055,.03,1), .0095)
            elif selected.get("status") == "promoted":
                self.label("PROMOTED TO SENIOR SQUAD", .48, -.355, .011, PALETTE["green"])
            self.button("VIEW FULL PLAYER HISTORY", 1.00, -.455,
                        lambda pid=selected.get("id"): self.open_player_history(pid),
                        .72, .058, PALETTE["panel2"], PALETTE["text"], .0105)
        else:
            self.label("Select a prospect to inspect their development profile.", .48, .22, .018,
                       PALETTE["muted"], wordwrap=36)

        # Academy-wide training plan.
        self.panel(1.00, -.665, 1.35, .31, PALETTE["panel2"])
        focus = s.youth_training.get("team_focus", "technical") if s.youth_training else "technical"
        intensity = s.youth_training.get("intensity", "balanced") if s.youth_training else "balanced"
        self.label(f"TEAM TRAINING  ·  {FOCUS_LABELS.get(focus,'Technical')}", .48, -.575, .0105, PALETTE["gold"])
        self.button("FOCUS", .63, -.675, self.cycle_youth_team_focus, .30, .052,
                    PALETTE["panel"], PALETTE["text"], .0105)
        self.button(intensity.upper(), 1.04, -.675, self.cycle_youth_intensity, .40, .052,
                    PALETTE["panel"], PALETTE["gold"], .0105)
        if can_manage_academy(s):
            cooldown = int(s.youth_training.get("cooldown_until_day",0))-int(s.day)
            caption = "RUN TRAINING SESSION" if cooldown <= 0 else f"RECOVERY  ·  {cooldown} DAY(S)"
            self.button(caption, 1.00, -.775, self.run_youth_training, .84, .064,
                        PALETTE["accent"] if cooldown <= 0 else PALETTE["panel"],
                        (.025,.06,.04,1) if cooldown <= 0 else PALETTE["muted"], .0105)
        else:
            self.label("ACADEMY REPORTING VIEW", .48, -.775, .0105, PALETTE["muted"])
    def _draw_youth_scouting(self):
        s = self.state
        if not can_manage_academy(s):
            self.panel(.31, -.02, 2.55, 1.28, PALETTE["panel"])
            self.label("SCOUTING NETWORK ACCESS RESTRICTED", -.78, .31, .028, PALETTE["gold"])
            self.label("External youth recruitment is managed by Youth Coaches and academy staff.",
                       -.78, .13, .020, PALETTE["muted"], wordwrap=70)
            return
        YouthScoutingService.ensure(s)
        reports = YouthScoutingService.reports(s)
        prospects = YouthScoutingService.prospects(s)
        self.panel(-.34, -.04, 1.22, 1.28, PALETTE["panel"])
        self.panel(1.02, -.04, 1.15, 1.28, PALETTE["panel"])
        self.label("ACADEMY RECRUITMENT", -.84, .49, .019, PALETTE["gold"])
        self.label(f"BUDGET  ·  {int(getattr(s, 'youth_budget', 0)):,}", -.84, .395, .017, PALETTE["accent"])
        cooldown = max(0, int(getattr(s, "youth_scouting_cooldown_until_day", 0)) - int(s.day))
        self.label(f"SCOUT NETWORK  ·  {cooldown} DAY(S) TO NEXT ASSIGNMENT" if cooldown else "SCOUT NETWORK  ·  READY",
                   -.84, .305, .0115, PALETTE["muted"], wordwrap=73)
        self.label("COMMISSION A REPORT", -.84, .205, .014, PALETTE["text"])
        # Region cost and turnaround are transparent before the user commits.
        region_buttons = tuple(
            (f"{key.upper()}  ·  £{settings['cost']:,}  ·  {settings['days']}D", key, x)
            for key, settings, x in (
                ("local", YOUTH_SCOUT_REGIONS["local"], -.54),
                ("national", YOUTH_SCOUT_REGIONS["national"], .16),
                ("international", YOUTH_SCOUT_REGIONS["international"], .90),
            )
        )
        for caption, region, x in region_buttons:
            self.button(caption, x, .105, lambda r=region: self.commission_youth_report(r),
                        .66 if region != "international" else .78, .060,
                        PALETTE["accent"] if region == "local" else PALETTE["panel2"],
                        (.02,.05,.04,1) if region == "local" else PALETTE["text"], .0095)
        active_assignments = [a for a in s.youth_scout_assignments if a.get("status") == "pending"]
        if active_assignments:
            self.label("REPORTS IN PROGRESS", -.84, -.005, .013, PALETTE["gold"])
            for idx, assignment in enumerate(active_assignments[:2]):
                left = max(0, int(assignment.get("response_day", s.day)) - int(s.day))
                self.label(f"{assignment.get('region_label','Scout report')}  ·  DUE IN {left} DAY(S)",
                           -.84, -.075 - idx*.052, .0115, PALETTE["muted"], wordwrap=75)
        candidates = list(reversed(prospects))
        page_size = 8
        page_count = max(1, (len(candidates) + page_size - 1) // page_size)
        self.youth_scout_page = max(0, min(int(self.youth_scout_page), page_count - 1))
        selected = next((p for p in candidates if p.get("id") == self.selected_scouting_prospect_id), None)
        if selected is None and candidates:
            page_start = self.youth_scout_page * page_size
            selected = candidates[min(page_start, len(candidates) - 1)]
            self.selected_scouting_prospect_id = selected.get("id")
        if selected is not None:
            selected_index = next((i for i, p in enumerate(candidates) if p.get("id") == selected.get("id")), 0)
            self.youth_scout_page = selected_index // page_size
        self.label("IDENTIFIED PROSPECTS", -.84, -.22, .014, PALETTE["gold"])
        self.label(f"PAGE {self.youth_scout_page + 1} / {page_count}  ·  {len(candidates)} PROSPECTS",
                   -.20, -.22, .0095, PALETTE["muted"], TextNode.ACenter)
        if page_count > 1:
            self.button("‹", -.57, -.22, lambda: self.change_youth_scout_page(-1),
                        .15, .045, PALETTE["panel2"], PALETTE["text"], .014)
            self.button("›", .18, -.22, lambda: self.change_youth_scout_page(1),
                        .15, .045, PALETTE["panel2"], PALETTE["text"], .014)
        if not candidates:
            self.label("No completed reports yet. Commission a regional report to begin recruitment.",
                       -.84, -.36, .014, PALETTE["muted"], wordwrap=66)
        visible_candidates = candidates[self.youth_scout_page * page_size:(self.youth_scout_page + 1) * page_size]
        for index, candidate in enumerate(visible_candidates):
            z = -.31 - index*.067
            is_selected = candidate.get("id") == self.selected_scouting_prospect_id
            status = candidate.get("status", "identified").replace("_", " ").upper()
            caption = f"{candidate.get('position','CM')}  {candidate.get('overall',40):02d}  {candidate.get('name','Prospect')[:19]}"
            self.button(caption, -.47, z, lambda cid=candidate.get("id"): self.select_scouting_prospect(cid),
                        .98, .052, (.15,.29,.23,1) if is_selected else PALETTE["panel2"],
                        PALETTE["text"] if is_selected else PALETTE["muted"], .0105)
            self.label(status[:11], .17, z-.027, .0085, PALETTE["green"] if status == "SIGNED" else PALETTE["muted"], TextNode.ACenter)
        self.label("SCOUT REPORT", .53, .47, .019, PALETTE["accent"])
        if selected:
            self.label(selected.get("name", "Prospect"), .53, .345, .025, PALETTE["text"], wordwrap=36)
            self.label(f"AGE {selected.get('age')}  ·  {selected.get('position')}  ·  {selected.get('preferred_foot')} FOOT",
                       .53, .245, .0115, PALETTE["muted"], wordwrap=48)
            self.label(f"CURRENT ABILITY  {selected.get('overall',40)}", .53, .135, .013, PALETTE["text"])
            self.label(f"ESTIMATED POTENTIAL  {selected.get('potential_estimate_low','—')}–{selected.get('potential_estimate_high','—')}",
                       .53, .055, .012, PALETTE["gold"], wordwrap=43)
            self.label(f"SCOUT CONFIDENCE  {selected.get('scout_confidence',0)}%", .53, -.035, .012, PALETTE["muted"])
            self.label(f"ORIGIN  ·  {selected.get('origin','Regional network')}", .53, -.115, .011, PALETTE["muted"], wordwrap=44)
            self.label(f"REPORT  ·  {selected.get('report_id','—')}", .53, -.205, .0095, PALETTE["muted"], wordwrap=45)
            status = selected.get("status", "identified")
            if status == "identified":
                self.button("INVITE TO THREE-DAY TRIAL", .91, -.365,
                            self.invite_scouted_prospect, .75, .075,
                            PALETTE["accent"], (.02,.05,.04,1), .012)
                self.button("PASS", 1.65, -.365, self.pass_on_scouted_prospect,
                            .28, .075, PALETTE["panel2"], PALETTE["muted"], .012)
                self.label("Potential is an estimate until the trial assessment is complete.",
                           .53, -.475, .0105, PALETTE["muted"], wordwrap=45)
            elif status == "signed":
                self.label("SIGNED  ·  ADDED TO ACADEMY SQUAD", .53, -.375, .012, PALETTE["green"], wordwrap=43)
            elif status in ("trial_pending",):
                trial = next((t for t in s.youth_trial_invites if t.get("candidate_id") == selected.get("id") and t.get("status") == "pending"), None)
                days = max(0, int((trial or {}).get("response_day", s.day))-int(s.day))
                self.label(f"TRIAL DECISION PENDING  ·  {days} DAY(S)", .53, -.375, .0115, PALETTE["gold"], wordwrap=44)
            else:
                self.label(f"RECRUITMENT STATUS  ·  {status.upper()}", .53, -.375, .0115, PALETTE["muted"], wordwrap=44)
        else:
            self.label("Select an identified prospect to review the scouting assessment.",
                       .53, .20, .016, PALETTE["muted"], wordwrap=43)
        if self.youth_scouting_notice:
            self.label(self.youth_scouting_notice, .53, -.64, .011, PALETTE["accent"], wordwrap=48)
        self.label("TRIAL COST  ·  350  /  MAX ACADEMY REGISTRATION  ·  24 PLAYERS", .53, -.81,
                   .0095, PALETTE["muted"], wordwrap=52)

    def _draw_youth_history(self):
        s = self.state
        if not can_view_academy(s) or not getattr(s, "youth_squad", None):
            self.panel(.31, -.02, 2.55, 1.28, PALETTE["panel"])
            self.label("PLAYER HISTORY UNAVAILABLE", -.78, .31, .028, PALETTE["gold"])
            self.label("A managed academy squad is required to inspect youth player histories.",
                       -.78, .13, .020, PALETTE["muted"], wordwrap=70)
            return
        from football_manager.core.youth_history import record_player_history
        players = sorted(s.youth_squad, key=lambda p: (p.get("status") != "academy", -int(p.get("overall", 0))))
        selected = next((p for p in players if p.get("id") == self.selected_history_player_id), None)
        if selected is None:
            selected = next((p for p in players if p.get("id") == self.selected_youth_player_id), players[0] if players else None)
            self.selected_history_player_id = selected.get("id") if selected else None
        self.panel(-.46, -.045, 1.12, 1.30, PALETTE["panel"])
        self.panel(1.00, -.045, 1.34, 1.30, PALETTE["panel"])
        self.label("ACADEMY REGISTER", -.91, .48, .015, PALETTE["gold"])
        for idx, player in enumerate(players[:24]):
            col, row = divmod(idx, 12)
            x = -.74 + col*.55
            z = .34 - row*.083
            active = selected and selected.get("id") == player.get("id")
            caption = f"{player.get('position','CM')}  {int(player.get('overall',40)):02d}  {player.get('name','Prospect').split()[-1][:8]}"
            self.button(caption, x, z, lambda pid=player.get("id"): self.select_history_player(pid),
                        .51, .060, (.15,.29,.23,1) if active else PALETTE["panel2"],
                        PALETTE["text"] if active else PALETTE["muted"], .0105)
        if selected:
            history = list(selected.get("career_history", []))
            self.label("PLAYER CAREER TIMELINE", .40, .47, .019, PALETTE["accent"])
            self.label(selected.get("name", "Academy prospect"), .40, .35, .027, PALETTE["text"], wordwrap=38)
            self.label(f"AGE {selected.get('age',17)}  ·  {selected.get('position','CM')}  ·  OVR {selected.get('overall',40)}  ·  POT {selected.get('potential',60)}",
                       .40, .25, .0115, PALETTE["muted"], wordwrap=54)
            self.label(f"APPS {selected.get('youth_appearances',0)}  ·  GOALS {selected.get('youth_goals',0)}  ·  ASSISTS {selected.get('youth_assists',0)}  ·  AVG {float(selected.get('youth_average_rating',0)):.2f}",
                       .40, .16, .011, PALETTE["gold"], wordwrap=58)
            if not history:
                self.label("No recorded milestones yet. Training and match events will appear here.",
                           .40, -.03, .014, PALETTE["muted"], wordwrap=52)
            for idx, event in enumerate(reversed(history[-9:])):
                z = .055 - idx*.095
                self.panel(1.02, z-.025, .012, .073, PALETTE["accent"])
                date_text = event.get("date", "")
                self.label(f"{date_text}  ·  {event.get('title','Career event')}", .45, z,
                           .011, PALETTE["text"], wordwrap=65)
                self.label(event.get("detail", ""), .45, z-.042, .0095,
                           PALETTE["muted"], wordwrap=70)
            self.button("PLAYER PATHWAYS", 1.00, -.825,
                        lambda: self.open_youth_pathways(selected.get("id")), .70, .064,
                        PALETTE["panel2"], PALETTE["text"], .011)
        self.button("BACK TO ACADEMY", -.46, -.825, lambda: self.show_laptop("academy"),
                    .67, .064, PALETTE["panel2"], PALETTE["text"], .011)

    def select_scouting_prospect(self, candidate_id):
        self.selected_scouting_prospect_id = candidate_id
        candidates = list(reversed(YouthScoutingService.prospects(self.state)))
        index = next((i for i, p in enumerate(candidates) if p.get("id") == candidate_id), 0)
        self.youth_scout_page = index // 8
        self.youth_scouting_notice = ""
        self.show_laptop("youth_scouting")

    def change_youth_scout_page(self, delta):
        candidates = YouthScoutingService.prospects(self.state)
        page_count = max(1, (len(candidates) + 7) // 8)
        self.youth_scout_page = max(0, min(page_count - 1, int(self.youth_scout_page) + int(delta)))
        self.selected_scouting_prospect_id = None
        self.show_laptop("youth_scouting")

    def commission_youth_report(self, region):
        result = YouthScoutingService.commission_report(self.state, region)
        self.youth_scouting_notice = result.get("message", "")
        self.save_state()
        self.show_laptop("youth_scouting")

    def invite_scouted_prospect(self):
        result = YouthScoutingService.invite_to_trial(self.state, self.selected_scouting_prospect_id)
        self.youth_scouting_notice = result.get("message", "")
        self.save_state()
        self.show_laptop("youth_scouting")

    def pass_on_scouted_prospect(self):
        result = YouthScoutingService.pass_on_prospect(self.state, self.selected_scouting_prospect_id)
        self.youth_scouting_notice = result.get("message", "")
        self.save_state()
        self.show_laptop("youth_scouting")

    def select_history_player(self, player_id):
        self.selected_history_player_id = player_id
        self.selected_youth_player_id = player_id
        self.show_laptop("youth_history")

    def open_player_history(self, player_id):
        self.selected_history_player_id = player_id
        self.selected_youth_player_id = player_id
        self.show_laptop("youth_history")

    def open_youth_pathways(self, player_id):
        self.selected_youth_player_id = player_id
        self.show_laptop("youth_pathways")

    def _draw_youth_pathways(self):
        s = self.state
        if not can_view_academy(s) or not getattr(s, "youth_squad", None):
            self.panel(.31, -.02, 2.55, 1.28, PALETTE["panel"])
            self.label("PLAYER PATHWAYS UNAVAILABLE", -.78, .31, .028, PALETTE["gold"])
            self.label("A youth academy or senior coaching appointment is required to manage development opportunities.",
                       -.78, .13, .020, PALETTE["text"], wordwrap=70)
            self.button("OPEN YOUTH ACADEMY", .36, -.24, lambda: self.show_laptop("academy"),
                        .70, .082, PALETTE["accent"], (.025, .06, .04, 1), .017)
            return
        YouthPathwayService.ensure(s)
        self.button("← ACADEMY", -.82, .535, lambda: self.show_laptop("academy"),
                    .40, .060, PALETTE["panel2"], PALETTE["text"], .014)
        players = sorted(s.youth_squad,
                         key=lambda p: (p.get("status") != "academy", -int(p.get("overall", 0))))
        selected = next((p for p in players if p.get("id") == self.selected_youth_player_id), None)
        if selected is None and players:
            selected = players[0]
            self.selected_youth_player_id = selected.get("id")

        # Compact, readable squad register on the left.
        self.panel(-.44, -.055, 1.17, 1.34, PALETTE["panel"])
        self.label("ACADEMY REGISTER", -.92, .505, .015, PALETTE["gold"])
        self.label("SELECT A PROSPECT", -.92, .421, .012, PALETTE["muted"])
        for index, player in enumerate(players[:24]):
            col, row = divmod(index, 12)
            x = -.73 + col*.57
            z = .326 - row*.091
            status = player.get("status", "academy")
            marker = "LOAN" if status == "loaned" else "SEN" if status == "promoted" else "ACA"
            surname = player.get("name", "Prospect").split()[-1][:9].upper()
            selected_row = bool(selected and selected.get("id") == player.get("id"))
            text = f"{player.get('position','CM')}  {int(player.get('overall',40)):02d}  {surname}"
            self.button(text, x, z, lambda pid=player.get("id"): self.select_youth_pathway_player(pid),
                         .535, .067, (.15,.29,.23,1) if selected_row else PALETTE["panel2"],
                         PALETTE["text"] if selected_row else PALETTE["muted"], .013)
            self.label(marker, x-.245, z-.038, .0095, PALETTE["gold"] if marker != "ACA" else PALETTE["muted"])

        if not selected:
            self.label("No academy players available.", .26, .20, .021, PALETTE["muted"])
            return
        summary = YouthPathwayService.summary(s, selected["id"])
        # Main player profile, styled as a proper football data card.
        self.panel(.96, -.055, 1.56, 1.34, PALETTE["panel"])
        self.panel(.38, .365, .30, .30, (.12,.20,.22,1))
        initials = "".join(part[:1] for part in selected.get("name","").split()[:2]).upper() or "—"
        self.label(initials, .38, .335, .035, PALETTE["accent"], TextNode.ACenter)
        self.label("PLAYER PROFILE", .60, .505, .012, PALETTE["accent"])
        self.label(selected.get("name", "Academy prospect"), .60, .405, .030, PALETTE["text"], wordwrap=32)
        self.label(f"AGE {selected.get('age',17)}  ·  {selected.get('position','CM')}  ·  {selected.get('preferred_foot','Right').upper()} FOOT",
                   .60, .315, .012, PALETTE["muted"], wordwrap=54)
        self.label(str(selected.get("overall",40)), 1.60, .405, .047, PALETTE["gold"], TextNode.ACenter)
        self.label(f"POT {selected.get('potential',60)}", 1.60, .325, .012, PALETTE["muted"], TextNode.ACenter)

        # Core attributes, displayed as compact horizontal ratings.
        attrs = selected.get("attributes", {}) or {}
        bars = [
            ("TECHNICAL", selected.get("technical", attrs.get("first_touch",40))),
            ("PHYSICAL", selected.get("physical", attrs.get("pace",40))),
            ("MENTAL", selected.get("mental", attrs.get("decisions",40))),
            ("PASSING", attrs.get("passing",40)),
            ("FINISHING", attrs.get("finishing",40)),
            ("DECISIONS", attrs.get("decisions",40)),
        ]
        for index, (name, value) in enumerate(bars):
            col, row = index % 2, index // 2
            x = .30 + col*.72
            z = .205 - row*.145
            self.label(name, x, z, .0105, PALETTE["muted"])
            self.label(str(int(value)), x+.60, z, .0115, PALETTE["text"], TextNode.ARight)
            self.panel(x+.29, z-.047, .58, .018, (.15,.19,.20,1))
            fill = max(.02, min(1.0, float(value)/100))
            self.panel(x+.29-.29+.58*fill/2, z-.047, .58*fill, .018,
                       PALETTE["accent"] if int(value)>=60 else PALETTE["gold"])

        # Pathway target and progress.
        pathway_name = summary.get("label", "Academy graduate")
        stage = summary.get("stage", "foundation").replace("_"," ").upper()
        self.label(f"{pathway_name.upper()}  /  {stage}", .30, -.245, .013, PALETTE["gold"])
        self.label(summary.get("target", "Build consistency and readiness."), .30, -.325,
                   .0115, PALETTE["muted"], wordwrap=77)
        progress = max(0, min(100, int(summary.get("progress",0))))
        self.panel(.98, -.395, 1.28, .020, (.15,.19,.20,1))
        if progress:
            self.panel(.34 + 1.28*progress/200, -.395, 1.28*progress/100, .020, PALETTE["accent"])
        self.label(f"PATHWAY PROGRESS  {progress}%", .30, -.435, .011, PALETTE["muted"])

        # Clear two-column action grid.
        if can_manage_academy(s) and selected.get("status", "academy") == "academy":
            contract = summary.get("contract") or {}
            loan = summary.get("loans", [])[-1] if summary.get("loans") else {}
            training_caption = "SENIOR TRAINING ACTIVE" if summary.get("training_active") else "REQUEST FIRST-TEAM TRAINING"
            loan_caption = "LOAN PENDING / ACTIVE" if summary.get("pending_loan") else "PROPOSE SIX-WEEK LOAN"
            contract_caption = "CONTRACT ACTIVE" if contract.get("status") == "active" else (
                "CONTRACT PENDING" if summary.get("pending_contract") else "OFFER YOUTH CONTRACT")
            self.button("CHANGE DEVELOPMENT PATHWAY", .66, -.535, self.cycle_youth_pathway,
                        .69, .064, PALETTE["panel2"], PALETTE["text"], .0115)
            self.button(training_caption, 1.36, -.535, self.request_youth_training_invite,
                        .64, .064, PALETTE["accent"], (.025,.06,.04,1), .0105)
            self.button(loan_caption, .70, -.620, self.request_youth_loan,
                        .82, .064, PALETTE["panel2"], PALETTE["text"], .0115)
            self.button(contract_caption, 1.36, -.620, self.offer_youth_contract,
                        .64, .064, PALETTE["panel2"], PALETTE["gold"], .0105)
            self.button("RECOMMEND SENIOR PROMOTION", 1.08, -.715,
                        self.recommend_youth_from_pathways, .94, .064,
                        PALETTE["gold"], (.065,.055,.03,1), .0115)
        else:
            contract = summary.get("contract") or {}
            self.label(f"CONTRACT  ·  {contract.get('type','NONE').replace('_',' ').upper()} / {contract.get('status','—').upper()}",
                       .30, -.555, .013, PALETTE["gold"])
            if summary.get("training_active"):
                self.label("Currently attending first-team training.", .30, -.635, .013, PALETTE["green"])
        loan_list = summary.get("loans", [])
        if loan_list:
            loan = loan_list[-1]
            self.label(f"LOAN  ·  {loan.get('destination','—')}  ·  {loan.get('status','').upper()}  ·  APP {loan.get('appearances',0)}  ·  AVG {loan.get('average_rating',0):.2f}",
                       .30, -.805, .0105, PALETTE["muted"], wordwrap=77)
        if self.youth_pathway_notice:
            self.label(self.youth_pathway_notice, .30, -.87, .0105, PALETTE["accent"], wordwrap=77)
        self.label(f"ACADEMY BUDGET  ·  {int(getattr(s,'youth_budget',0)):,}", -.92, -.59, .0125, PALETTE["gold"])
    def select_youth_pathway_player(self, player_id):
        self.selected_youth_player_id = player_id
        self.youth_pathway_notice = ""
        self.show_laptop("youth_pathways")

    def cycle_youth_pathway(self):
        player = next((p for p in self.state.youth_squad if p.get("id") == self.selected_youth_player_id), None)
        if not player:
            return
        choices = list(PATHWAYS)
        current = player.get("development_pathway", choices[0])
        selected = choices[(choices.index(current) + 1) % len(choices)] if current in choices else choices[0]
        specialism = player.get("individual_focus") or "technical"
        result = YouthPathwayService.set_pathway(self.state, player["id"], selected, specialism)
        self.youth_pathway_notice = result.get("message", "")
        self.save_state(); self.show_laptop("youth_pathways")

    def request_youth_training_invite(self):
        if not self.selected_youth_player_id:
            return
        result = YouthPathwayService.request_first_team_invite(self.state, self.selected_youth_player_id)
        self.youth_pathway_notice = result.get("message", "")
        self.save_state(); self.show_laptop("youth_pathways")

    def request_youth_loan(self):
        if not self.selected_youth_player_id:
            return
        result = YouthPathwayService.request_loan(self.state, self.selected_youth_player_id, 42)
        self.youth_pathway_notice = result.get("message", "")
        self.save_state(); self.show_laptop("youth_pathways")

    def cycle_youth_contract_choice(self):
        self.youth_contract_choice = "youth_pro" if self.youth_contract_choice == "scholarship" else "scholarship"
        self.show_laptop("youth_pathways")

    def offer_youth_contract(self):
        if not self.selected_youth_player_id:
            return
        result = YouthPathwayService.offer_contract(self.state, self.selected_youth_player_id,
                                                    self.youth_contract_choice, 180)
        self.youth_pathway_notice = result.get("message", "")
        self.save_state(); self.show_laptop("youth_pathways")

    def recommend_youth_from_pathways(self):
        if not self.selected_youth_player_id:
            return
        result = YouthAcademyService.recommend_promotion(self.state, self.selected_youth_player_id)
        self.youth_pathway_notice = result.get("message", "")
        self.save_state(); self.show_laptop("youth_pathways")

    def _draw_youth_matches(self):
        s = self.state
        if not can_view_academy(s) or not getattr(s, "youth_squad", None):
            self.panel(.38, -.02, 2.58, 1.28, PALETTE["panel"])
            self.label("YOUTH COMPETITION UNAVAILABLE", -.72, .34, .030, PALETTE["gold"])
            self.label("A managed academy squad is required before youth fixtures can be scheduled.",
                       -.72, .12, .024, PALETTE["muted"], wordwrap=72)
            self.button("BACK TO ACADEMY", .40, -.34, lambda: self.show_laptop("academy"),
                        .68, .09, PALETTE["accent"], (.02, .05, .05, 1), .019)
            return
        YouthCompetitionService.ensure_schedule(s)
        overview = YouthCompetitionService.overview(s)
        self.button("← ACADEMY", -.73, .54, lambda: self.show_laptop("academy"),
                    .48, .065, PALETTE["panel2"], PALETTE["text"], .017)
        self.label(f"{s.youth_team_name.upper()}  ·  {s.youth_competition_season}", -.72, .39, .026, PALETTE["gold"])
        pos = overview.get("position") or "—"
        self.label(f"LEAGUE POSITION  {pos}     PLAYED  {overview['played']}     POINTS  {overview['points']}",
                   -.72, .29, .020, PALETTE["text"])

        # Full provisional league table. Eight clubs play a double round-robin.
        self.panel(-.33, -.12, 1.22, 1.25, PALETTE["panel"])
        self.label("U18 LEAGUE TABLE", -.83, .45, .021, PALETTE["accent"])
        self.label("CLUB", -.83, .345, .014, PALETTE["muted"])
        self.label("P  GD  PTS", -.02, .345, .013, PALETTE["muted"], TextNode.ARight)
        for i, row in enumerate(s.youth_standings[:8]):
            z = .245 - i * .088
            colour = PALETTE["gold"] if row.get("is_user") else PALETTE["text"]
            name = row.get("team", "Academy")
            if len(name) > 17:
                name = name[:16] + "…"
            self.label(f"{i+1:>2}. {name}", -.83, z, .015, colour)
            self.label(f"{row.get('played', 0):>2}  {row.get('goal_difference', 0):>3}  {row.get('points', 0):>3}",
                       -.02, z, .014, colour, TextNode.ARight)

        self.panel(1.02, .04, 1.15, .91, PALETTE["panel"])
        self.label("NEXT YOUTH FIXTURE", .55, .40, .019, PALETTE["accent"])
        upcoming = sorted((f for f in s.youth_fixtures if f.get("is_user_match") and not f.get("played")),
                          key=lambda f: f.get("date", "9999"))
        if upcoming:
            fixture = upcoming[0]
            home = fixture.get("home_id") == "".join(ch.lower() if ch.isalnum() else "_" for ch in s.youth_team_name).strip("_")
            opponent = fixture.get("away_team") if home else fixture.get("home_team")
            self.label(f"ROUND {fixture.get('round', 1)}", .55, .26, .016, PALETTE["muted"])
            self.label(f"{ 'VS' if home else 'AT' }  {opponent}", .55, .12, .023, PALETTE["text"], wordwrap=32)
            self.label(fixture.get("date", "TBC"), .55, -.015, .019, PALETTE["gold"])
        elif getattr(s, "youth_competition_completed", False):
            self.label("The youth league season is complete.", .55, .18, .019, PALETTE["gold"], wordwrap=31)
            self.label("Review the final table and start another cycle when ready.", .55, .06, .016, PALETTE["muted"], wordwrap=31)
        else:
            self.label("The next youth season is being prepared.", .55, .18, .019, PALETTE["muted"], wordwrap=31)

        self.panel(1.02, -.70, 1.15, .43, PALETTE["panel"])
        last = overview.get("last_match")
        if last:
            side = "vs" if last.get("home") else "at"
            self.label("LATEST RESULT", .55, -.57, .018, PALETTE["accent"])
            self.label(f"{side} {last.get('opponent', 'Academy')}", .55, -.67, .016, PALETTE["muted"], wordwrap=30)
            self.label(f"{last.get('score_for', 0)}-{last.get('score_against', 0)}  {last.get('result', '')}",
                       1.48, -.67, .022, PALETTE["gold"], TextNode.ARight)
        else:
            self.label("No youth matches played yet.", .55, -.64, .017, PALETTE["muted"])
        if getattr(s, "youth_competition_completed", False):
            self.button("START NEXT YOUTH SEASON", 1.02, -.82, self.start_next_youth_season,
                        .85, .075, PALETTE["gold"], (.07, .05, .025, 1), .016)
        else:
            self.button("EDIT STARTING XI", 1.02, -.82, lambda: self.show_laptop("youth_xi"),
                        .75, .075, PALETTE["accent"], (.02, .05, .05, 1), .018)
        if self.youth_competition_notice:
            self.label(self.youth_competition_notice, -.83, -.88, .015, PALETTE["gold"], wordwrap=65)

    def _draw_youth_team_sheet(self):
        s = self.state
        if not can_view_academy(s) or not getattr(s, "youth_squad", None):
            self.show_laptop("youth_matches")
            return
        YouthCompetitionService.ensure_schedule(s)
        starters = set((s.youth_team_sheet or {}).get("starters", []))
        players = sorted([p for p in s.youth_squad if p.get("status", "academy") == "academy"],
                         key=lambda p: (p.get("position") != "GK", -int(p.get("overall", 40))))
        self.button("← YOUTH LEAGUE", -.73, .54, lambda: self.show_laptop("youth_matches"),
                    .58, .065, PALETTE["panel2"], PALETTE["text"], .017)
        self.label(f"STARTING XI  ·  {len(starters)}/11 SELECTED", -.72, .39, .025, PALETTE["gold"])
        self.label("Select up to eleven fit players. Injured prospects cannot be selected.",
                   -.72, .29, .018, PALETTE["muted"])
        self.panel(-.34, -.12, 1.22, 1.20, PALETTE["panel"])
        self.panel(1.02, -.12, 1.15, 1.20, PALETTE["panel"])
        for index, player in enumerate(players):
            column = index // 9
            row = index % 9
            x = -.69 + column * .70
            z = .19 - row * .086
            is_selected = player.get("id") in starters
            injured = int(player.get("injury_days", 0)) > 0
            mark = "✓" if is_selected else "＋"
            caption = f"{mark} {player.get('position', 'CM')}  {player.get('overall', 40)}  {player.get('name', 'Prospect')[:13]}"
            if injured:
                caption = f"× {caption[2:]}  INJ"
            self.button(caption, x, z,
                        lambda pid=player.get("id"): self.toggle_youth_starter(pid),
                        .65, .065, PALETTE["accent"] if is_selected else PALETTE["panel2"],
                        (.02, .05, .05, 1) if is_selected else PALETTE["text"], .014)
        chosen = [p for p in players if p.get("id") in starters]
        self.label("SELECTED PLAYERS", .56, .40, .019, PALETTE["accent"])
        self.label(f"{len(chosen)} / 11", .56, .26, .036, PALETTE["gold"])
        if chosen:
            for i, player in enumerate(chosen[:11]):
                self.label(f"{i+1:>2}. {player.get('name', 'Prospect')}  ·  {player.get('position', 'CM')}",
                           .56, .13 - i * .067, .015, PALETTE["text"], wordwrap=38)
        tactics = s.youth_team_sheet
        self.label("TEAM TACTICS", .56, -.56, .016, PALETTE["accent"])
        self.button(f"{tactics.get('formation', '4-3-3')}  ↻", .58, -.64,
                    lambda: self.cycle_youth_tactic("formation"), .54, .065,
                    PALETTE["panel2"], PALETTE["text"], .014)
        self.button(f"{tactics.get('mentality', 'Balanced')}  ↻", 1.25, -.64,
                    lambda: self.cycle_youth_tactic("mentality"), .60, .065,
                    PALETTE["panel2"], PALETTE["text"], .014)
        self.button(f"{tactics.get('style', 'Balanced')}  ↻", .58, -.73,
                    lambda: self.cycle_youth_tactic("style"), .54, .065,
                    PALETTE["panel2"], PALETTE["text"], .014)
        self.button("AUTO SELECT XI", 1.25, -.73, self.auto_select_youth_xi,
                    .60, .065, PALETTE["gold"], (.07, .05, .025, 1), .014)
        if len(chosen) == 11:
            self.label("XI READY FOR THE NEXT FIXTURE", .56, -.81, .015, PALETTE["green"])
        else:
            self.label("Select exactly eleven players or use auto-select.", .56, -.81, .014, PALETTE["muted"], wordwrap=37)

    def start_next_youth_season(self):
        result = YouthCompetitionService.start_next_season(self.state)
        self.youth_competition_notice = result.get("message", "")
        self.save_state()
        self.show_laptop("youth_matches")

    def cycle_youth_tactic(self, key):
        result = YouthCompetitionService.cycle_tactic(self.state, key)
        self.youth_competition_notice = result.get("message", "")
        self.save_state()
        self.show_laptop("youth_xi")

    def toggle_youth_starter(self, player_id):
        result = YouthCompetitionService.toggle_starter(self.state, player_id)
        self.youth_competition_notice = result.get("message", "")
        self.save_state()
        self.show_laptop("youth_xi")

    def auto_select_youth_xi(self):
        result = YouthCompetitionService.auto_select_lineup(self.state)
        self.youth_competition_notice = result.get("message", "")
        self.save_state()
        self.show_laptop("youth_xi")

    def select_youth_player(self, player_id):
        self.selected_youth_player_id = player_id
        self.youth_notice = ""
        self.show_laptop("academy")

    def cycle_youth_team_focus(self):
        if not can_manage_academy(self.state):
            return
        current = self.state.youth_training.get("team_focus", "technical")
        choices = list(FOCUS_ATTRIBUTES)
        selected = choices[(choices.index(current) + 1) % len(choices)]
        result = YouthAcademyService.set_team_focus(self.state, selected)
        self.youth_notice = result["message"]
        self.save_state(); self.show_laptop("academy")

    def cycle_youth_intensity(self):
        if not can_manage_academy(self.state):
            return
        current = self.state.youth_training.get("intensity", "balanced")
        selected = INTENSITIES[(INTENSITIES.index(current) + 1) % len(INTENSITIES)]
        result = YouthAcademyService.set_intensity(self.state, selected)
        self.youth_notice = result["message"]
        self.save_state(); self.show_laptop("academy")

    def cycle_youth_player_focus(self):
        if not self.selected_youth_player_id:
            return
        player = next((p for p in self.state.youth_squad if p.get("id") == self.selected_youth_player_id), None)
        if not player:
            return
        current = player.get("individual_focus")
        choices = list(FOCUS_ATTRIBUTES)
        selected = choices[(choices.index(current) + 1) % len(choices)] if current in choices else choices[0]
        result = YouthAcademyService.set_individual_focus(self.state, player["id"], selected)
        self.youth_notice = result["message"]
        self.save_state(); self.show_laptop("academy")

    def run_youth_training(self):
        result = YouthAcademyService.conduct_training(self.state)
        self.youth_notice = result["message"]
        if result.get("status") == "completed":
            # A conducted academy session is a working day, so the same
            # career clock advances and any due club fixture is processed.
            CareerService.advance_days(self.state, 1)
            self.youth_notice += " One calendar day has passed."
            self.calendar_selected = self.state.current_date
        self.save_state(); self.show_laptop("academy")

    def recommend_youth_player(self):
        if not self.selected_youth_player_id:
            return
        result = YouthAcademyService.recommend_promotion(self.state, self.selected_youth_player_id)
        self.youth_notice = result["message"]
        self.save_state(); self.show_laptop("academy")

    def _draw_overview(self):
        s = self.state
        WorldCalendar.ensure_schedule(s)
        # Club identity hero.
        self.panel(.31, .205, 2.43, .48, (.070, .112, .137, 1))
        self.panel(-.69, .205, .34, .34, (.82, .86, .82, 1))
        crest = (s.current_club or "FC").strip().split()
        crest_text = "".join(part[:1] for part in crest[:2]).upper() or "FC"
        self.label(crest_text, -.69, .178, .035, (.08, .20, .15, 1), TextNode.ACenter)
        self.label("CLUB OVERVIEW  /  FIRST TEAM", -.43, .372, .014, PALETTE["accent"])
        self.label(s.current_club or "Your Football Career", -.43, .245, .040, PALETTE["text"])
        self.label(f"{s.current_job_title or 'Career applicant'}  ·  {s.season}  ·  {s.current_date}",
                   -.43, .135, .015, PALETTE["muted"])
        try:
            from football_manager.core.club_database import get_club_record
            club_data = get_club_record(s.current_club)
        except Exception:
            club_data = None
        if club_data:
            self.label(f"CLUB STRENGTH  {club_data['club_rating']}/100  ·  {club_data['player_count']} PLAYERS  ·  EA FC 26 SNAPSHOT",
                       -.43, .075, .0115, PALETTE["gold"])

        # Four compact performance cards.
        recent = list(getattr(s, "matches", []))[-5:]
        form = "  ".join((str(m.get("result", "—"))[:1].upper()) for m in recent) or "—"
        upcoming = next((f for f in sorted(getattr(s, "fixtures", []), key=lambda x: x.get("date", "9999"))
                         if not f.get("played")), None)
        next_text = upcoming.get("opponent", "TBC") if upcoming else "TBC"
        metrics = [
            ("LEAGUE POINTS", str(getattr(s, "league_points", 0)), "Current season"),
            ("MATCH RECORD", f"{s.wins}-{s.draws}-{s.losses}", "W  /  D  /  L"),
            ("RECENT FORM", form, "Last five matches"),
            ("NEXT FIXTURE", next_text, upcoming.get("date", "To be arranged") if upcoming else "To be arranged"),
        ]
        for index, (heading, value, hint) in enumerate(metrics):
            x = -.65 + index * .64
            self.panel(x, -.205, .59, .34, PALETTE["panel2"])
            self.label(heading, x-.255, -.105, .0115, PALETTE["muted"])
            self.label(value, x-.255, -.225, .025 if len(value) < 12 else .019, PALETTE["text"])
            self.label(hint, x-.255, -.315, .011, PALETTE["muted"])

        # Recent results and club wire.
        self.panel(-.23, -.625, 1.28, .43, PALETTE["panel"])
        self.panel(1.12, -.625, 1.22, .43, PALETTE["panel"])
        self.label("RECENT RESULTS", -.78, -.49, .014, PALETTE["gold"])
        if recent:
            for i, match in enumerate(reversed(recent[-3:])):
                result = match.get("result", "—").upper()
                self.label(f"{match.get('date','')}   {match.get('score','—')}   {result}",
                           -.78, -.585 - i*.095, .014, PALETTE["text"], wordwrap=48)
        else:
            self.label("Your first results will appear here.", -.78, -.63, .014, PALETTE["muted"], wordwrap=44)
        self.label("FOOTBALL WIRE", .60, -.49, .014, PALETTE["gold"])
        news = list(getattr(s, "news", []))[-3:][::-1]
        if news:
            for i, item in enumerate(news):
                headline = item.get("headline", item.get("subject", "Football update"))
                self.label("• " + headline, .60, -.585 - i*.095, .013, PALETTE["text"], wordwrap=45)
        else:
            self.label("No new headlines.", .60, -.63, .014, PALETTE["muted"])
        if CareerService.promotion_available(s):
            self.button("REQUEST PROMOTION", 1.17, -.875, self.request_promotion, .76, .070,
                        PALETTE["gold"], (.07, .06, .035, 1), .014)
        else:
            self.button("ADVANCE ONE DAY", 1.17, -.875, self.advance_one_day, .76, .070,
                        PALETTE["accent"], (.025, .06, .04, 1), .014)
    def _draw_vacancies(self):
        s=self.state
        if s.current_job_id:
            self.label(f"You are currently employed as {s.current_job_title} at {s.current_club}.",-0.75,.48,.030,PALETTE["gold"],wordwrap=68)
            self.label("Applications are paused while you hold a club position.",-0.75,.34,.023,PALETTE["muted"],wordwrap=78)
            self.button("RESIGN FROM ROLE",-.42,.02,self.resign_from_role,.60,.10,PALETTE["red"],PALETTE["text"],.021)
            return
        self.label("POSITION / CLUB",-.77,.54,.018,PALETTE["gold"])
        self.label("SALARY",.67,.54,.018,PALETTE["gold"])
        self.label("ACTION",1.25,.54,.018,PALETTE["gold"])
        applications={a.get("job_id"):a for a in s.applications}
        for i,opening in enumerate(OPENINGS):
            z=.40-i*.147
            self.panel(.30,z-.005,2.34,.125,(.065,.085,.093,1))
            self.label(f"{opening.role}  ·  {opening.club}",-.78,z+.018,.024,PALETTE["text"])
            self.label(f"{opening.location}  /  {opening.level}",-.77,z-.028,.017,PALETTE["muted"])
            self.label(opening.salary,.67,z+.002,.021,PALETTE["gold"],TextNode.ACenter)
            app=applications.get(opening.id)
            if app and app.get("status")=="offer":
                self.button("ACCEPT OFFER",1.25,z,lambda o=opening:self.accept_offer(o),.38,.078,PALETTE["accent"],(.02,.06,.05,1),.017)
            elif app and app.get("status") in ("pending","call_waiting"):
                status="CALL WAITING" if app.get("status")=="call_waiting" else "APPLIED"
                self.label(status,1.25,z,.018,PALETTE["muted"],TextNode.ACenter)
            elif app and app.get("status")=="rejected":
                self.button("REAPPLY",1.25,z,lambda o=opening:self.begin_application(o),.30,.078,PALETTE["panel2"],PALETTE["gold"],.019)
            else:
                self.button("APPLY",1.25,z,lambda o=opening:self.begin_application(o),.30,.078,PALETTE["panel2"],PALETTE["accent"],.019)
        self.label("Applying creates an email draft. You must leave the laptop and send it from the desk phone.",-.75,-.82,.020,PALETTE["muted"],wordwrap=86)

    def _draw_inbox(self):
        mails=self.state.inbox[-7:][::-1]
        if not mails:
            self.label("Your inbox is quiet.",-0.72,.42,.035,PALETTE["muted"])
            self.label("Applications, interview requests and club updates will appear here.",-0.72,.29,.024,PALETTE["muted"])
            return
        for i,item in enumerate(mails):
            z=.46-i*.165
            self.panel(.30,z-.02,2.34,.145,(.065,.085,.093,1))
            unread="●" if not item.get("read",False) else "○"
            self.label(unread,-.77,z+.016,.024,PALETTE["accent"] if unread=="●" else PALETTE["muted"])
            self.label(item.get("subject","Football update"),-.67,z+.02,.024,PALETTE["text"])
            body=item.get("body","")
            self.label(body[:110],-.67,z-.035,.017,PALETTE["muted"],wordwrap=88)
            item["read"]=True
        self.save_state()

    def _draw_task(self):
        task=self.state.current_task
        if not self.state.current_job_id:
            self.label("No active assignment yet.",-0.72,.45,.038,PALETTE["muted"])
            self.label("Get hired by a club to receive role-specific practical work.",-0.72,.31,.025,PALETTE["muted"])
            return
        if not task:
            wait=max(0,self.state.task_cooldown_until_day-self.state.day)
            self.label("ASSIGNMENT ROTATION",-.72,.43,.023,PALETTE["gold"])
            if wait:
                self.label(f"Your next assignment is resting in the queue.\nAvailable in {wait} day(s).",-.72,.24,.035,PALETTE["text"],wordwrap=48)
                self.button("ADVANCE ONE DAY",1.05,-.50,self.advance_one_day,.48,.10,PALETTE["accent"],(.02,.06,.05,1),.021)
            else:
                CareerService.generate_task(self.state); self.save_state(); self.show_laptop("task")
            return
        self.label(task["title"].upper(),-.72,.48,.024,PALETTE["gold"])
        self.label(task["brief"],-.72,.36,.025,PALETTE["muted"],wordwrap=80)
        if self.task_round >= 3:
            self.panel(.25,-.05,2.20,.64,PALETTE["panel"])
            self.label("ASSIGNMENT COMPLETE",-.66,.16,.038,PALETTE["accent"])
            self.label(f"Your decision score: {self.task_score}/3",-.66,.02,.026,PALETTE["text"])
            self.label("Completing this task automatically advances one day and starts a 3-day cooldown.",-0.66,-.12,.021,PALETTE["muted"],wordwrap=75)
            self.button("SUBMIT ASSIGNMENT",1.10,-.43,self.submit_task,.50,.10,PALETTE["accent"],(.02,.06,.05,1),.022)
            return
        rounds=TASK_ROUNDS.get(task.get("kind"),TASK_ROUNDS["analysis"])
        prompt,options,correct=rounds[self.task_round]
        self.panel(.25,.00,2.22,.86,PALETTE["panel"])
        self.label(f"ROUND {self.task_round+1} / 3",-.70,.34,.019,PALETTE["accent"])
        self.label(prompt,-.70,.20,.032,PALETTE["text"],wordwrap=70)
        for i,option in enumerate(options):
            self.button(option,.20,-.05-i*.16,lambda choice=i:self.answer_task_round(choice),1.72,.105,
                        PALETTE["panel2"],PALETTE["text"],.022)
        self.label(f"DECISIONS CORRECT: {self.task_score}",-.70,-.68,.019,PALETTE["muted"])

    def answer_task_round(self, choice):
        if self.task_answered or self.task_round >= 3: return
        task=self.state.current_task
        rounds=TASK_ROUNDS.get(task.get("kind"),TASK_ROUNDS["analysis"])
        if choice==rounds[self.task_round][2]: self.task_score+=1
        self.task_round+=1; self.task_answered=False
        self.show_laptop("task")

    def submit_task(self):
        choice=0 if self.task_score==3 else 1 if self.task_score==2 else 2
        result=CareerService.complete_task(self.state,choice)
        self.task_round=0; self.task_score=0; self.save_state()
        self._play_sound(self.notification_sound, "soft_chime.wav")
        self.show_laptop("task")
        # A completed task can advance time; update() starts any newly due ring.

    def begin_application(self, opening):
        self.pending_email_opening=opening
        self.clear_screen(); self.mode="office"
        self.instruction=f"EMAIL DRAFT READY  ·  Walk to the desk phone and press E to send your application to {opening.club}."
        self.refresh_hud(); self.capture_mouse()

    def accept_offer(self, opening):
        try:
            CareerService.accept_offer(self.state,opening)
            self.save_state(); self.show_laptop("overview")
        except ValueError as exc:
            self.show_laptop("vacancies")
            self.label(str(exc),-.75,-.89,.018,PALETTE["red"])

    def advance_one_day(self):
        outcomes = CareerService.advance_days(self.state, 1)
        if "match" in outcomes or "youth_match" in outcomes:
            self._play_sound(self.notification_sound, "soft_chime.wav")
        self.calendar_selected = self.state.current_date
        self.save_state()
        self.show_laptop(self.ui_tab)

    def advance_to_selected_date(self):
        """Simulate the career calendar forward to the selected date."""
        try:
            target = date.fromisoformat(self.calendar_selected or self.state.current_date)
            current = date.fromisoformat(self.state.current_date)
        except (TypeError, ValueError):
            self.show_laptop("calendar")
            return
        remaining = (target - current).days
        if remaining <= 0:
            self.show_laptop("calendar")
            return
        matchdays = 0
        while remaining > 0:
            result = CareerService.advance_days(self.state, min(30, remaining))
            matchdays += result.count("match") + result.count("youth_match")
            remaining -= min(30, remaining)
        self.calendar_selected = self.state.current_date
        self.save_state()
        if matchdays:
            self._play_sound(self.notification_sound, "soft_chime.wav")
        self.show_laptop("calendar")

    def request_promotion(self):
        result=CareerService.promote(self.state)
        self.save_state(); self.show_laptop("overview")
        self.label(result["message"],-.74,-.89,.019,PALETTE["accent"] if result.get("status")=="promoted" else PALETTE["muted"],wordwrap=86)

    def resign_from_role(self):
        CareerService.resign(self.state)
        self.save_state(); self.show_laptop("overview")

    # -------------------------------- calendar ----------------------------
    def _calendar_entries(self):
        return WorldCalendar.entries(self.state) if self.state else {}

    def _draw_calendar(self):
        current = date.fromisoformat(self.state.current_date)
        month_index = current.year * 12 + (current.month - 1) + self.calendar_month_offset
        month_start = date(month_index // 12, month_index % 12 + 1, 1)
        self.calendar_selected = self.calendar_selected or current.isoformat()
        entries = self._calendar_entries()
        self.label(month_start.strftime("%B %Y").upper(), -.72, .53, .026, PALETTE["gold"])
        self.button("‹", .82, .54, lambda: self.change_month(-1), .09, .065,
                    PALETTE["panel2"], PALETTE["text"], .025)
        self.button("›", 1.02, .54, lambda: self.change_month(1), .09, .065,
                    PALETTE["panel2"], PALETTE["text"], .025)
        for i, name in enumerate(("MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN")):
            self.label(name, -.67 + i * .18, .40, .016, PALETTE["muted"], TextNode.ACenter)
        weeks = calendar.monthcalendar(month_start.year, month_start.month)
        while len(weeks) < 6:
            weeks.append([0] * 7)
        for row, week in enumerate(weeks[:6]):
            for column, day_number in enumerate(week):
                if not day_number:
                    continue
                day_value = date(month_start.year, month_start.month, day_number).isoformat()
                selected = day_value == self.calendar_selected
                is_today = day_value == self.state.current_date
                has_events = day_value in entries
                bg = PALETTE["accent"] if selected else (PALETTE["panel"] if is_today else PALETTE["panel2"])
                fg = (.02, .05, .05, 1) if selected else (PALETTE["gold"] if has_events else PALETTE["text"])
                self.button(f"{day_number}{' •' if has_events else ''}", -.67 + column * .18,
                            .29 - row * .14, lambda d=day_value: self.select_calendar_day(d),
                            .15, .105, bg, fg, .017)
        self.panel(1.12, -.04, .88, .98, PALETTE["panel"])
        selected_events = entries.get(self.calendar_selected, [])
        self.label(self.calendar_selected, .79, .34, .021, PALETTE["gold"])
        if selected_events:
            for index, event in enumerate(selected_events[:5]):
                self.label(event, .79, .19 - index * .13, .018, PALETTE["text"], wordwrap=34)
        else:
            self.label("No scheduled events.", .79, .09, .021, PALETTE["muted"], wordwrap=26)
        selected_date = date.fromisoformat(self.calendar_selected)
        days_ahead = (selected_date - current).days
        if days_ahead > 0:
            self.button(f"SIMULATE {days_ahead} DAY(S)", 1.12, -.64,
                        self.advance_to_selected_date, .80, .105,
                        PALETTE["accent"], (.02, .05, .05, 1), .019)
        else:
            upcoming = next((f for f in sorted(self.state.fixtures, key=lambda x: x.get("date", "9999"))
                             if not f.get("played")), None)
            hint = (f"Next match: {upcoming.get('date')}" if upcoming else "No upcoming match")
            self.label(hint, .76, -.64, .018, PALETTE["muted"], wordwrap=30)
        self.label("Gold dot = scheduled event  ·  Highlight = today", -.74, -.70, .017, PALETTE["muted"])

    def change_month(self, delta):
        self.calendar_month_offset+=delta
        self.show_laptop("calendar")

    def select_calendar_day(self, value):
        self.calendar_selected=value
        self.show_laptop("calendar")

    # ------------------------------- matchday -----------------------------
    def _draw_matchday(self):
        s = self.state
        senior = s.current_job_title in ("Head Coach", "First-Team Manager")
        if senior:
            self.label(f"LEAGUE RECORD  ·  {s.wins}W  {s.draws}D  {s.losses}L  ·  {s.league_points} PTS",
                       -.72, .48, .026, PALETTE["gold"])
            self.label("Your tactical approach is applied to matches simulated by the calendar.",
                       -.72, .32, .022, PALETTE["muted"], wordwrap=78)
            tactics = [("balanced", "Balanced"), ("press", "High press"),
                       ("counter", "Counter"), ("possession", "Possession")]
            for index, (key, name) in enumerate(tactics):
                self.button(name, -.40 + index * .48, .12, lambda t=key: self.set_tactic(t),
                            .42, .10, PALETTE["accent"] if self.tactic == key else PALETTE["panel2"],
                            (.02, .05, .05, 1) if self.tactic == key else PALETTE["text"], .021)
        else:
            self.label("CLUB MATCH SIMULATION", -.72, .48, .026, PALETTE["gold"])
            self.label("Your club's matches are simulated automatically on their calendar dates.",
                       -.72, .32, .022, PALETTE["muted"], wordwrap=78)
            self.label("Senior tactical control unlocks when you become Head Coach.",
                       -.72, .20, .021, PALETTE["muted"], wordwrap=78)
        self.label("UPCOMING FIXTURES", -.72, -.08, .020, PALETTE["gold"])
        upcoming = [f for f in sorted(s.fixtures, key=lambda x: x.get("date", "9999")) if not f.get("played")]
        if not upcoming:
            WorldCalendar.ensure_schedule(s)
            upcoming = [f for f in sorted(s.fixtures, key=lambda x: x.get("date", "9999")) if not f.get("played")]
        if upcoming:
            for index, fixture in enumerate(upcoming[:4]):
                side = "vs" if fixture.get("home", True) else "at"
                self.label(f"{fixture.get('date')}   {side}   {fixture.get('opponent')}",
                           -.72, -.24 - index * .10, .022, PALETTE["text"])
        else:
            self.label("No fixtures currently scheduled.", -.72, -.26, .023, PALETTE["muted"])
        self.label("RECENT RESULTS", .58, -.08, .020, PALETTE["gold"])
        for index, item in enumerate(s.matches[-5:][::-1]):
            side = "vs" if item.get("home", True) else "at"
            self.label(f"{item['date']}  {side} {item['opponent']}  {item['score_for']}-{item['score_against']}  {item['result']}",
                       .58, -.24 - index * .105, .018, PALETTE["text"], wordwrap=36)
        self.button("OPEN CALENDAR", 1.10, -.82, lambda: self.show_laptop("calendar"),
                    .58, .095, PALETTE["accent"], (.02, .05, .05, 1), .020)

    def set_tactic(self, tactic):
        self.tactic = tactic if tactic in ("balanced", "press", "counter", "possession") else "balanced"
        if self.state:
            self.state.selected_tactic = self.tactic
            self.save_state()
        self.show_laptop("matchday")

    def play_match(self, opponent, fixture):
        result=MatchEngine.play(self.state,opponent,65,self.tactic,bool(fixture.get("home",True)))
        fixture["played"]=True
        self.save_state(); self.show_laptop("matchday")
        self.label(result["message"],-.75,-.89,.019,PALETTE["accent"] if result.get("status")=="played" else PALETTE["red"],wordwrap=85)

    # -------------------------------- phone --------------------------------
    def show_phone(self):
        self.clear_screen()
        self.panel(0,0,2.55,1.65,PALETTE["bg"])
        self.panel(0,.02,1.52,1.25,(.065,.085,.091,1))
        title,body=getattr(self,"phone_result",("PHONE",""))
        self.label("TOUCHLINE MOBILE",-.66,.52,.024,PALETTE["accent"])
        self.label(title,-.64,.29,.048,PALETTE["text"])
        self.label(body,-.64,.08,.026,PALETTE["muted"],wordwrap=48)
        if getattr(self,"phone_screen_state","")=="compose":
            self.button("SEND EMAIL",.72,-.30,self.send_phone_email,.42,.11,PALETTE["accent"],(.02,.05,.05,1),.024)
        elif getattr(self,"phone_screen_state","")=="incoming":
            self.button("ANSWER CALL",.72,-.30,self.answer_phone_call,.42,.11,PALETTE["accent"],(.02,.05,.05,1),.024)
            self.label("RINGING  ·  PICK UP TO CONTINUE",-.64,-.31,.020,PALETTE["gold"])
        elif getattr(self,"phone_screen_state","")=="answered":
            self.label("OFFER DETAILS ARE WAITING ON YOUR LAPTOP",-.64,-.31,.019,PALETTE["gold"])
        elif getattr(self,"phone_screen_state","")=="sent":
            self.label("RETURN TO THE LAPTOP TO CHECK YOUR INBOX LATER",-.64,-.31,.019,PALETTE["gold"])
        self.button("RETURN TO OFFICE",.72,-.57,self.close_screen,.42,.10,PALETTE["panel2"],PALETTE["text"],.022)

    # -------------------------------- board --------------------------------
    def show_board(self):
        self.clear_screen(); self.panel(0,0,3.40,1.90,PALETTE["bg"])
        self.label("THE CAREER BOARD",-1.55,.80,.055,PALETTE["gold"])
        s=self.state
        self.label(f"{s.manager_name.upper()}   ·   {s.manager_age}   ·   {s.manager_country}",-1.52,.64,.025,PALETTE["text"])
        self.panel(-.78,.05,1.35,1.02,PALETTE["panel"])
        self.label("CAREER RECORD",-1.35,.43,.021,PALETTE["accent"])
        summary=f"Role: {s.current_job_title or 'Applicant'}\nClub: {s.current_club or 'None'}\nReputation: {s.reputation}\nExperience: {s.experience}\nTasks: {s.tasks_completed}\nContacts: {len(s.contacts)}\nQualifications: {len(s.qualifications)}"
        self.label(summary,-1.34,.27,.025,PALETTE["text"],wordwrap=35)
        self.panel(.78,.05,1.45,1.02,PALETTE["panel"])
        self.label("RECENT HISTORY",.12,.43,.021,PALETTE["accent"])
        events=s.events[-9:][::-1]
        if not events: self.label("Your story is waiting to be written.",.12,.20,.024,PALETTE["muted"],wordwrap=37)
        for i,item in enumerate(events):
            self.label(f"D{item.get('day',0):03d}  ·  {item.get('title','Career event')}",.12,.28-i*.105,.021,PALETTE["text"],wordwrap=38)
        self.button("BACK TO OFFICE",1.30,-.82,self.close_screen,.46,.10,PALETTE["accent"],(.02,.05,.05,1),.022)

    # -------------------------------- update -------------------------------
    def _guarded_update(self, task):
        if self._runtime_failed:
            return Task.cont
        try:
            return self.update(task)
        except Exception as exc:
            LOGGER.exception("Runtime update failed")
            self._runtime_failed = True
            try:
                self.release_mouse()
                self.clear_screen()
                self.clear_hud()
                self.mode = "fatal"
                self.panel(0, 0, 2.9, 1.15, PALETTE["bg"])
                self.label("TOUCHLINE ENCOUNTERED AN ERROR", -1.25, .42, .038, PALETTE["red"])
                self.label(str(exc)[:150], -1.25, .16, .025, PALETTE["text"], wordwrap=78)
                self.label(f"A diagnostic log was saved to: {GAME_LOG_PATH}", -1.25, -.10, .019, PALETTE["muted"], wordwrap=85)
                self.button("RETURN TO CAREER SLOTS", 0, -.40, self.show_slots, .80, .10,
                            PALETTE["accent"], (.02, .05, .05, 1), .021)
            except Exception:
                LOGGER.exception("Could not render runtime error screen")
            return Task.cont

    def update(self, task):
        dt = min(.05, max(0.0, ClockObject.getGlobalClock().getDt()))
        if self.mode == "office":
            self._read_mouse(dt)
            self._move_player(dt)
            self.refresh_interaction_hint()
        if self.transition:
            self._update_transition(dt)
        ringing = bool(self.mode != "menu" and self.state and self.state.pending_call_id)
        self.scene.update(dt, ringing)
        if ringing and self.audio_ready and not self._ring_audio_active:
            self._play_sound(self.ring_sound, "phone_ring.wav", loop=True)
            self._ring_audio_active = True
        elif not ringing and self._ring_audio_active:
            self._stop_sound(self.ring_sound, "phone_ring.wav")
            self._ring_audio_active = False
        return Task.cont


def run_game():
    """Launch with a persistent diagnostic log for startup/runtime failures."""
    try:
        LOGGER.info("Starting Touchline %s", APP_VERSION)
        game = Touchline3D()
        LOGGER.info("Panda3D scene initialized")
        game.run()
        LOGGER.info("Touchline closed normally")
    except BaseException:
        LOGGER.exception("Touchline failed during startup or main loop")
        message = ("Touchline could not start.\n\n"
                   f"A diagnostic log was saved here:\n{GAME_LOG_PATH}")
        if os.name == "nt":
            try:
                import ctypes
                ctypes.windll.user32.MessageBoxW(0, message, "Touchline startup error", 0x10)
            except Exception:
                print(message)
        else:
            print(message)
        return 1
    return 0
