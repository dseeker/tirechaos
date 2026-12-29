#!/usr/bin/env python3
"""Versioned actual-game showcase candidate builder; never captures, fetches media or publishes."""
import argparse, datetime as dt, hashlib, json, math, os, re, shutil, stat, subprocess as sp, tempfile, zipfile
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat

TAG=re.compile(r"v\d+\.\d+\.\d+(?:-[a-zA-Z0-9][a-zA-Z0-9.-]*)?\Z")
SHA=re.compile(r"[a-f0-9]{64}\Z")
COMMIT=re.compile(r"[a-f0-9]{40}\Z")
ID=re.compile(r"[a-z0-9][a-z0-9_-]{0,47}\Z")
CATEGORIES={"everest-freefall","dolomites-impact","chain-reaction","swiss-snow","water-skip","caldera-heat","avalanche","trial"}
HOOK={"everest-freefall","dolomites-impact","chain-reaction","avalanche"}
CAMERA_TYPES={"skate","formation-drone","impact-orbit","wide","close-follow"}
CORE_CAMERAS={"skate","formation-drone","impact-orbit","wide"}
LENS_EFFECTS={"sun_flare","distortion","chromatic_aberration","depth_of_field","film_noise","lens_dirt"}
REVIEW_CHECKS={"actual_event_visible","camera_composition","motion_continuity","lighting_and_materials","effects_and_debris","no_loading_or_menu","physics_and_visuals_match","released_settings_verified"}
FINAL_CHECKS={"full_video_decoded_review","hook_and_pacing","event_clarity","continuity_and_crops","audio_mix_and_sync","titles_and_version","rights_and_provenance","no_unreleased_features"}
WIDTH,HEIGHT,FPS=1280,720,30
TITLE_SECONDS,END_SECONDS=2,3
class Rejected(ValueError):pass
def need(ok,reason):
    if not ok:raise Rejected(reason)
def sha(path):
    h=hashlib.sha256()
    with Path(path).open("rb") as f:
        for chunk in iter(lambda:f.read(1024*1024),b""):h.update(chunk)
    return h.hexdigest()
def write_json(path,value):
    Path(path).write_text(json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+"\n")
def unique_object(pairs):
    result={}
    for key,value in pairs:
        need(key not in result,f"duplicate JSON key {key}");result[key]=value
    return result
def strict_json(value):
    return json.loads(value,object_pairs_hook=unique_object,parse_constant=lambda x:(_ for _ in ()).throw(Rejected(x)))
def json_file(path):
    need(path.stat().st_size<=16*1024**2,"oversized JSON")
    return strict_json(path.read_text())
def exact_identity(tag,commit):
    need(isinstance(tag,str) and TAG.fullmatch(tag),"invalid release tag")
    need(isinstance(commit,str) and COMMIT.fullmatch(commit),"invalid release commit")
def path_inside(root,rel,suffix=None):
    need(isinstance(rel,str) and rel and not rel.startswith("/") and "\\" not in rel,"invalid relative path")
    p=Path(rel);base=root.resolve();target=base/p
    need(not any(x in (".","..") for x in p.parts) and target.resolve().is_relative_to(base),"outside capture bundle")
    need(not any((base/Path(*p.parts[:i])).is_symlink() for i in range(1,len(p.parts)+1)),"symlink in capture bundle")
    need(target.is_file(),f"missing capture file: {rel}")
    if suffix:need(target.suffix.lower()==suffix,f"unexpected file type: {rel}")
    return target
def evidence_file(root,record,suffix=None):
    need(isinstance(record,dict) and SHA.fullmatch(str(record.get("sha256",""))),"evidence SHA missing")
    p=path_inside(root,record.get("path"),suffix);need(sha(p)==record["sha256"],f"evidence changed: {record['path']}")
    return p
