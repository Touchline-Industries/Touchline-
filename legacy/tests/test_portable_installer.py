import importlib.util
import os
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "installer" / "portable_setup.py"
SPEC = importlib.util.spec_from_file_location("touchline_portable_setup", MODULE_PATH)
MODULE = importlib.util.module_from_spec(SPEC)
assert SPEC and SPEC.loader
SPEC.loader.exec_module(MODULE)


class PortableInstallerTests(unittest.TestCase):
    def test_temp_and_pip_cache_are_inside_project_folder(self):
        names = ("TEMP", "TMP", "TMPDIR", "PIP_CACHE_DIR")
        old = {name: os.environ.get(name) for name in names}
        try:
            with tempfile.TemporaryDirectory() as temp:
                root = Path(temp) / "Touchline Test"
                root.mkdir()
                logs, local_tmp = MODULE.configure_local_paths(root)
                self.assertTrue(logs.is_dir())
                self.assertTrue(local_tmp.is_dir())
                for name in names:
                    self.assertTrue(Path(os.environ[name]).is_relative_to(root))
                self.assertEqual(Path(os.environ["TEMP"]), local_tmp)
                self.assertEqual(Path(os.environ["TMP"]), local_tmp)
                self.assertEqual(Path(os.environ["PIP_CACHE_DIR"]), logs / "pip-cache")
        finally:
            for name, value in old.items():
                if value is None:
                    os.environ.pop(name, None)
                else:
                    os.environ[name] = value

    def test_venv_python_path_is_platform_appropriate(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = MODULE.python_in_venv(root)
            if os.name == "nt":
                self.assertEqual(path, root / ".venv" / "Scripts" / "python.exe")
            else:
                self.assertEqual(path, root / ".venv" / "bin" / "python")


if __name__ == "__main__":
    unittest.main()
