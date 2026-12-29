import argparse,json,hashlib,math,pathlib,numpy as np
from PIL import Image,ImageDraw
P=argparse.ArgumentParser();P.add_argument("raw",type=pathlib.Path);p=P.parse_args().raw
arms=['stock','exposure','sky','ambient','direct','all','negative']; keys=['sun_gray','sun_white','shade_gray','shade_white']; c=1.65*900/(2*9*math.tan(math.radians(25))); logical_centers=[(800-c,450-c),(800+c,450-c),(800-c,450+c),(800+c,450+c)]; centers=[(round(x*960/1600),round(y*540/900)) for x,y in logical_centers]
assert centers==[(374,164),(586,164),(374,376),(586,376)]
M={};A={}; board=Image.new('RGB',(960*2,4*290),(14,18,24)); draw=ImageDraw.Draw(board)
for i,arm in enumerate(arms):
 f=p/arm/'00-physical-meter.png'; raw=f.read_bytes(); im=Image.open(f);im.load();assert im.size==(960,540); a=np.array(im.convert('RGB'),np.int16);A[arm]=a
 cards={}
 for label,(x,y) in zip(keys,centers):
  ar=a[y-5:y+6,x-5:x+6]; l=ar@[.2126,.7152,.0722]; cards[label]={'center_rgb8':a[y,x].tolist(),'median_rgb8':np.median(ar.reshape(-1,3),0).tolist(),'median_display_luma8':float(np.median(l)),'p05':float(np.percentile(l,5)),'p95':float(np.percentile(l,95)),'fraction_clipped_any_channel':float((ar.max(2)>=250).mean()),'fraction_black':float((ar.max(2)<=8).mean())}
 t={k:v['median_display_luma8'] for k,v in cards.items()};order={'sun_gray_gt_shade_gray':t['sun_gray']>t['shade_gray']+5,'sun_white_gt_shade_white':t['sun_white']>t['shade_white']+5,'sun_white_gt_gray':t['sun_white']>t['sun_gray']+10,'shade_white_gt_gray':t['shade_white']>t['shade_gray']+3}
 M[arm]={'sha256':hashlib.sha256(raw).hexdigest(),'actual_luma8':t,'cards':cards,'original_order_checks':order}
 x=(i%2)*960;y=(i//2)*290; cropped=im.crop((280,90,680,450)); cropped.thumbnail((720,260));board.paste(cropped,(x+250,y+22));draw.text((x+14,y+3),arm.upper()+' / actual RED raw card image',fill=(255,255,255)); draw.text((x+14,y+40),'sun gray / white\n%.1f / %.1f\nshade gray / white\n%.1f / %.1f'%(t['sun_gray'],t['sun_white'],t['shade_gray'],t['shade_white']),fill=(220,220,220),spacing=9)
for a in arms:
 M[a]['raw_delta_luma8_vs_stock']={k:M[a]['actual_luma8'][k]-M['stock']['actual_luma8'][k] for k in keys}; M[a]['actual_whole_pixel_abs_delta_vs_stock']=float(np.abs(A[a]-A['stock']).mean())
report={'scope':'independent image-only evaluation of seven actual official RED raw meter images; no actual authoritative logical projection report; no ordinary view frames or scene/seat parity proof','actual_official_red_preserved':True,'pinned_project_logical_viewport':[1600,900],'actual_framebuffer_dimensions':[960,540],'source_analytic_logical_centers':dict(zip(keys,logical_centers)),'source_analytic_pixel_centers':dict(zip(keys,centers)),'source_formula':'card offsets +/-1.65m, source camera vertical9m, vertical fov50deg, pinned project logical1600x900 then exact physical framebuffer960x540 scale','stock_negative_raw_png_equal':M['stock']['sha256']==M['negative']['sha256'],'stock_negative_decoded_equal':np.array_equal(A['stock'],A['negative']),'arms':M}
(p/'independent-actual-red-meter-image-only.json').write_text(json.dumps(report,indent=2)+'\n');board.save(p/'actual-red-meter-image-only-board.jpg',quality=92)
print(json.dumps({a:{'luma':M[a]['actual_luma8'],'delta':M[a]['raw_delta_luma8_vs_stock'],'order':M[a]['original_order_checks'],'whole_abs':M[a]['actual_whole_pixel_abs_delta_vs_stock']} for a in arms},indent=2));print('stock negative',report['stock_negative_raw_png_equal'])
