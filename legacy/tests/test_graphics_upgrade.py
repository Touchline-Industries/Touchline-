import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TEXTURES = ROOT / "assets" / "textures"
SCENE = (ROOT / "football_manager" / "engine3d" / "scene.py").read_text(encoding="utf-8")
APP = (ROOT / "football_manager" / "engine3d" / "app.py").read_text(encoding="utf-8")


class GraphicsUpgradeTests(unittest.TestCase):
    def test_all_environment_textures_are_high_resolution_pngs(self):
        names = ("walnut", "floorboards", "dark_oak", "plaster", "cork",
                 "paper", "brushed_metal", "rug", "night_glass")
        for name in names:
            path = TEXTURES / f"{name}.png"
            with self.subTest(texture=name):
                self.assertTrue(path.is_file())
                with path.open("rb") as stream:
                    header = stream.read(24)
                self.assertEqual(header[:8], b"\x89PNG\r\n\x1a\n")
                width, height = struct.unpack(">II", header[16:24])
                self.assertEqual((width, height), (1024, 1024))

    def test_reproducible_texture_generator_is_shipped(self):
        generator = ROOT / "tools" / "generate_textures.py"
        self.assertTrue(generator.is_file())
        source = generator.read_text(encoding="utf-8")
        self.assertIn('save_rgb("floorboards", floor)', source)
        self.assertIn("periodic_noise", source)

    def test_material_uv_repeats_follow_physical_face_dimensions(self):
        self.assertIn("face_size", SCENE)
        self.assertIn("repeat_u = max(1.0", SCENE)
        self.assertIn("repeat_v = max(1.0", SCENE)

    def test_materials_have_distinct_specular_responses(self):
        self.assertIn('"brushed_metal": Vec4(.62, .66, .68, 1)', SCENE)
        self.assertIn('"rug": Vec4(.035, .03, .03, 1)', SCENE)
        self.assertIn('"floorboards": Vec4(.18, .13, .09, 1)', SCENE)
        self.assertIn("sphere_material.setSpecular", SCENE)
        self.assertIn("cylinder_material.setSpecular", SCENE)

    def test_lighting_upgrade_keeps_shadow_and_integrated_gpu_fallback(self):
        self.assertIn("key.setShadowCaster(True, 2048, 2048)", SCENE)
        self.assertIn('"cool_window_fill"', SCENE)
        self.assertIn('key.setShadowCaster(False)', SCENE)
        self.assertIn("render.setShaderAuto()", SCENE)

    def test_first_career_screen_has_split_story_and_form_layout(self):
        self.assertIn('self.panel(-1.16,-.025,1.00,1.14', APP)
        self.assertIn('self.panel(.54,-.025,2.20,1.14', APP)
        self.assertIn('self.label("THE LONG WAY UP"', APP)
        self.assertIn('self.label("FULL NAME"', APP)
        self.assertIn('self.name_entry=self.entry("Manager name",.56,.185,1.88,"")', APP)
        self.assertIn('text_align=TextNode.ALeft', APP)
        self.assertIn('text_pos=(-width/2 + .065, -.026)', APP)
        self.assertIn('self.button("CREATE CAREER  →"', APP)

    def test_global_ui_type_scale_and_entry_height_are_increased(self):
        self.assertIn('text_scale=max(.024, scale * 1.72)', APP)
        self.assertIn('text_scale=max(.027, scale * 1.70)', APP)
        self.assertIn('text_scale=.088', APP)
        self.assertIn('setPixelsPerUnit(160)', APP)

    def test_antialiasing_is_enabled_at_a_conservative_level(self):
        self.assertIn('framebuffer-multisample 1', APP)
        self.assertIn('multisamples 2', APP)

    def test_bookcase_shelves_are_horizontal_and_books_rest_on_each_shelf(self):
        self.assertIn('shelf_levels = ((.63, .68), (1.73, 1.78), (2.83, 2.88))', SCENE)
        self.assertIn('(-4.96, shelf_y, shelf_center_z), (.64, 2.38, .10)', SCENE)
        self.assertIn('book_center_z = shelf_top_z + height / 2.0', SCENE)
        self.assertIn('shelf_y = -3.28', SCENE)
        self.assertIn('bookcase_base', SCENE)
        self.assertIn('bookcase_top', SCENE)
        self.assertIn('self.box("bookcase_side", (-4.96, side_y, 1.82), (.62, .12, 3.55)', SCENE)
        self.assertNotIn('( .62, .10, 3.48)', SCENE)

    def test_trophy_shelf_is_wall_mounted_and_display_objects_touch_it(self):
        self.assertIn('self.box("trophy_shelf", (-5.05,-1.0,1.62), (.50,1.35,.12)', SCENE)
        self.assertIn('self.box("trophy_shelf_bracket"', SCENE)
        self.assertIn('(-4.96,-1.0,1.725),.11,.09', SCENE)
        self.assertIn('(-4.96,-.58+i*.28,1.758),.078', SCENE)

    def test_sconces_mount_to_side_walls_and_get_individual_lights(self):
        self.assertIn('side * 5.20', SCENE)
        self.assertIn('side * 5.06', SCENE)
        self.assertIn('wall_amber_', SCENE)
        self.assertIn('side * 5.00', SCENE)

    def test_full_room_floor_texture_is_not_repeated_into_banding(self):
        self.assertIn('if texture == "floorboards" and abs(normal[2]) > .9:', SCENE)
        self.assertIn('repeat_u = repeat_v = 1.0', SCENE)
        generator = (ROOT / "tools" / "generate_textures.py").read_text(encoding="utf-8")
        self.assertIn('row_count = 48', generator)

    def test_desk_details_are_grounded_on_their_support_surfaces(self):
        # The desk top's top face is z=.99 + .18/2 = 1.08. The notebook
        # top is z=1.085 + .045/2 = 1.1075, exactly where the pen bottom sits.
        self.assertIn('self.box("desk_top",(0,.78,.99),(4.55,2.25,.18)', SCENE)
        self.assertIn('self.box("notepad",(-1.42,-.02,1.085),(.66,.76,.045)', SCENE)
        self.assertIn('self.box("pen_body",(-1.55,.00,1.13),(.055,.55,.045)', SCENE)
        self.assertIn('self.box("manager_card",(.78,1.52,1.10)', SCENE)
        self.assertIn('self.box("manager_card_line",(.78,1.52,1.1245)', SCENE)


if __name__ == "__main__":
    unittest.main()
