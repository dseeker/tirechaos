"""Unmodified actual framebuffer image grid; captions outside images only."""
import argparse
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
p=argparse.ArgumentParser()
p.add_argument("baseline",type=Path);p.add_argument("candidate",type=Path);p.add_argument("out",type=Path)
p.add_argument("--baseline-title",default="BASELINE / EXACT MAIN MATERIAL");p.add_argument("--candidate-title",default="CANDIDATE / SOURCE ART PASS 1")
a=p.parse_args()
base=sorted(a.baseline.glob("[0-9][0-9]-*.png"))
assert len(base)==15,base
assert all((a.candidate/f.name).is_file() for f in base)
W=650;H=365;HEADER=56;GAP=12
font=ImageFont.truetype("DejaVuSans.ttf",21)
big=ImageFont.truetype("DejaVuSans.ttf",27)
def make(files,name):
    board=Image.new("RGB",(W*2+GAP*3,HEADER+len(files)*(H+GAP)+GAP),"#111923")
    d=ImageDraw.Draw(board)
    d.text((GAP,10),a.baseline_title,font=big,fill="#f7e6c6")
    d.text((W+GAP*2,10),a.candidate_title,font=big,fill="#f7e6c6")
    for i,f in enumerate(files):
        for j,folder in enumerate((a.baseline,a.candidate)):
            pix=Image.open(folder/f.name).convert("RGB")
            pix.thumbnail((W,H),Image.Resampling.LANCZOS)
            board.paste(pix,(GAP+j*(W+GAP),HEADER+i*(H+GAP)))
    a.out.mkdir(parents=True,exist_ok=True)
    board.save(a.out/name,quality=95,subsampling=0)
make(base,"all15-native-matched.jpg")
for i in range(3):make(base[i*5:(i+1)*5],f"native-matched-{i+1}.jpg")
