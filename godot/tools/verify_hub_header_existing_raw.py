# Strict read-only verifier for existing official native Hub raw, not a workflow rerun.
import hashlib,json,pathlib,re,sys,zipfile,posixpath
from PIL import Image
from io import BytesIO
root_file=pathlib.Path(sys.argv[1])
raw=root_file.read_bytes()
if len(raw)!=6746741 or hashlib.sha256(raw).hexdigest()!="ba47b3df33c541309b9e037c0f3f13d5b42c245222976fc4f54c96d4e1e9f830":
    raise ValueError("not exact official immutable raw artifact 18270806260")
archive=zipfile.ZipFile(BytesIO(raw))
if archive.testzip() is not None or len(set(archive.namelist()))!=len(archive.namelist()):
    raise ValueError("invalid or ambiguous ZIP")
root=zipfile.Path(archive);errors=[];reports={}
selected=json.loads((root/'selected-vulkan-device.json').read_text())
def require(v,n):
    if not v:raise ValueError(n)
def unique(pairs):
    result={}
    for k,v in pairs:
        if k in result:raise ValueError("duplicate key "+k)
        result[k]=v
    return result
def load(s):return json.loads(s,object_pairs_hook=unique)
def resolved(g):
    require(len(g)==13,"13 actual original controls")
    by={x['path']:x for x in g}
    require(len(by)==13,"unique actual full control paths")
    expected={'ReturnToGame','CareerHero',*(f'Destination_{i:02d}' for i in [2,3,4,5,6,7,8,9,10,11,12])}
    require({posixpath.basename(k) for k in by}==expected,"exact original control names")
    result=[]
    for row in g:
        require(set(row)=={'path','next','previous'},"actual graph row schema")
        endpoints=[posixpath.normpath(row['path']+'/'+row[d]) for d in ('next','previous')]
        require(all(x in by for x in endpoints),"actual relative focus targets resolve uniquely")
        require(posixpath.normpath(endpoints[0]+'/'+by[endpoints[0]]['previous'])==row['path'] and posixpath.normpath(endpoints[1]+'/'+by[endpoints[1]]['next'])==row['path'],"actual reciprocal focus edges")
        result.append(tuple(posixpath.basename(k) for k in [row['path'],*endpoints]))
    # No disconnected subcycle, self-edge or missing destination.
    edges={p:n for p,n,_ in result};visited=set();p='ReturnToGame'
    for _ in range(13):
        require(p not in visited,"actual single focus ring")
        visited.add(p);p=edges[p]
    require(p=='ReturnToGame' and visited==expected,"actual complete reciprocal ring")
    return result
def same_graph(a,b):
    require(resolved(a)==resolved(b),"identical named resolved control graph")
    forward={};reverse={}
    for old,new in zip(a,b):
        for k in ('path','next','previous'):
            ap=old[k].split('/');bp=new[k].split('/')
            require(len(ap)==len(bp),"original parent path depth")
            for x,y in zip(ap,bp):
                m=re.fullmatch(r'(@[A-Za-z][A-Za-z0-9_]*)@(\d+)',x)
                if not m:
                    require(x==y,"exact non-anonymous original path segment")
                    continue
                n=re.fullmatch(r'(@[A-Za-z][A-Za-z0-9_]*)@(\d+)',y)
                require(n and m.group(1)==n.group(1),"same anonymous engine class")
                require(forward.get(x,y)==y and reverse.get(y,x)==x,"bijection of anonymous engine names")
                forward[x]=y;reverse[y]=x
    require(len(forward)==len(reverse)==9,"exact nine anonymous parent identities")
    return True
for phase in ("fresh","on","negative","disable","off"):
    try:
        d=root/("prefs-"+phase)
        require((d/'exit-code.txt').read_text().strip()=="0","actual saved phase rc")
        q=[load(s.removeprefix('MENU DESTINATION BRIEF ACTUAL ')) for s in (d/'engine.log').read_text().splitlines() if s.startswith('MENU DESTINATION BRIEF ACTUAL ')]
        require(len(q)==1 and q[0]['failures']==0 and q[0]['checks']>=2 and q[0]['headless_layout_only'],"actual persisted preference assertions")
    except Exception as e:errors.append("prefs "+phase+": "+str(e))
