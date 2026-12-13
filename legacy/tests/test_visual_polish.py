import ast
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP_SOURCE = (ROOT / "football_manager" / "engine3d" / "app.py").read_text(encoding="utf-8")
SCENE_SOURCE = (ROOT / "football_manager" / "engine3d" / "scene.py").read_text(encoding="utf-8")
PHYSICS_SOURCE = (ROOT / "football_manager" / "engine3d" / "physics.py").read_text(encoding="utf-8")


class VisualPolishTests(unittest.TestCase):
    def test_desktop_and_profile_screens_use_responsive_centered_root(self):
        self.assertIn('attachNewNode("touchline_screen_ui")', APP_SOURCE)
        self.assertIn("self.screen_root.setScale(sx, 1.0, .94)", APP_SOURCE)
        self.assertIn("self.panel(0,-.025,3.46,1.27", APP_SOURCE)
        self.assertIn("THE LONG WAY UP", APP_SOURCE)
        self.assertIn("Create your manager", APP_SOURCE)
        self.assertIn("self._load_ui_font()", APP_SOURCE)
        self.assertIn("setPixelsPerUnit(160)", APP_SOURCE)
        self.assertIn("text_scale=.088", APP_SOURCE)
        self.assertIn("self.label(\"The long way to the top\"", APP_SOURCE)

    def test_floor_has_no_cross_room_trim_or_seam_bars(self):
        self.assertNotIn('self.box("floor_skirt"', SCENE_SOURCE)
        self.assertNotIn('"floor_seam"', SCENE_SOURCE)
        self.assertNotIn('"floor_join"', SCENE_SOURCE)
        self.assertIn('"baseboard_left"', SCENE_SOURCE)
        self.assertIn('"baseboard_back"', SCENE_SOURCE)

    def test_contact_shadows_and_higher_quality_shadow_mapping_are_enabled(self):
        self.assertIn("def shadow_patch(", SCENE_SOURCE)
        self.assertIn("key.setShadowCaster(True, 2048, 2048)", SCENE_SOURCE)
        self.assertIn('"desk_floor_shadow"', SCENE_SOURCE)
        self.assertIn("Vec4(.205, .215, .220, 1)", SCENE_SOURCE)
        self.assertIn('"cool_window_fill"', SCENE_SOURCE)
        self.assertIn("generateRamMipmapImages()", SCENE_SOURCE)
        self.assertIn("repeat_u = max(1.0", SCENE_SOURCE)

    def test_laptop_trackpad_is_in_front_of_keyboard(self):
        self.assertIn('"trackpad",(0,-.285,1.160)', SCENE_SOURCE)
        self.assertIn('y=.015+row*.102', SCENE_SOURCE)

    def test_windows_uses_native_audio_to_avoid_openal_startup_crashes(self):
        self.assertIn('audio-library-name {"null" if os.name == "nt" else "p3openal_audio"}', APP_SOURCE)
        self.assertIn('self.audio_output_mode = "windows"', APP_SOURCE)
        self.assertIn('winsound.PlaySound(str(path), flags)', APP_SOURCE)
        self.assertIn('audio-library-name', APP_SOURCE)

    def test_ui_actions_are_guarded_and_logged(self):
        self.assertIn("def _run_button_action(self, command):", APP_SOURCE)
        self.assertIn('LOGGER.exception("UI action failed")', APP_SOURCE)

    def test_runtime_errors_are_logged_and_shown_without_relaunch_loop(self):
        self.assertIn('GAME_LOG_PATH = LOG_DIR / "game.log"', APP_SOURCE)
        self.assertIn('def _guarded_update(self, task):', APP_SOURCE)
        self.assertIn('LOGGER.exception("Runtime update failed")', APP_SOURCE)
        self.assertIn('LOGGER.exception("Touchline failed during startup or main loop")', APP_SOURCE)

    def test_stats_hud_is_displayed_in_upper_left(self):
        self.assertIn('def refresh_hud(self):', APP_SOURCE)
        self.assertIn('("REP", s.reputation', APP_SOURCE)
        self.assertIn('("MOR", s.morale', APP_SOURCE)
        self.assertIn('("FIT", 100 - s.fatigue', APP_SOURCE)

    def test_calendar_drives_match_simulation(self):
        self.assertIn('WorldCalendar.process_current_day(state)', (ROOT / "football_manager" / "core" / "career.py").read_text())
        self.assertIn('def simulate_calendar_fixture', (ROOT / "football_manager" / "core" / "matches.py").read_text())
        self.assertIn('self.advance_to_selected_date', APP_SOURCE)
        self.assertIn('SIMULATE {days_ahead} DAY(S)', APP_SOURCE)

    def test_laptop_camera_has_room_to_frame_the_whole_device(self):
        self.assertIn('Vec3(0,-1.72,1.78)', APP_SOURCE)

    def test_collision_recovery_and_swept_steps_are_present(self):
        self.assertIn("recover_position", PHYSICS_SOURCE)
        self.assertIn("max_step", PHYSICS_SOURCE)
        self.assertIn("self.last_safe_xy", APP_SOURCE)

    def test_touchline3d_defines_collision_setup_used_by_movement_and_transitions(self):
        self.assertIn("def _collision_setup(self):", APP_SOURCE)
        self.assertIn("return office_collision_setup()", APP_SOURCE)
        self.assertIn("room, obstacles = self._collision_setup()", APP_SOURCE)
        self.assertIn("def office_collision_setup():", PHYSICS_SOURCE)

    def test_collision_setup_is_a_real_touchline3d_instance_method(self):
        tree = ast.parse(APP_SOURCE)
        touchline_class = next(
            node for node in tree.body
            if isinstance(node, ast.ClassDef) and node.name == "Touchline3D"
        )
        methods = {node.name for node in touchline_class.body if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef))}
        self.assertIn("_collision_setup", methods)

    def test_normal_installer_uses_the_known_working_developer_venv_flow(self):
        setup = (ROOT / "setup.bat").read_text(encoding="utf-8")
        developer = (ROOT / "setup_developer.bat").read_text(encoding="utf-8")
        self.assertIn("python -m venv .venv", setup)
        self.assertIn("python -m pip install --upgrade pip", setup)
        self.assertIn("python -m pip install -r requirements.txt", setup)
        self.assertIn("python -m venv .venv", developer)
        self.assertNotIn("portable_setup.py", setup)
        self.assertNotIn('set "TEMP=', setup)

    def test_laptop_workspace_uses_professional_navy_pitch_green_palette(self):
        self.assertIn('"bg": (0.025, 0.043, 0.067, .997)', APP_SOURCE)
        self.assertIn('"accent": (0.35, 0.75, 0.48, 1)', APP_SOURCE)
        self.assertIn('def _screen_background(self, title, subtitle=""):', APP_SOURCE)
        self.assertIn('self.panel(.305, -.055, 2.80, 1.72', APP_SOURCE)

    def test_dynamic_movement_has_inertia_bob_turn_lean_and_distance_footsteps(self):
        self.assertIn("def _approach_vec(current, target, response, dt)", APP_SOURCE)
        self.assertIn("self.velocity = self._approach_vec", APP_SOURCE)
        self.assertIn("self.walk_distance += actual_distance", APP_SOURCE)
        self.assertIn("self.camera.setR(self.camera_effect_roll)", APP_SOURCE)
        self.assertIn("self.step_distance_accum += actual_distance", APP_SOURCE)

    def test_audio_initialization_uses_showbase_sound_effect_api(self):
        self.assertIn("self.enableSoundEffects()", APP_SOURCE)
        self.assertNotIn("self.enableSfx()", APP_SOURCE)
        self.assertIn("winsound.PlaySound(str(path), flags)", APP_SOURCE)
        self.assertIn('self.audio_output_mode = "windows"', APP_SOURCE)
        self.assertIn('filename != "phone_ring.wav"', APP_SOURCE)
        self.assertIn('if os.name == "nt" and winsound is not None:', APP_SOURCE)
        self.assertIn('self.audio_output_mode.startswith("windows")', APP_SOURCE)


    def test_all_direct_labels_and_buttons_use_larger_global_type_scale(self):
        self.assertIn('text_scale=max(.024, scale * 1.72)', APP_SOURCE)
        self.assertIn('text_scale=max(.027, scale * 1.70)', APP_SOURCE)
        self.assertIn('text_scale=.088', APP_SOURCE)
        self.assertIn('text_align=TextNode.ALeft', APP_SOURCE)
        self.assertIn('text_pos=(-width/2 + .065, -.026)', APP_SOURCE)


if __name__ == "__main__":
    unittest.main()