def review_ok(review,keys,label):
    need(isinstance(review,dict) and review.get("status")=="accepted",f"{label} not accepted")
    need(isinstance(review.get("reviewer"),str) and review["reviewer"].strip(),f"{label} reviewer missing")
    try:
        when=dt.datetime.fromisoformat(review["reviewed_utc"].replace("Z","+00:00"))
        need(when.tzinfo is not None,f"{label} review time lacks timezone")
    except (ValueError,KeyError,AttributeError):raise Rejected(f"{label} review time invalid")
    need(isinstance(review.get("notes"),str) and len(review["notes"].strip())>=24,f"{label} needs concrete observations")
    checks=review.get("checks",{})
    need(isinstance(checks,dict) and set(checks)==keys and all(v is True for v in checks.values()),f"{label} incomplete editorial review")
def vector(value,label):
    need(isinstance(value,list) and len(value)==3 and all(isinstance(x,(int,float)) and not isinstance(x,bool) and math.isfinite(x) for x in value),f"{label} invalid xyz")
def transform(value,label):
    need(isinstance(value,list) and len(value)==4, f"{label} needs position and full basis")
    for v in value:vector(v,label)
    basis=value[1:]
    for i,a in enumerate(basis):
        need(abs(sum(x*x for x in a)-1.0)<=.005,f"{label} nonunit basis")
        for b in basis[i+1:]:need(abs(sum(x*y for x,y in zip(a,b)))<=.005,f"{label} nonorthogonal basis")
    a,b,c=basis
    det=a[0]*(b[1]*c[2]-b[2]*c[1])-a[1]*(b[0]*c[2]-b[2]*c[0])+a[2]*(b[0]*c[1]-b[1]*c[0])
    need(abs(det-1.0)<=.01,f"{label} basis orientation")
def camera_review(capture,take):
    kind=capture.get("camera_type")
    need(kind in CAMERA_TYPES and take.get("camera_type")==kind,"unverified actual camera category")
    name=capture["camera"].lower().replace("_"," ").replace("-"," ")
    labels={"skate":("skate",),"formation-drone":("formation",),
            "impact-orbit":("impact orbit","moving impact","wildlife orbit"),
            "wide":("wide","aerial","vista","cliff reveal","field overview","top down","field side","overhead","snow slab release","drone"),
            "close-follow":("close","chase","follow","descent","airborne tumble")}
    matched=any(x in name for x in labels[kind])
    need(matched and not (kind=="wide" and "formation" in name),"camera category disagrees with actual source camera")
    effects=capture.get("lens_effects",{});review=take["review"].get("lens_effects",{})
    need(isinstance(effects,dict) and set(effects)==LENS_EFFECTS and isinstance(review,dict) and set(review)==LENS_EFFECTS,"actual lens and visual review coverage must be recorded")
    for effect in LENS_EFFECTS:
        e=effects[effect];v=review[effect]
        need(type(e.get("implemented")) is bool and type(e.get("active")) is bool and isinstance(e.get("source"),str) and e["source"].strip(),"lens implementation/active source evidence missing")
        need(not e["active"] or (e["implemented"] and e.get("value") is not None),"active effect without actual value")
        need(type(v.get("visible")) is bool and isinstance(v.get("notes"),str) and len(v["notes"].strip())>=12,"actual lens visual observation missing")
        need(not v["visible"] or (e["implemented"] and e["active"]),"visible lens claim without actual active engine state")
    return kind,effects,review
def coverage(takes):
    need(CORE_CAMERAS<={t["camera_type"] for t in takes},"montage missing Skate/Formation Drone/impact orbit/wide actual cameras")
    scenes={}
    for t in takes:
        c=t["capture"];key=(c["scene"],c["world"]);scene=scenes.setdefault(key,{"scene":key[0],"world":key[1],"takes":[]})
        scene["takes"].append({"id":t["id"],"camera_type":t["camera_type"],"camera":c["camera"],
                               "visible_engine_effects":sorted(k for k,v in t["lens_review"].items() if v["visible"])})
    effects={}
    for k in sorted(LENS_EFFECTS):
        available=any(t["lens_effects"][k]["implemented"] for t in takes)
        shown=[t["id"] for t in takes if t["lens_review"][k]["visible"]]
        need(not available or shown,f"implemented camera effect {k} not visibly demonstrated; capture another take")
        effects[k]={"status":"shown" if shown else "not-implemented (source evidence recorded)","takes":shown}
    return {"scenes":list(scenes.values()),"lens_effects":effects}
