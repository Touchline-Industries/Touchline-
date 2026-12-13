import wave
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
TEXTURES = ROOT / "assets" / "textures"


class Engine3DAssetTests(unittest.TestCase):
    def test_procedural_texture_pack_is_complete(self):
        required = {
            "walnut.png", "floorboards.png", "dark_oak.png", "plaster.png",
            "cork.png", "paper.png", "brushed_metal.png", "rug.png", "night_glass.png",
        }
        self.assertTrue(required.issubset({p.name for p in TEXTURES.glob("*.png")}))
        self.assertTrue(all((TEXTURES / name).stat().st_size > 1000 for name in required))

    def test_scene_has_graceful_fallback_for_texture_decode_failures(self):
        scene_source = (ROOT / "football_manager" / "engine3d" / "scene.py").read_text(encoding="utf-8")
        self.assertIn("_make_fallback_texture", scene_source)
        self.assertIn("except Exception as exc", scene_source)
        self.assertIn("touchline_fallback_", scene_source)

    def test_phone_ring_is_a_valid_original_wave_file(self):
        path = ROOT / "assets" / "phone_ring.wav"
        with wave.open(str(path), "rb") as sound:
            self.assertEqual(sound.getnchannels(), 1)
            self.assertEqual(sound.getsampwidth(), 2)
            self.assertGreater(sound.getframerate(), 8000)
            self.assertGreater(sound.getnframes(), 1000)


if __name__ == "__main__":
    unittest.main()
