"""Actual matched native framebuffer board: no re-lighting, crop or grading."""
import argparse
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
p=argparse.ArgumentParser()
for name in ("baseline","material","studio","out"):p.add_argument(name,type=Path)
a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=True)
W,H=790,445; G=12; TITLE=52
font=ImageFont.truetype("DejaVuSans.ttf",25)
labels=("BASELINE / SOURCE ART V1","V2 / SAME ORIGINAL LIGHT","V2 / ACTUAL HDR STUDIO")
for view in ("studio","studio/detail","studio/macro"):
    folders=[root/view for root in (a.baseline,a.material,a.studio)]
    files=sorted(folders[0].glob("[0-9][0-9]-*.png"))
    assert len(files)==15 and all((d/f.name).is_file() for d in folders[1:] for f in files)
    kind=view.rsplit("/",1)[-1]
    if kind=="studio":kind="triptych"
    for group in range(3):
        frames=files[group*5:(group+1)*5]
        out=Image.new("RGB",(W*3+4*G,TITLE+len(frames)*(H+G)+G),"#101823")
        d=ImageDraw.Draw(out)
        for col,label in enumerate(labels):d.text((G+col*(W+G),12),label,font=font,fill="#f6e5bb")
        for i,f in enumerate(frames):
            for col,folder in enumerate(folders):
                im=Image.open(folder/f.name).convert("RGB")
                im.thumbnail((W,H),Image.Resampling.LANCZOS)
                out.paste(im,(G+col*(W+G),TITLE+i*(H+G)))
        out.save(a.out/f"actual-{kind}-matched-{group+1}.jpg",quality=95,subsampling=0)
