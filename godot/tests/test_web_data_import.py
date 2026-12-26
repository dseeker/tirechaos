"""Small standard-library test of actual staged PNG bytes / import policy."""
from pathlib import Path
import importlib.util
import shutil
import tempfile
import unittest

PROJECT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("build_web", PROJECT / "tools/build_web.py")
web = importlib.util.module_from_spec(spec)
spec.loader.exec_module(web)

# Ordinary photo still receives size/quality budget.
PHOTO = "assets/terrain/damp_field_albedo.jpg"

class WebDataTexturePolicy(unittest.TestCase):
    def stage_sample(self, project, stage):
        for name in (*web.EXACT_DATA_TEXTURES, PHOTO):
            for file in (name, name + ".import"):
                dst = stage / file
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(project / file, dst)

    def test_exact_data_and_ordinary_texture(self):
        with tempfile.TemporaryDirectory() as tmp:
            stage = Path(tmp)
            self.stage_sample(PROJECT, stage)
            before = {name:(stage/name).read_bytes() for name in (*web.EXACT_DATA_TEXTURES, PHOTO)}
            web.configure_texture_imports(stage)
            for name in web.EXACT_DATA_TEXTURES:
                sidecar = (stage/(name+".import")).read_text().splitlines()
                for key, value in web.EXACT_DATA_PARAMS.items():
                    self.assertIn(f"{key}={value}", sidecar)
            photo = (stage/(PHOTO+".import")).read_text().splitlines()
            self.assertIn("compress/mode=1", photo)
            self.assertIn("process/size_limit=1024", photo)
            for name, data in before.items():
                self.assertEqual((stage/name).read_bytes(),data)
                self.assertEqual((PROJECT/name).read_bytes(),data)

    def test_missing_data_sidecar_fails_before_export(self):
        with tempfile.TemporaryDirectory() as tmp:
            stage=Path(tmp);self.stage_sample(PROJECT,stage)
            (stage/(web.EXACT_DATA_TEXTURES[0]+".import")).unlink()
            with self.assertRaisesRegex(RuntimeError,"Missing exact shader data"):
                web.configure_texture_imports(stage)

if __name__=="__main__":
    unittest.main()
