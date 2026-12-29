#!/usr/bin/env python3
"""Read-only publication policy tests; never contacts GitHub or publishes."""
import unittest
from unittest import mock
import prepare_showcase_publication as p
import build_release_showcase as s
TAG="v0.4.5-preview";COMMIT="a"*40
NAMES=[f"TireChaos-Showcase-{TAG}.mp4",f"TireChaos-PressKit-{TAG}.zip"]
class Policy(unittest.TestCase):
    def release(self,assets=None,draft=False):
        return {"tag_name":TAG,"draft":draft,"published_at":"2026-12-29T00:00:00Z","id":123,"assets":assets or []}
    def ref(self,sha=COMMIT,kind="commit"):
        return {"ref":"refs/tags/"+TAG,"object":{"type":kind,"sha":sha}}
    def test_exact_published(self):
        with mock.patch.object(p,"github_json",side_effect=[self.release(),self.ref()]):
            self.assertEqual(p.check_release(TAG,COMMIT,NAMES)["id"],123)
    def test_annotated_tag(self):
        with mock.patch.object(p,"github_json",side_effect=[self.release(),self.ref("b"*40,"tag"),{"object":{"type":"commit","sha":COMMIT}}]) as api:
            self.assertEqual(p.check_release(TAG,COMMIT,NAMES)["id"],123)
            self.assertTrue(api.call_args_list[-1].args[0].endswith("b"*40))
    def test_no_overwrite(self):
        with mock.patch.object(p,"github_json",side_effect=[self.release([{"name":NAMES[0]}]),self.ref()]):
            with self.assertRaisesRegex(s.Rejected,"never overwrite"):p.check_release(TAG,COMMIT,NAMES)
    def test_wrong_tag_source(self):
        with mock.patch.object(p,"github_json",side_effect=[self.release(),self.ref("b"*40)]):
            with self.assertRaisesRegex(s.Rejected,"source"):p.check_release(TAG,COMMIT,NAMES)
    def test_unpublished(self):
        with mock.patch.object(p,"github_json",return_value=self.release(draft=True)):
            with self.assertRaisesRegex(s.Rejected,"published"):p.check_release(TAG,COMMIT,NAMES)
    def test_public_provenance_no_private_raw(self):
        c={"scene":"world","world":"Everest","tire":"Monster","camera":"Formation Drone","renderer":"forward_plus","driver":"vulkan","adapter":"software","engine":"4.8","quality":"High","staged":True,"trace":{"path":"SECRET"},"settings":{"private":"SECRET"}}
        d={"encoded_master":{"sha256":"1"*64},"editorial_manifest":{"soundtrack":{"kind":"sound-original","authorization":"SECRET"}},"take_witnesses":[{"id":"one","capture":c,"camera_type":"formation-drone","actual_trace_event":{"event":"hit","physics_tick":42,"data":{"private":"SECRET"}},"actual_game_audio_included":False}],"camera_and_lens_coverage":{"scenes":[],"lens_effects":{}}}
        x=p.public_provenance(d,"2"*64,TAG,COMMIT)
        self.assertNotIn("SECRET",str(x));self.assertEqual(x["gameplay_takes"][0]["event"],"hit")
if __name__=="__main__":unittest.main()
