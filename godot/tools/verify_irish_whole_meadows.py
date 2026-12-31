import json, math, pathlib, sys
from PIL import Image, ImageChops, ImageStat

def insist(ok, message):
    if not ok: raise ValueError(message)

def read(root, name, revision):
    obj = json.loads((root/name/'terrain.json').read_text())
    insist(obj['source_sha'] == revision and obj['arm'] == name.removeprefix('native-'), 'identity '+name)
    insist(obj['failures'] == 0 and obj['checks'] > 15, 'actual scene failure '+name)
    insist(len(obj['rays']) == 12 and all(x['terrain'] and abs(x['actual_y']-x['expected_y']) < .025 for x in obj['rays']), 'actual terrain rays '+name)
    insist(len(obj['transects']) == 7 and len(obj['cross']) == 7 and all(len(t['points'])==216 for t in obj['transects']), 'coverage '+name)
    return obj

def compare(root,revision):
    a,b,c = [read(root,n,revision) for n in ('stock','positive','negative')]
    for key in ('opening','cross','transects','hydro','shoulder_samples'):
        insist(a[key] == c[key], 'stock/negative numeric parity '+key)
    insist(a['opening']==b['opening'], 'old opening exact parity')
    insist(b['active'] and not a['active'] and not c['active'], 'active flag')
    rises=[t for t in b['transects'] if t['up']>=10 and t['down']>=60 and t['upslope_segments']>=3]
    insist(len(rises)>=5, 'repeated uphill/downhill')
    gain=sum(t['up'] for t in b['transects'])-sum(t['up'] for t in a['transects'])
    insist(gain>=70, 'meaningful additional physically uphill segments')
    differences=[abs(aa-bb) for x,y in zip(a['cross'],b['cross']) for aa,bb in zip(x['samples'],y['samples'])]
    insist(sum(x>1.0 for x in differences)>=100, 'whole-cross-section height variation')
    insist(len(a['shoulder_samples'])==len(b['shoulder_samples'])==288,'all three pond shoulders covered')
    grades=[]
    for old,new in zip(a['shoulder_samples'],b['shoulder_samples']):
        insist(old[:5]==new[:5],'fixed physical shoulder sample')
        og=math.hypot(*old[-2:]); ng=math.hypot(*new[-2:])
        grades.append(ng)
        insist(ng<=.75 or (og>.75 and ng<=og+.05),'new excessive pond skirt gradient '+str(new))
    ponds=b['hydro'][:3];river=b['hydro'][3:]
    insist(len(ponds)==3 and len(river)==85 and {p['id'] for p in ponds}=={0,1,2},'water coverage')
    insist(all(.04<p['depth']<.35 for p in river) and all(p['id']==3 for p in river), 'shallow actual brook')
    insist(all(x['level']>y['level'] for x,y in zip(river,river[1:])),'water actual downhill')
    na,nb = [read(root,n,revision) for n in ('native-stock','native-positive')]
    insist(na['renderer']==nb['renderer']=='forward_plus','actual native renderer')
    insist(len(na['images'])==len(nb['images'])==7,'matched captured views')
    stats=[]
    for x,y in zip(na['images'],nb['images']):
        insist(x['name']==y['name'] and x['width']==y['width']==1280 and x['height']==y['height']==720,'native frame contract')
        if x['name']!='ready':
            for key in ('aim','eye_agl','fov'):insist(x['pose'][key]==y['pose'][key],'fixed inspection pose '+key)
            insist(x['pose']['position'][::2]==y['pose']['position'][::2],'fixed world xz')
        im1=Image.open(root/'native-stock'/(x['name']+'.png')).convert('RGB')
        im2=Image.open(root/'native-positive'/(x['name']+'.png')).convert('RGB')
        insist(im1.size==im2.size==(1280,720),'decoded PNG size')
        insist(max(im1.getextrema()[0])-min(im1.getextrema()[0])>20 and max(im2.getextrema()[0])-min(im2.getextrema()[0])>20,'nonblank actual pixels')
        diff=ImageChops.difference(im1,im2)
        stats.append({'view':x['name'],'mean_abs_rgb':ImageStat.Stat(diff).mean})
    report={'source':revision,'numeric_pass':True,'rising_transects':len(rises),'additional_uphill_samples':gain,'changed_cross_posts_gt1m':sum(x>1. for x in differences),'max_cross_height_delta_m':max(differences),'max_pond_shoulder_gradient':max(grades),'pond_depths_m':[p['depth'] for p in ponds],'brook_samples':len(river),'brook_depth_range_m':[min(p['depth'] for p in river),max(p['depth'] for p in river)],'native_frame_count':14,'decoded_native_differences':stats,'art_approved':False,'browser_qualified':False}
    return report

if __name__=='__main__':
    root=pathlib.Path(sys.argv[1]);out=compare(root,sys.argv[2])
    (root/'independent-review.json').write_text(json.dumps(out,indent=2)+'\n')
    print(json.dumps(out))