def actual_camera_frames(rows,kind):
    poses=[]
    for f in rows:
        pose=f.get("camera_pose");transform(pose,"actual camera pose")
        fov=f.get("camera_fov")
        need(isinstance(fov,(float,int)) and not isinstance(fov,bool) and math.isfinite(fov) and 5<=fov<=170,"actual camera FOV missing")
        poses.append(pose)
    if kind in {"skate","formation-drone","impact-orbit"}:
        a=poses[0]
        need(any(math.dist(p[0],a[0])>.05 or any(math.dist(p[i],a[i])>.02 for i in range(1,4)) for p in poses[1:]),"action camera has no measured motion")
def trace_event(trace,capture,first_tick,last_tick):
    need(trace.stat().st_size<=128*1024**2,"oversized trace")
    e=capture.get("event",{})
    need(type(e.get("seq")) is int and type(e.get("physics_tick")) is int and isinstance(e.get("name"),str),"missing actual event")
    need(first_tick<=e["physics_tick"]<=last_tick,"qualified event outside edited shot")
    need(e["name"] not in {"sample","session_start","session_end","ready","launch"},"passive/setup event")
    session=actual=None;seq,tick=0,-1
    with trace.open() as f:
        for line in f:
            row=strict_json(line)
            need(type(row.get("seq")) is int and row["seq"]>seq and type(row.get("physics_tick")) is int and row["physics_tick"]>=tick,"trace order regressed")
            seq,tick=row["seq"],row["physics_tick"]
            if row["event"]=="session_start":
                need(session is None,"mixed sessions");session=row["data"]
            if seq==e["seq"]:actual=row
    need(session and session.get("renderer")==capture["renderer"] and session.get("engine")==capture["engine"] and isinstance(session.get("display_driver"),str) and session["display_driver"] not in ("","headless"),"trace native renderer/engine absent")
    need(actual and actual["event"]==e["name"] and actual["physics_tick"]==e["physics_tick"] and isinstance(actual.get("data"),dict) and actual["data"],"actual trace event absent/empty")
    return actual
def decode_frames(root,rows):
    names,ticks,decoded,minis=[],[],[],[]
    run=0
    for i,f in enumerate(rows):
        need(f.get("index")==i and type(f.get("physics_tick")) is int and f["physics_tick"]>=0,"frame index/tick")
        if ticks:need(f["physics_tick"]>=ticks[-1],"frame tick regressed")
        p=evidence_file(root,f,".png");need(p not in names,"reused raw frame file")
        with Image.open(p) as raw:
            need(raw.format=="PNG" and getattr(raw,"n_frames",1)==1 and WIDTH<=raw.width<=3840 and HEIGHT<=raw.height<=2160 and raw.width*9==raw.height*16,"invalid 720p+ actual PNG")
            im=raw.convert("RGB");im.load();d=hashlib.sha256(im.tobytes()).hexdigest()
            minis.append(im.resize((64,36),Image.Resampling.BOX))
        run=run+1 if decoded and decoded[-1]==d else 0
        need(run<=3,"repeated decoded frames");names.append(p);ticks.append(f["physics_tick"]);decoded.append(d)
    need(len(set(decoded))/len(decoded)>=.95,"repeated decoded frames")
    need(ticks[-1]>ticks[0] and len(set(ticks))>=len(rows)/2,"actual solver evidence not advancing")
    motion=[sum(ImageStat.Stat(ImageChops.difference(a,b)).mean)/3 for a,b in zip(minis,minis[1:])]
    need(sum(v>=.3 for v in motion)/len(motion)>=.60,"too static")
    return names,ticks,decoded
def media_run(args):
    p=sp.run(args,stdout=sp.PIPE,stderr=sp.PIPE,text=True,timeout=600)
    if p.returncode:raise Rejected(f"{Path(args[0]).name} failed: {p.stderr[-1500:]}")
    return p.stdout
def ffprobe(path):
    return strict_json(media_run(["ffprobe","-v","error","-protocol_whitelist","file,pipe","-show_streams","-show_format","-of","json",str(path)]))
