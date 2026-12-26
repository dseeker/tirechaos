"""Synthetic validator tests; these bytes are NOT actual screenshots."""
import copy
import hashlib
import json
import struct
import tempfile
import unittest
from pathlib import Path
from validate_swiss_software_review import validate, compare, SITES, POSE

class EvidenceTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.sha = "a"*40
        self.a, self.b = [Path(self.temp.name)/x for x in ("baseline","candidate")]
        for d,candidate in ((self.a,False),(self.b,True)):
            d.mkdir()
            rows=[]
            log=["SWISS FORWARD REVIEW DEVICE ", "ACTUAL SWISS SURFACE VIEW "]
            for site in SITES:
                data=b"\x89PNG\r\n\x1a\n"+b"\x00\x00\x00\rIHDR"+struct.pack(">II",480,270)+bytes([int(candidate)])
                (d/(site+".png")).write_bytes(data)
                row=dict.fromkeys(POSE,1)
                row.update(name=site,width=480,height=270,draws=1,primitives=2,sha256=hashlib.sha256(data).hexdigest())
                rows.append(row)
                log += [f"SWISS FORWARD REVIEW FRAME {site} {i} draws=1 primitives=2" for i in (1,2,3)]
            self.write(d,dict(source_sha=self.sha,renderer="forward_plus",driver="vulkan",device="llvmpipe",physical_units=True,software_review=True,photo_macro=True,taa=True,msaa=1,warmup_frames=3,candidate=candidate,shader="res://shaders/swiss_geospatial"+("_detail" if candidate else "")+".gdshader",args=["--swiss-photo-macro"]+(["--swiss-surface-detail"] if candidate else []),shots=rows))
            (d/"vulkaninfo.txt").write_text("PHYSICAL_DEVICE_TYPE_CPU llvmpipe")
            (d/"render.log").write_text("\n".join(log))
            (d/"import.log").write_text("import")
    def write(self,d,obj):
        (d/"swiss-surface-views.json").write_text(json.dumps(obj))
    def change(self,d,key,value):
        obj=json.loads((d/"swiss-surface-views.json").read_text())
        obj[key]=value
        self.write(d,obj)
    def test_matched(self): compare(self.a,self.b,self.sha)
    def test_wrong_renderer(self):
        self.change(self.a,"renderer","gl_compatibility")
        with self.assertRaises(ValueError): validate(self.a,"baseline",self.sha)
    def test_wrong_sha(self):
        self.change(self.a,"source_sha","b"*40)
        with self.assertRaises(ValueError): validate(self.a,"baseline",self.sha)
    def test_wrong_shader(self):
        self.change(self.b,"shader","fake")
        with self.assertRaises(ValueError): validate(self.b,"candidate",self.sha)
    def test_missing_frame(self):
        (self.a/(SITES[0]+".png")).unlink()
        with self.assertRaises(FileNotFoundError): validate(self.a,"baseline",self.sha)
    def test_hash_mismatch(self):
        (self.a/(SITES[0]+".png")).write_bytes(b"bad")
        with self.assertRaises(ValueError): validate(self.a,"baseline",self.sha)
    def test_wrong_pose(self):
        obj=json.loads((self.b/"swiss-surface-views.json").read_text())
        obj["shots"][0]["manual_ev100"]=3
        self.write(self.b,obj)
        with self.assertRaises(ValueError): compare(self.a,self.b,self.sha)
    def test_compile_error(self):
        (self.a/"render.log").write_text("SHADER ERROR:")
        with self.assertRaises(ValueError): validate(self.a,"baseline",self.sha)

if __name__=="__main__": unittest.main()
