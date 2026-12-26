"""Reference-only contact sheet from exact attributed real photographs.
No game textures or runtime assets. CC BY-SA 2.0 reference board.
"""
import json,pathlib,sys,hashlib,subprocess
from PIL import Image,ImageDraw
from io import BytesIO
out=pathlib.Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
source=pathlib.Path(__file__).resolve().parents[1]/"docs"/"IRISH-SWARD-UNIFIED-SOURCE.json"
refs=json.loads(source.read_text())["reference_photos"]
sheet=Image.new("RGB",(1280,640),(24,30,35));d=ImageDraw.Draw(sheet)
d.text((20,16),"REAL IRISH PASTURE REFERENCE | licensed photos, not game assets",fill="white")
d.text((20,35),"Observe continuous short sward, local taller vegetation, field-edge structure and distant green continuity.",fill="white")
for i,ref in enumerate(refs):
    raw=subprocess.check_output(["curl","-fsSL","--retry","2","--max-time","60",ref["url"]])
    assert hashlib.sha256(raw).hexdigest()==ref["sha256"]
    (out/f"reference-{i+1:02d}.jpg").write_bytes(raw)
    im=Image.open(BytesIO(raw)).convert("RGB")
    assert list(im.size)==ref["size"]
    im.thumbnail((620,465),Image.Resampling.LANCZOS)
    x=10+i*640
    sheet.paste(im,(x,62))
    yy=62+im.height+12
    d.text((x,yy),ref["title"]+" - "+ref["author"],fill="white")
    d.text((x,yy+18),"CC BY-SA 2.0 | Original: "+("geograph.org.uk/photo/3551641" if i==0 else "geograph.org.uk/photo/5482332"),fill="white")
    d.text((x,yy+36),"Photo resized only; attribution added. License: creativecommons.org/licenses/by-sa/2.0/",fill="white")
sheet.save(out/"real-irish-pasture-reference-board.jpg",quality=94)
(out/"REFERENCE-LICENSE.json").write_text(json.dumps({"reference_board_license":"CC BY-SA 2.0 https://creativecommons.org/licenses/by-sa/2.0/","changes":"Original photos resized; labels/attribution added. No color edit, no generated image. Original game screenshot board is separate; these references are not game assets.","sources":refs},indent=2))
print("REAL IRISH REFERENCE BOARD 2/2 verified licensed original photos")