def ffmpeg(*args):
    return media_run(["ffmpeg","-hide_banner","-loglevel","error","-nostdin","-y","-protocol_whitelist","file,pipe",*map(str,args)])
def audio_duration(path,duration):
    info=ffprobe(path)
    need(len(info["streams"])==1 and info["streams"][0]["codec_type"]=="audio" and float(info["format"]["duration"])>=duration-.02,"audio does not cover cut")
def validate_take(bundle,take,tag,commit):
    ident=take.get("id")
    need(isinstance(ident,str) and ID.fullmatch(ident),"invalid take id")
    need(take.get("category") in CATEGORIES and take.get("availability")=="released","invalid category/unreleased take")
    review_ok(take.get("review"),REVIEW_CHECKS,ident)
    cp=evidence_file(bundle,take["capture"],".json");c=json_file(cp);root=cp.parent
    need(c.get("format")==1 and c.get("source_commit")==commit and c.get("release_tag")==tag,"stale capture")
    need(c.get("renderer")=="forward_plus" and c.get("technical_gate_passed") is True and c.get("editorial_accepted") is False and c.get("availability")=="released","native technical gate failed, unreleased, or raw capture self-approved")
    for key in ("adapter","driver","engine","quality","scene","world","tire","camera"):
        need(isinstance(c.get(key),str) and c[key].strip(),f"missing {key}")
    need(isinstance(c.get("flags"),list) and all(isinstance(x,str) for x in c["flags"]) and type(c.get("staged")) is bool and type(c.get("seed")) is int and c.get("fps")==FPS,"incomplete settings")
    need(isinstance(c.get("quality_actual"),dict) and bool(c["quality_actual"]),"actual renderer quality state missing")
    if c["staged"]:transform(c.get("initial_pose"),"staged pose");vector(c.get("initial_velocity"),"staged velocity");vector(c.get("initial_spin"),"staged spin")
    rows=c.get("frames",[]);need(isinstance(rows,list) and 90<=len(rows)<=150,"raw 3–5s required")
    names,ticks,decoded=decode_frames(root,rows)
    first,end=take.get("trim_start_frame"),take.get("trim_end_frame")
    need(type(first) is int and type(end) is int and 0<=first<end<=len(rows) and 90<=end-first<=150,"trim must retain 3–5s")
    kind,effects,lens_review=camera_review(c,take);actual_camera_frames(rows[first:end],kind)
    trace=evidence_file(root,c["trace"],".jsonl");event=trace_event(trace,c,ticks[first],ticks[end-1])
    event_index=min(range(first,end),key=lambda i:abs(ticks[i]-event["physics_tick"]))
    game_audio=None
    if "engine_audio" in c:
        a=c["engine_audio"];need(a.get("source")=="actual-game-recording","fake game audio")
        game_audio=evidence_file(root,a,".wav");audio_duration(game_audio,len(rows)/FPS)
    return dict(id=ident,category=take["category"],camera_type=kind,lens_effects=effects,lens_review=lens_review,capture=c,capture_path=cp,trace_path=trace,names=names[first:end],event_frame=names[event_index],event_index=event_index,event=event,decoded=decoded[first:end],seconds=(end-first)/FPS,game_audio=game_audio,audio_start=first/FPS)
def validate_still(bundle,item,tag,commit):
    need(item.get("release_tag")==tag and item.get("source_commit")==commit and item.get("renderer")=="forward_plus" and item.get("kind") in {"garage","menu","stage-selection"},"stale UI still")
    p=evidence_file(bundle,item,".png");r=json_file(evidence_file(bundle,item["capture_report"],".json"))
    need(r.get("source_commit")==commit and r.get("release_tag")==tag and r.get("renderer")=="forward_plus" and r.get("technical_gate_passed") is True and r.get("image_sha256")==item["sha256"],"UI still not tied to actual native capture")
    with Image.open(p) as im:need(im.format=="PNG" and im.width>=WIDTH and im.height>=HEIGHT,"UI still too small");im.load()
    return p
