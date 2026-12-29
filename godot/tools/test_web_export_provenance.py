"""Small synthetic exports + actual local HTTP transport; never gameplay proof."""
import copy
import functools
import http.server
import json
from pathlib import Path
import tempfile
import threading
import unittest

from test_web_temporal_review import stage_shell
from web_export_provenance import (CORE_FILES, CIRCLE_FLAGS, MANIFEST,
    digest_file, expected_shell, expected_served_files, verify_export,
    verify_served_files, verify_transport)


class ExportFixture(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.dist = self.root / "dist"
        self.dist.mkdir()
        (self.dist / "index.html").write_bytes(
            b'<script>const previewArgs = WORLD_PREVIEW_EXPORT\n'
            b'      ? {args: [...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]}\n'
            b'      : {};</script>\n')
        for name in CORE_FILES[:-1]:
            (self.dist / name).write_bytes(name.encode())
        (self.dist / "index.audio.worklet.js").write_bytes(b"synthetic worklet")
        (self.dist / "FONT-OFL.txt").write_bytes(b"synthetic notice")
        (self.dist / ".nojekyll").touch()
        self.manifest = {p.name: digest_file(p) for p in self.dist.iterdir()}
        self.write_manifest()

    def tearDown(self):
        self.temp.cleanup()

    def write_manifest(self):
        (self.dist / MANIFEST).write_text(json.dumps(self.manifest)+"\n")

    def test_exact_export_includes_hidden_and_auxiliary(self):
        result = verify_export(self.dist)
        self.assertEqual(result["files"], self.manifest)
        self.assertEqual(result["manifest"], digest_file(self.dist / MANIFEST))
        self.assertIn(".nojekyll", result["files"])
        self.assertEqual(result["files"][".nojekyll"]["bytes"], 0)

    def test_auxiliary_tampered(self):
        (self.dist / "index.audio.worklet.js").write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "full exported byte mismatch"):
            verify_export(self.dist)

    def test_hidden_missing_and_unlisted(self):
        (self.dist / ".nojekyll").unlink()
        with self.assertRaisesRegex(ValueError, "exact full exported file set"):
            verify_export(self.dist)
        (self.dist / ".nojekyll").touch()
        (self.dist / "unlisted.bin").write_bytes(b"unlisted")
        with self.assertRaisesRegex(ValueError, "exact full exported file set"):
            verify_export(self.dist)

    def test_duplicate_manifest_key(self):
        text = (self.dist / MANIFEST).read_text().rstrip()
        duplicate = text[:-1]+', "index.pck": '+json.dumps(self.manifest["index.pck"])+"}"
        (self.dist / MANIFEST).write_text(duplicate)
        with self.assertRaisesRegex(ValueError, "duplicate JSON manifest"):
            verify_export(self.dist)

    def test_reject_ambiguous_launcher(self):
        file = self.dist / "index.html"
        file.write_bytes(file.read_bytes()*2)
        with self.assertRaisesRegex(ValueError, "unexpected launcher"):
            expected_shell(self.dist,CIRCLE_FLAGS["positive"])

    def test_exact_transformed_stock_and_both_flags(self):
        stock = expected_shell(self.dist,CIRCLE_FLAGS["stock"])
        pos = expected_shell(self.dist,CIRCLE_FLAGS["positive"])
        neg = expected_shell(self.dist,CIRCLE_FLAGS["negative"])
        self.assertEqual(stock,(self.dist/"index.html").read_bytes())
        self.assertIn(b'"--web-stable-shape-bounds"',pos)
        self.assertNotIn(b'"--no-web-stable-shape-bounds"',pos)
        self.assertIn(b'"--web-stable-shape-bounds", "--no-web-stable-shape-bounds"',neg)
        self.assertEqual(len({stock,pos,neg}),3)

    def test_actual_http_and_browser_response_validator(self):
        export = verify_export(self.dist)
        target = self.root / "arm"
        stage_shell(self.dist,target,CIRCLE_FLAGS["negative"])
        expected = expected_served_files(export,expected_shell(self.dist,CIRCLE_FLAGS["negative"]))
        server = http.server.ThreadingHTTPServer(("127.0.0.1",0),
            functools.partial(http.server.SimpleHTTPRequestHandler,directory=self.root))
        thread = threading.Thread(target=server.serve_forever,daemon=True)
        thread.start()
        try:
            base = f"http://127.0.0.1:{server.server_port}/arm/"
            actual = verify_served_files(base,expected)
            self.assertEqual(actual,expected)
            synthetic_nav = {"status":200,"exact_url":True,"method":"GET","body":actual["index.html"]}
            transport = {"served_files":actual,"navigation":synthetic_nav}
            verify_transport(transport,expected)
            changed = copy.deepcopy(transport)
            changed["navigation"]["body"]=export["files"]["index.html"]
            with self.assertRaisesRegex(ValueError,"actual browser response"):
                verify_transport(changed,expected)
            changed = copy.deepcopy(transport)
            changed["served_files"].pop("FONT-OFL.txt")
            with self.assertRaisesRegex(ValueError,"actual full served"):
                verify_transport(changed,expected)
            (target/"index.html").write_bytes(b"bad")
            with self.assertRaisesRegex(ValueError,"served app byte mismatch"):
                verify_served_files(base,expected)
        finally:
            server.shutdown()
            server.server_close()
            thread.join()


if __name__=="__main__":
    unittest.main()
