import unittest
import wave
import struct
import math
from pathlib import Path

ASSET_DIR = Path(__file__).resolve().parents[1] / "assets"


class AudioAssetTests(unittest.TestCase):
    def test_all_touchline_sounds_are_valid_pcm_wav_files(self):
        names = (
            "phone_ring.wav", "footstep_wood_1.wav", "footstep_wood_2.wav",
            "rain_ambience.wav", "ui_click.wav", "wood_creak.wav", "soft_chime.wav",
        )
        for name in names:
            path = ASSET_DIR / name
            self.assertTrue(path.is_file(), f"Missing audio asset: {name}")
            with wave.open(str(path), "rb") as wav:
                self.assertEqual(wav.getframerate(), 22050, name)
                self.assertEqual(wav.getnchannels(), 1, name)
                self.assertEqual(wav.getsampwidth(), 2, name)
                self.assertGreater(wav.getnframes(), 1000, name)
                raw = wav.readframes(wav.getnframes())
                samples = struct.unpack("<" + "h" * (len(raw) // 2), raw)
                rms = math.sqrt(sum(sample * sample for sample in samples) / max(1, len(samples)))
                self.assertGreater(rms, 150, f"{name} is silent")

    def test_footstep_and_ambience_durations_are_reasonable(self):
        with wave.open(str(ASSET_DIR / "footstep_wood_1.wav"), "rb") as wav:
            self.assertLess(wav.getnframes() / wav.getframerate(), .30)
        with wave.open(str(ASSET_DIR / "rain_ambience.wav"), "rb") as wav:
            self.assertGreaterEqual(wav.getnframes() / wav.getframerate(), 7.5)


if __name__ == "__main__":
    unittest.main()