def authorized_audio(bundle,r,duration):
    need(r.get("kind") in {"sound-original","user-supplied-authorized","original-owned-recording"},"original or user-authorized soundtrack required")
    need(isinstance(r.get("provenance"),str) and len(r["provenance"].strip())>=12,"soundtrack provenance missing")
    a=json_file(evidence_file(bundle,r["authorization"],".json"))
    need(a.get("audio_sha256")==r.get("sha256") and a.get("authorized_for_showcase") is True and a.get("kind")==r["kind"] and isinstance(a.get("source_reference"),str) and a["source_reference"].strip(),"authorization does not cover supplied bytes")
    p=evidence_file(bundle,r,".wav");audio_duration(p,duration);return p
def validate_manifest(bundle,tag,commit):
    exact_identity(tag,commit);m=json_file(path_inside(bundle,"manifest.json",".json"))
    need(m.get("format")==1 and m.get("source_commit")==commit and m.get("release_tag")==tag,"different release manifest")
    need(isinstance(m.get("title"),str) and 1<=len(m["title"])<=48 and isinstance(m.get("description"),str) and 20<=len(m["description"])<=500,"title/description required")
    takes=m.get("takes",[]);need(isinstance(takes,list) and 5<=len(takes)<=10,"5–10 qualified takes required")
    need(len({x.get("id") for x in takes})==len(takes) and takes[0].get("category") in HOOK,"duplicate take or weak opening")
    cats={x.get("category") for x in takes}
    need(len(cats)>=5 and "everest-freefall" in cats and bool(cats&{"dolomites-impact","chain-reaction"}) and bool(cats&{"swiss-snow","water-skip","caldera-heat"}) and {"avalanche","trial"}<=cats,"core event coverage missing")
    if len(takes)<7:need(isinstance(m.get("coverage_notes"),str) and len(m["coverage_notes"].strip())>=40,"short cut requires reviewed omissions")
    approved=[validate_take(bundle,t,tag,commit) for t in takes]
    coverage(approved)
    need(len({t["capture_path"] for t in approved})==len(approved) and len({sha(t["trace_path"]) for t in approved})==len(approved),"duplicate source capture/trace")
    flat=[h for t in approved for h in t["decoded"]];need(len(set(flat))/len(flat)>=.95,"montage reuses decoded frames")
    duration=sum(t["seconds"] for t in approved)+TITLE_SECONDS+END_SECONDS;target=m.get("runtime_target_seconds")
    lower=20 if len(takes)<7 else 25
    need(isinstance(target,(int,float)) and not isinstance(target,bool) and math.isfinite(target) and lower<=target<=55 and lower<=duration<=55 and abs(duration-target)<=1.5,"reviewed cut duration mismatch")
    stills=m.get("stills",[]);need(isinstance(stills,list) and len(stills)==2 and "garage" in {x.get("kind") for x in stills} and bool({x.get("kind") for x in stills}&{"menu","stage-selection"}),"actual garage/menu stills required")
    actual_stills=[validate_still(bundle,x,tag,commit) for x in stills]
    soundtrack=authorized_audio(bundle,m["soundtrack"],duration)
    cover_art=m.get("cover_art",[]);need(isinstance(cover_art,list) and len(cover_art) in (0,3),"three approved illustrations or absent")
    covers=[]
    for item in cover_art:
        need(item.get("kind")=="illustrative-cover-art","cover cannot be mislabeled gameplay")
        p=evidence_file(bundle,item,".png");a=json_file(evidence_file(bundle,item["authorization"],".json"))
        need(a.get("art_sha256")==item["sha256"] and a.get("authorized_for_showcase") is True and isinstance(a.get("source_reference"),str) and a["source_reference"].strip(),"cover authorization mismatch")
        with Image.open(p) as im:need(im.format=="PNG" and im.width>=720 and im.height>=720,"cover too small");im.load()
        covers.append(p)
    return m,approved,duration,actual_stills,soundtrack,covers
