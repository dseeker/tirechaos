#!/usr/bin/env python3
"""Normalize vertical *line* metrics of the existing OFL UI symbol subsets.
Original outlines, hints, shaping, advance widths, cmap, family names and
license records are unchanged. Source fonts are pinned to v0.4.1 stage.
Obtain originals from de10e22be822ae1f8b13dce1550932c53a9a85d4:
  git show de10e22be822ae1f8b13dce1550932c53a9a85d4:godot/assets/fonts/UI-Arrows.ttf > <input>/UI-Arrows.ttf
  git show de10e22be822ae1f8b13dce1550932c53a9a85d4:godot/assets/fonts/UI-Symbols.ttf > <input>/UI-Symbols.ttf
Run: python tools/normalize_ui_symbol_metrics.py <input> assets/fonts
FontTools 4.57.0; source font is already the renamed Tire Chaos derivative.
"""
import argparse,hashlib,json,pathlib
from fontTools.ttLib import TTFont
p=argparse.ArgumentParser(description=__doc__);p.add_argument('source',type=pathlib.Path);p.add_argument('destination',type=pathlib.Path);a=p.parse_args()
pins={'UI-Arrows.ttf':'ca8cfdf2e79275d30bd18649386012017c68fdc45fdfcdfc71d0a0137085fd58','UI-Symbols.ttf':'5bb1afdbbc180477852216ecddc8cdc54384acdc333b63a7287f5b52d6e68553'}
sha=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
reports=[]
for name,expected in pins.items():
 src=a.source/name;out=a.destination/name
 assert src.resolve()!=out.resolve(),'preserve original source'
 assert sha(src)==expected, name+' source SHA mismatch'
 original=TTFont(src,lazy=True)
 assert original['head'].unitsPerEm==1000
 bounds=[]
 for code,glyph_name in original.getBestCmap().items():
  glyph=original['glyf'][glyph_name]
  assert not glyph.isComposite()
  if glyph.numberOfContours>0:
   bounds.append((code,glyph.yMin,glyph.yMax))
 assert all(lo>=-300 and hi<=900 for _,lo,hi in bounds)
 old={'hhea':[original['hhea'].ascent,original['hhea'].descent,original['hhea'].lineGap],
      'OS2_typo':[original['OS/2'].sTypoAscender,original['OS/2'].sTypoDescender,original['OS/2'].sTypoLineGap],
      'OS2_win':[original['OS/2'].usWinAscent,original['OS/2'].usWinDescent]}
 font=TTFont(src,lazy=True,recalcBBoxes=False,recalcTimestamp=False)
 # Match the 1000-upem existing Bébas display font horizontal layout metric;
 # every original outline fits with positive top and bottom padding.
 font['hhea'].ascent=900;font['hhea'].descent=-300;font['hhea'].lineGap=0
 os2=font['OS/2'];os2.sTypoAscender=900;os2.sTypoDescender=-300;os2.sTypoLineGap=0
 os2.usWinAscent=900;os2.usWinDescent=300
 font.save(out,reorderTables=None);font.close()
 after=TTFont(out,lazy=True)
 changed=[tag for tag in original.reader.keys() if original.reader[tag]!=after.reader[tag]]
 assert set(changed)<= {'head','hhea','OS/2'},changed
 assert after.getBestCmap()==original.getBestCmap()
 # All glyph and shaping/name/license byte tables unchanged by design;
 # head is allowed to differ only in font checksum adjustment.
 assert original.reader['head'][:8]==after.reader['head'][:8]
 assert original.reader['head'][12:]==after.reader['head'][12:]
 reports.append({'font':name,'source_sha256':expected,'output_sha256':sha(out),'old_metrics':old,'new_metrics':{'hhea':[900,-300,0],'OS2_typo':[900,-300,0],'OS2_win':[900,300]},'glyph_bounds':bounds,'min_y':min(g[1] for g in bounds),'max_y':max(g[2] for g in bounds),'changed_tables':changed,'unchanged_outline_shaping_advance_name_license':True})
 original.close();after.close()
print(json.dumps(reports,indent=2))
