#!/usr/bin/env python3
"""Actual native 3D marker raster, same camera node and exact unflushed/flushed route."""
import hashlib
import json
import pathlib
import sys
from PIL import Image

root=pathlib.Path(sys.argv[1])
d=json.loads((root/"evidence.json").read_text())
assert d["failures"]==0 and d["checks"]>0
receipts=d["flush_receipts"]
assert [x["startup"] for x in receipts]==[True,False,False]
assert all(x["process_after"]>x["process_before"] and x["quality_before"] and x["quality_after"] and x["render_loop_disabled"] for x in receipts)
assert receipts[0]["drawn_after"]>=receipts[0]["drawn_before"]
assert all(x["drawn_after"]==x["drawn_before"] for x in receipts[1:]),"corrected observer flush must remain strictly undrawn"
r=d["rows"]
assert [x["label"] for x in r]==["actual-old-red","unflushed-logical-blue","flushed-actual-blue","flushed-restored-red"]
assert [x["flushed"] for x in r]==[True,False,True,True]
assert [x["history_reset"] for x in r]==[False,False,True,True]
assert r[0]["logical_camera"]==r[3]["logical_camera"] and r[1]["logical_camera"]==r[2]["logical_camera"] and r[0]["logical_camera"]!=r[1]["logical_camera"]
assert r[0]["fov"]==r[3]["fov"]==55 and r[1]["fov"]==r[2]["fov"]==75
assert r[1]["process_start"]==r[1]["process_end"], "unflushed diagnostic had real process frame before capture"
assert all(x["end_drawn"]==x["start_drawn"]+3 for x in r)
assert all(x["start_drawn"]%16==0 and x["phase"]==3 for x in r[2:])
assert all(x["quality"]==r[0]["quality"] for x in r)
q=r[0]["quality"];assert q["taa"] and q["msaa"]==1 and q["scale"]==1 and q["renderer"]=="forward_plus" and q["driver"]=="vulkan"
out=[]
for x,expected in zip(r,["red","red","blue","red"],strict=True):
    p=root/x["file"];assert hashlib.sha256(p.read_bytes()).hexdigest()==x["sha256"]
    with Image.open(p) as im:assert im.format=="PNG" and im.size==(1280,720);im.verify()
    with Image.open(p) as im:
        rgb=im.convert("RGB")
        area=rgb.crop((608,328,672,392))
        pixels=list(area.getdata())
        red=sum(a>130 and a>2*b and a>2*c for a,b,c in pixels)
        blue=sum(c>130 and c>2*a and c>2*b for a,b,c in pixels)
        total=len(pixels)
        expected_count=red if expected=="red" else blue
        other=blue if expected=="red" else red
        out.append({"label":x["label"],"logical":x["intended"],"expected_actual_marker":expected,"actual_red":red,"actual_blue":blue,"total":total,"pass":expected_count>=.95*total and other<=.01*total})
print(json.dumps({"actual_native_camera_transport":out,"flush_receipts":receipts,"strict_pass":all(x["pass"] for x in out),"scope":"synthetic native raster only, no game or grass claim"}))
(root/"independent-review.json").write_text(json.dumps(out,indent=2)+"\n")
assert all(x["pass"] for x in out),out