ENC=["-c:v","libx264","-preset","medium","-crf","18","-pix_fmt","yuv420p","-r",str(FPS),"-g",str(FPS*2),"-threads","2"]
def render_take(names,dest,work):
    frames=work/dest.stem;frames.mkdir()
    for i,p in enumerate(names):
        d=frames/f"frame{i:04d}.png"
        try:os.link(p,d)
        except OSError:shutil.copyfile(p,d)
    ffmpeg("-framerate",FPS,"-start_number",0,"-i",frames/"frame%04d.png","-frames:v",len(names),"-vf",f"scale={WIDTH}:{HEIGHT}:flags=lanczos,setsar=1","-an",*ENC,"-movflags","+faststart",dest);shutil.rmtree(frames)
def game_audio(path,start,duration,dest):
    if path:ffmpeg("-ss",f"{start:.6f}","-i",path,"-t",f"{duration:.6f}","-af","aresample=48000,apad","-ac","2","-c:a","pcm_s16le",dest)
    else:ffmpeg("-f","lavfi","-i","anullsrc=channel_layout=stereo:sample_rate=48000","-t",f"{duration:.6f}","-c:a","pcm_s16le",dest)
def card(image,title,subtitle,dest):
    with Image.open(image) as raw:im=raw.convert("RGB").resize((WIDTH,HEIGHT),Image.Resampling.LANCZOS)
    im=Image.blend(im,Image.new("RGB",im.size,(9,14,16)),.77);d=ImageDraw.Draw(im);d.rectangle((90,270,102,458),fill=(240,178,87))
    f=ImageFont.truetype("DejaVuSans-Bold.ttf",50)
    while d.textbbox((0,0),title,font=f)[2]>WIDTH-235 and f.size>24:f=ImageFont.truetype("DejaVuSans-Bold.ttf",f.size-2)
    d.text((125,290),title,font=f,fill=(247,241,228));d.text((127,390),subtitle,font=ImageFont.truetype("DejaVuSans.ttf",27),fill=(230,187,111));im.save(dest)
def validate_master(path,duration):
    p=ffprobe(path);v=[x for x in p["streams"] if x["codec_type"]=="video"];a=[x for x in p["streams"] if x["codec_type"]=="audio"]
    need(len(v)==len(a)==1 and v[0]["codec_name"]=="h264" and a[0]["codec_name"]=="aac" and (v[0]["width"],v[0]["height"])==(WIDTH,HEIGHT) and v[0]["avg_frame_rate"]=="30/1" and abs(float(p["format"]["duration"])-duration)<=.15,"master format/duration invalid")
    ffmpeg("-i",path,"-map","0:v:0","-map","0:a:0","-f","null","-")
    aud=sp.run(["ffmpeg","-hide_banner","-nostdin","-loglevel","info","-protocol_whitelist","file,pipe","-i",str(path),"-vn","-af","volumedetect","-f","null","-"],stdout=sp.PIPE,stderr=sp.PIPE,text=True,timeout=600)
    peak=re.search(r"max_volume:\s*(-?[0-9.]+) dB",aud.stderr);mean=re.search(r"mean_volume:\s*(-?[0-9.]+) dB",aud.stderr)
    need(aud.returncode==0 and peak and mean and float(peak.group(1))<=-.2 and float(mean.group(1))>-55,"audio mix clipping/muted")
    return dict(duration_seconds=float(p["format"]["duration"]),width=WIDTH,height=HEIGHT,fps=FPS,video="h264",audio="aac",decoded=True,max_audio_dbfs=float(peak.group(1)),mean_audio_dbfs=float(mean.group(1)),sha256=sha(path))