for arm in ("stock","positive","negative"):
    for kind in ("headless","native"):
        try:
            d=root/(kind+"-"+arm)
            require((d/'exit-code.txt').read_text().strip()=="0","actual process rc")
            log=(d/'engine.log').read_text()
            q=[load(s.removeprefix('MENU DESTINATION BRIEF ACTUAL ')) for s in log.splitlines() if s.startswith('MENU DESTINATION BRIEF ACTUAL ')]
            require(len(q)==1 and q[0]['failures']==0 and q[0]['checks']>=45 and q[0]['expected_on']==(arm=='positive'),"actual UI assertions")
            report=q[0]
            require(report['actual_native']==(kind=='native'),"actual render/headless boundary")
            actual=[r for r in report['rows'] if 'viewport' in r]
            require([r['viewport'] for r in actual]==[[1600,900],[1280,720],[960,540],[720,400]],"actual four viewport rows")
            require([r['effective'] for r in actual]==([True,True,True,False] if arm=='positive' else [False]*4),"actual optional layout policy")
            if kind=='native':
                native=load((d/'raw'/'actual.json').read_text())
                require(native==report,"actual native report and console exact")
                live=(d/'x11-live.txt').read_text()
                require(re.search(r'(?m)^\s*dimensions:\s+1920x1080 pixels',live) and re.search(r'(?m)^name of display:\s*:\d+',live),"actual X11")
                adapter=re.search(r'(?m)^Vulkan [^\n]*? - Forward\+ - Using Device #(\d+): [^\n]*? - (.+?)\s*$',log)
                require(adapter and int(adapter.group(1))==selected['index'] and adapter.group(2).strip()==selected['name'],"actual selected CPU Vulkan")
                images={r['name']:r for r in report['rows'] if 'sha256' in r}
                for name in ("hub-1600x900","hub-1280x720","hub-960x540","hub-720x400","hub-bowling-brief"):
                    require(name in images,"missing actual native frame "+name)
                for name,r in images.items():
                    f=d/'raw'/(name+'.png')
                    require(hashlib.sha256(f.read_bytes()).hexdigest()==r['sha256'],"actual PNG SHA")
                    require(r['renderer']=='forward_plus' and r['driver']=='vulkan' and r['adapter']==selected['name'],"actual native adapter")
                    with Image.open(BytesIO(f.read_bytes())) as im:
                        im.load();require(im.size==tuple(r['size']),"actual decoded dimensions")
            reports[(kind,arm)]=actual
        except Exception as e:errors.append(kind+" "+arm+": "+str(e))
for kind in ("headless","native"):
    try:
        a=reports[(kind,"stock")];b=reports[(kind,"negative")];c=reports[(kind,"positive")]
        require(a==b,"stock and explicit negative exact actual GUI geometry/focus")
        require({k:v for k,v in a[-1].items() if k!="graph"}=={k:v for k,v in c[-1].items() if k!="graph"} and same_graph(a[-1]["graph"],c[-1]["graph"]),"narrow positive fallback exact original except bijective generated IDs")
        for old,new in zip(a[:3],c[:3]):
            require(same_graph(old['graph'],new['graph']) and old['back']==new['back'],"original focus graph and Return")
            require(new['hero']==old['hero'] and new['scroll']==old['scroll'] and new['back']==old['back'],"original hero/scroll/Return actual geometry unchanged")
            host=new['brief_host'];brief=new['brief']
            require(new['full_visible_labels'] is True and brief[3]>0 and brief[3]<=76 and host[0]<=brief[0] and host[1]<=brief[1] and brief[0]+brief[2]<=host[0]+host[2]+.01 and brief[1]+brief[3]<=host[1]+host[3]+.01,"actual full title/label and briefing contained in original header")
    except Exception as e:errors.append(kind+" geometry parity: "+str(e))
result={"acceptance":not errors,"physical_gpu_qualified":False,"editorial_accepted":False,"ordinary_web_source_ast_only":True,"ordinary_web_actual_route":False,"errors":errors}
result.update({"original_official_run":52820587963,"original_official_conclusion":"failure","offline_existing_artifact":18270806260,"graph_equivalence":"exact_named_reciprocal_single_ring_and_nine_anonymous_name_bijection"})
print(result);sys.exit(bool(errors))
