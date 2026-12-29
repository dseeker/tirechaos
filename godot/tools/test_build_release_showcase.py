#!/usr/bin/env python3
"""Engineering-only policy tests. No actual gameplay/audio produced."""
import json,unittest
from unittest import mock
import build_release_showcase as s
class Policy(unittest.TestCase):
    def accepted(self):
        return dict(status="accepted",reviewer="fixture",reviewed_utc="2026-12-29T12:00:00Z",notes="Engineering fixture tests policy, not game quality.",checks={x:True for x in s.REVIEW_CHECKS})
    def test_identity(self):
        s.exact_identity("v0.4.5-preview","a"*40)
        for tag,commit in [("../v0.4.5","a"*40),("v0.4.5","a"*39),("v4.5","a"*40)]:
            with self.assertRaises(s.Rejected):s.exact_identity(tag,commit)
    def test_duplicate_manifest_key(self):
        with self.assertRaises(s.Rejected):s.strict_json('{"source_commit":"old","source_commit":"new"}')
    def test_duplicate_trace_nested_key(self):
        with self.assertRaises(s.Rejected):s.strict_json('{"seq":1,"data":{"impulse":12,"impulse":15}}')
    def test_nonfinite_json(self):
        with self.assertRaises(s.Rejected):s.strict_json('{"value":NaN}')
    def test_review_accepted(self):
        s.review_ok(self.accepted(),s.REVIEW_CHECKS,"fixture")
    def test_review_missing(self):
        r=self.accepted();r["checks"]["actual_event_visible"]=False
        with self.assertRaises(s.Rejected):s.review_ok(r,s.REVIEW_CHECKS,"fixture")
    def test_review_pending(self):
        r=self.accepted();r["status"]="pending"
        with self.assertRaises(s.Rejected):s.review_ok(r,s.REVIEW_CHECKS,"fixture")
    def test_review_timezone(self):
        r=self.accepted();r["reviewed_utc"]="2026-12-29T12:00:00"
        with self.assertRaises(s.Rejected):s.review_ok(r,s.REVIEW_CHECKS,"fixture")
    def test_full_transform(self):
        s.transform([[10,20,30],[1,0,0],[0,1,0],[0,0,1]],"pose")
        s.transform([[1,2,3],[0,1,0],[-1,0,0],[0,0,1]],"pose")
    def test_bad_transform(self):
        for v in ([1,2,3],[[0,0,0],[2,0,0],[0,1,0],[0,0,1]],[[0,0,0],[1,0,0],[1,0,0],[0,0,1]],[[0,0,0],[1,0,0],[0,1,0],[0,0,-1]],[[float("nan"),0,0],[1,0,0],[0,1,0],[0,0,1]]):
            with self.assertRaises(s.Rejected):s.transform(v,"pose")
    def test_scope_and_audio(self):
        with self.assertRaises(s.Rejected):s.path_inside(s.Path("/tmp"),"../x")
        with self.assertRaises(s.Rejected):s.authorized_audio(s.Path("/tmp"),{"kind":"external-download"},25)
    def test_stale_manifest(self):
        with mock.patch.object(s,"path_inside",return_value=s.Path("/dev/null")),mock.patch.object(s,"json_file",return_value={"format":1,"release_tag":"v0.4.4-preview","source_commit":"a"*40}):
            with self.assertRaisesRegex(s.Rejected,"different release"):s.validate_manifest(s.Path("/tmp"),"v0.4.5-preview","a"*40)
if __name__=="__main__":unittest.main()