def build(bundle,out,tag,commit):
    m,takes,duration,stills,sound,covers=validate_manifest(bundle,tag,commit)
    need(not out.exists(),"no overwrite of candidate");out.mkdir(parents=True);(out/"clips").mkdir();(out/"stills").mkdir()
    if covers:
        (out/"cover-art").mkdir()
        for i,p in enumerate(covers):shutil.copyfile(p,out/"cover-art"/f"illustrative-cover-{i+1:02d}.png")
    master=out/f"TireChaos-Showcase-{tag}.mp4"
    with tempfile.TemporaryDirectory(prefix="tc-showcase-",dir=out.parent) as tmp:
        work=Path(tmp);segments=[]
        for i,t in enumerate(takes):
            path=out/"clips"/f"{i+1:02d}-{t['id']}.mp4";render_take(t["names"],path,work)
            if t["game_audio"]:
                original=work/f"{i:02d}-silent.mp4";path.rename(original)
                ffmpeg("-i",original,"-ss",f"{t['audio_start']:.6f}","-i",t["game_audio"],"-map","0:v:0","-map","1:a:0","-c:v","copy","-c:a","aac","-b:a","192k","-t",f"{t['seconds']:.6f}","-movflags","+faststart",path);segments.append(original.resolve())
            else:segments.append(path.resolve())
            shutil.copyfile(t["event_frame"],out/"stills"/f"{i+1:02d}-{t['id']}.png")
        for i,p in enumerate(stills):shutil.copyfile(p,out/"stills"/f"ui-{i+1:02d}.png")
        cards=[]
        for name,source,title,subtitle,secs in (("intro",takes[0]["event_frame"],m["title"].upper(),f"REFORGED / {tag}",TITLE_SECONDS),("outro",takes[-1]["event_frame"],"LET GRAVITY DECIDE.",f"PLAY & DOWNLOAD / {tag}",END_SECONDS)):
            image=work/f"{name}.png";dest=image.with_suffix(".mp4");card(source,title,subtitle,image);ffmpeg("-loop",1,"-framerate",FPS,"-i",image,"-t",secs,"-an",*ENC,dest);cards.append(dest.resolve())
        order=[segments[0],cards[0],*segments[1:],cards[1]]
        for i,p in enumerate(order):shutil.copyfile(p,work/f"segment{i:02d}.mp4")
        playlist=work/"concat.txt";playlist.write_text("".join(f"file 'segment{i:02d}.mp4'\n" for i in range(len(order))))
        silence=lambda seconds:dict(game_audio=None,audio_start=0,seconds=seconds)
        audio_order=[takes[0],silence(TITLE_SECONDS),*takes[1:],silence(END_SECONDS)]
        for i,t in enumerate(audio_order):game_audio(t["game_audio"],t["audio_start"],t["seconds"],work/f"audio{i:02d}.wav")
        ap=work/"audio.txt";ap.write_text("".join(f"file 'audio{i:02d}.wav'\n" for i in range(len(audio_order))))
        ffmpeg("-f","concat","-safe",1,"-i",playlist,"-i",sound,"-f","concat","-safe","1","-i",ap,"-map","0:v:0","-filter_complex",f"[1:a]volume=.65[music];[2:a]volume=.8[game];[music][game]amix=inputs=2:duration=first:normalize=0,loudnorm=I=-16:LRA=11:TP=-1.5,afade=t=out:st={duration-1.5}:d=1.5[a]","-map","[a]","-c:v","copy","-c:a","aac","-b:a","192k","-ar","48000","-ac","2","-t",f"{duration:.6f}","-movflags","+faststart",master)
    result=validate_master(master,duration)
    write_json(out/"capture-provenance.json",dict(format=1,release_tag=tag,source_commit=commit,editorial_manifest=m,camera_and_lens_coverage=coverage(takes),take_witnesses=[dict(id=t["id"],camera_type=t["camera_type"],lens_review=t["lens_review"],actual_trace_event=t["event"],capture=t["capture"],event_still_frame=t["event_index"],decoded_frame_hashes=t["decoded"],actual_game_audio_included=t["game_audio"] is not None) for t in takes],encoded_master=result,status="pending-full-decoded-editorial-pass"))
    (out/"PRESS-KIT.md").write_text(f"# {m['title']} — {tag}\n\n{m['description']}\n\n- [Play](https://dseeker.github.io/tirechaos/)\n- [Desktop release](https://github.com/dseeker/tirechaos/releases/tag/{tag})\n\nActual native captures. Staging and score-only tracks disclosed in provenance; cover art is illustration. Candidate only until full editorial review.\n")
    files={str(p.relative_to(out)):sha(p) for p in sorted(out.rglob("*")) if p.is_file()};write_json(out/"asset-hashes.json",files)
    write_json(out/"review-required.json",dict(format=1,release_tag=tag,source_commit=commit,master_sha256=result["sha256"],asset_manifest_sha256=sha(out/"asset-hashes.json"),status="pending",reviewer="",reviewed_utc="",notes="",checks={k:False for k in sorted(FINAL_CHECKS)}));print(json.dumps({"status":"candidate-needs-full-video-review",**result}))
