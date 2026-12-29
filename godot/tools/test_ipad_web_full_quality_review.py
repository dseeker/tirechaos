"""Synthetic exact shell and profile source contract tests; no device proof."""
import tempfile,unittest
from pathlib import Path
import ipad_web_full_quality_review as p
import build_web

FIXTURE='''<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<canvas id="canvas"></canvas>
<style>
  </style>
    const engine = new Engine(GODOT_CONFIG);
      ? {args: [...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]}
      document.querySelector(".eyebrow").textContent = "TIRE CHAOS / V0.4 WORLD PREVIEW";
      document.getElementById("hint").textContent = "Experimental terrain preview. WebGL 2 compatibility renderer; full effects remain desktop-only.";
          await engine.startGame({...previewArgs, onProgress(current,total) {
'''

class Contract(unittest.TestCase):
    def test_explicit_and_negative(self):
        for positive,negative,wanted in ((False,False,False),(True,False,True),(True,True,False),(False,True,False)):
            self.assertIs(p.enabled(positive,negative),wanted)
    def test_stage_and_full_resolution_touch_contract(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);(root/"web").mkdir();(root/"web/shell.html").write_text(FIXTURE)
            (root/"export_presets.cfg").write_text("html/canvas_resize_policy=2\n")
            p.stage_review(root); actual=(root/"web/shell.html").read_text()
            self.assertIn(p.MARKER,actual);self.assertIn(p.TOUCH_MARKER,actual)
            self.assertIn('viewport-fit=cover',actual)
            self.assertIn('touch UI under review',actual)
            self.assertNotIn('portrait is supported',actual)
            self.assertIn('"--ipad-full-quality-review"',actual)
            self.assertNotIn('"--touch-first-controls"',actual)
            self.assertIn("env(safe-area-inset-left,0px)",actual)
            self.assertIn("Math.round(r.width*dpr)",actual)
            self.assertIn("Math.round(r.height*dpr)",actual)
            self.assertIn("ipadCanvas.width!==w",actual)
            self.assertIn("window.__tireChaosIpadViewportSnapshot",actual)
            self.assertIn('get("ipad-perf")==="1"',actual)
            self.assertNotIn("navigator.userAgent",actual)
            self.assertNotIn("set_input",actual)
            self.assertEqual((root/"export_presets.cfg").read_text(),"html/canvas_resize_policy=0\n")
            p.verify_exported_shell(actual+'\nconst GODOT_CONFIG={"canvasResizePolicy":0};')
            with self.assertRaises(RuntimeError):p.verify_exported_shell(actual+'\nconst GODOT_CONFIG={"canvasResizePolicy":2};')
    def test_inactive_and_staging_guard(self):
        with tempfile.TemporaryDirectory() as d:
            for reuse,world in ((True,True),(False,False)):
                with self.assertRaises(RuntimeError):build_web.configure_stage(Path(d),reuse,world,True)
            (Path(d)/".tire-chaos-web-staging").write_text("iPad full-quality review")
            with self.assertRaises(RuntimeError):build_web.configure_stage(Path(d),True,True,False)
    def test_exact_texture_quality_only_explicit(self):
        with tempfile.TemporaryDirectory() as d:
            a=Path(d)/"color.jpg.import";b=Path(d)/"color2.jpg.import"
            text='importer="texture"\nprocess/size_limit=0\ncompress/mode=0\ncompress/lossy_quality=0.7\ndetect_3d/compress_to=1\n'
            a.write_text(text);b.write_text(text)
            build_web.adjust_import(a)
            build_web.adjust_import(b,asset_limit=2048,lossy_quality=.92)
            self.assertIn("process/size_limit=1024",a.read_text());self.assertIn("compress/lossy_quality=0.82",a.read_text())
            self.assertIn("process/size_limit=2048",b.read_text());self.assertIn("compress/lossy_quality=0.92",b.read_text())
            self.assertEqual(build_web.MAX_PACK_BYTES,160*1024*1024)
            self.assertEqual(build_web.IPAD_REVIEW_MAX_PACK_BYTES,384*1024*1024)
    def test_source_pure_profile_and_physical_guard(self):
        root=Path(build_web.__file__).resolve().parents[1]
        profile=(root/"scripts/web_profile.gd").read_text()
        settings=(root/"scripts/player_settings.gd").read_text()
        descent=(root/"scripts/descent.gd").read_text()
        project=(root/"project.godot").read_text()
        self.assertIn('return web and "--ipad-full-quality-review" in args and "--no-ipad-full-quality-review" not in args',profile)
        self.assertIn("IPAD_FULL_QUALITY_SCALES=[0.6,0.8,1.0]",settings)
        self.assertIn("if WebProfile.compatibility():\n\t\tquality=false",descent)
        self.assertIn('common/physics_ticks_per_second=120',project)
        self.assertIn('common/max_physics_steps_per_frame=8',project)
        self.assertNotIn("Engine.time_scale",profile)

if __name__=="__main__":unittest.main()