def approve(candidate,approval,tag,commit):
    exact_identity(tag,commit);p=json_file(candidate/"capture-provenance.json");r=json_file(approval)
    need(p.get("source_commit")==commit and p.get("release_tag")==tag and r.get("source_commit")==commit and r.get("release_tag")==tag,"approval for different release")
    video=candidate/f"TireChaos-Showcase-{tag}.mp4";need(sha(video)==p["encoded_master"]["sha256"]==r.get("master_sha256"),"approval master differs")
    asset=candidate/"asset-hashes.json";need(sha(asset)==r.get("asset_manifest_sha256"),"approval asset manifest differs")
    for rel,digest in json_file(asset).items():need(sha(path_inside(candidate,rel))==digest,f"candidate asset modified: {rel}")
    review_ok(r,FINAL_CHECKS,"final full-video");need(not (candidate/"editorial-approval.json").exists(),"approval already exists");write_json(candidate/"editorial-approval.json",r);print("Approved exact bytes only; no publishing performed.")
def unpack(archive,out):
    need(not out.exists(),"bundle already exists")
    with zipfile.ZipFile(archive) as z:
        infos=z.infolist();need(len(infos)<=4000 and sum(x.file_size for x in infos)<=8*1024**3,"archive too large");seen=set()
        for x in infos:
            p=Path(x.filename);need(x.filename and not p.is_absolute() and "\\" not in x.filename and not any(k in (".","..") for k in p.parts) and p not in seen and not stat.S_ISLNK(x.external_attr>>16),"unsafe ZIP path/duplicate/link");seen.add(p)
        out.mkdir(parents=True)
        for x in infos:
            target=out/x.filename
            if x.is_dir():target.mkdir(parents=True,exist_ok=True)
            else:
                target.parent.mkdir(parents=True,exist_ok=True)
                with z.open(x) as src,target.open("xb") as dst:shutil.copyfileobj(src,dst)
def intake(out,tag,commit,run):
    exact_identity(tag,commit);out.mkdir(parents=True,exist_ok=False)
    write_json(out/"capture-request.json",dict(format=1,release_tag=tag,source_commit=commit,production_run=run,status="pending-qualified-current-version-footage",planned_categories=sorted(CATEGORIES),preferred_accepted_shots=7,minimum_accepted_shots=5,required_core_coverage=["everest-freefall","impact","surface","avalanche","trial"],required_camera_types=sorted(CORE_CAMERAS),lens_effects=sorted(LENS_EFFECTS),review_checks=sorted(REVIEW_CHECKS),final_review_checks=sorted(FINAL_CHECKS)))
    print("SHOWCASE PENDING: actual release capture and editorial review required.")
def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="command",required=True)
    for name in ("intake","build","approve"):
        q=sub.add_parser(name);q.add_argument("--tag",required=True);q.add_argument("--commit",required=True)
        if name=="intake":q.add_argument("--run",required=True);q.add_argument("--out",type=Path,required=True)
        if name=="build":q.add_argument("--bundle",type=Path,required=True);q.add_argument("--out",type=Path,required=True)
        if name=="approve":q.add_argument("--candidate",type=Path,required=True);q.add_argument("--review",type=Path,required=True)
    q=sub.add_parser("unpack");q.add_argument("--archive",required=True,type=Path);q.add_argument("--out",required=True,type=Path)
    a=p.parse_args()
    try:
        if a.command=="intake":intake(a.out,a.tag,a.commit,a.run)
        if a.command=="build":build(a.bundle,a.out,a.tag,a.commit)
        if a.command=="approve":approve(a.candidate,a.review,a.tag,a.commit)
        if a.command=="unpack":unpack(a.archive,a.out)
    except (Rejected,KeyError,TypeError,ValueError,OSError,sp.TimeoutExpired,zipfile.BadZipFile) as e:p.exit(2,f"SHOWCASE REJECTED: {e}\n")
if __name__=="__main__":main()
