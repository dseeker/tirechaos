#!/usr/bin/env python3
"""Verify actual private composition logs against independently measured and released logs."""
from pathlib import Path
import argparse,collections,hashlib,json

def require(p, summary):
    s=p.read_text()
    if 'SCRIPT ERROR' in s or 'FAIL ' in s or summary not in s:raise ValueError(f'actual test failed: {p}')
    return s

def rows(p,prefix,count=None):
    lines=[x for x in p.read_text().splitlines() if x.startswith(prefix)]
    if count is not None and len(lines)!=count:raise ValueError(f'actual result coverage differs: {p}, got {len(lines)} expected {count}')
    return lines

def objs(p,prefix,count=None):return [json.loads(x[len(prefix):]) for x in rows(p,prefix,count)]
def sha(b):return hashlib.sha256(b).hexdigest()
def digest_obj(o):return sha(json.dumps(o,sort_keys=True,separators=(',',':')).encode())
def record(base,name):return (base/('xdg-'+name)/'godot/app_userdata/Tire Chaos- Reforged/tire_trials_records.cfg').read_bytes()

def traces(directory,name):
    files=sorted(directory.glob(name+'.jsonl'))+sorted(directory.glob(name+'.session*.jsonl'))
    if not files:raise ValueError(f'no actual trace for {name}')
    events=collections.Counter();n=0;part=[];record_modes=collections.Counter()
    for p in files:
        raw=p.read_bytes();d=[json.loads(s) for s in raw.decode().splitlines()];n+=len(d)
        if not d or d[0]['event']!='session_start' or d[-1]['event']!='session_end' or [x['seq'] for x in d]!=list(range(1,len(d)+1)):raise ValueError(f'incomplete real trace session {p}')
        if any(b['physics_tick']<a['physics_tick'] for a,b in zip(d,d[1:])):raise ValueError(f'non-monotonic physics trace {p}')
        events.update(x['event'] for x in d)
        for x in d:
            if x['event'] in ('advanced_launch','launch'):
                data=x['data'];mode=str(data.get('mode'));is_review=data.get('recordless')
                if not isinstance(is_review,bool):raise ValueError(f'missing actual launch record state {p}')
                record_modes[f"{mode}/{is_review}"]+=1
                expected=(mode!='curling') if name=='active-bowling' else (name.startswith('active-') or name in ('nav-active','nav-mixed','derby-terrain-only','derby-time-only'))
                if is_review!=expected:raise ValueError(f'actual launch recordless scope differs {p}: {mode}/{is_review}')
        part.append({'name':p.name,'sha256':sha(raw),'events':len(d)})
    launches=events['advanced_launch']+events['launch'];results=events['advanced_result']+events['bowling_result']+events['curling_result']
    if launches!=results:raise ValueError(f'unbalanced actual launch/result trace {name}: {launches}/{results}')
    return {'sessions':len(files),'events':n,'launches':launches,'results':results,'types':dict(events),'actual_launch_record_modes':dict(record_modes),'trace_sha256':digest_obj(part)}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--run-root',type=Path,required=True)
    p.add_argument('--reference-root',type=Path,required=True,help='directory containing independently held tc-*-review/logs subdirectories')
    a=p.parse_args();base=a.run_root;logs=base/'logs';ref=a.reference_root
    def old(lane,name):return ref/f'tc-{lane}-review'/'logs'/name
    checks={
      'nav-active':'MINIGAME REVIEW NAV QA 89 assertions, 0 failures','nav-off':'MINIGAME REVIEW NAV QA 83 assertions, 0 failures','nav-negative':'MINIGAME REVIEW NAV QA 83 assertions, 0 failures','nav-mixed':'MINIGAME REVIEW NAV QA 87 assertions, 0 failures',
      'active-bowling':'BOWLING RACK REVIEW 106 assertions, 0 failures','active-speed':'SPEED INTENT REVIEW 96 assertions, 0 failures','active-derby-terrain':'DERBY VARIED TERRAIN REVIEW 41 assertions, 0 failures','active-derby-time':'DERBY TIME QA 83 assertions, 0 failures','active-artist':'ARTIST GOALS REVIEW 169 assertions, 0 failures','active-ring':'RING LANDING GOAL QA 142 assertions, 0 failures','active-ring-manual':'MANUAL RING QA 18/18',
      'off-advanced':'ADVANCED TRIALS QA 189 assertions, 0 failures','negative-advanced':'ADVANCED TRIALS QA 189 assertions, 0 failures','off-tire':'TIRE TRIALS QA 60 assertions, 0 failures','negative-tire':'TIRE TRIALS QA 60 assertions, 0 failures','off-long':'LONG TRIALS QA 65 assertions, 0 failures','negative-long':'LONG TRIALS QA 65 assertions, 0 failures','off-ring-manual':'MANUAL RING QA 18/18','negative-ring-manual':'MANUAL RING QA 18/18',
      'derby-terrain-only':'DERBY VARIED TERRAIN REVIEW 41 assertions, 0 failures','derby-time-only':'DERBY TIME QA 83 assertions, 0 failures'}
    for n,s in checks.items():require(logs/(n+'.log'),s)
    # Header goal is actually visible, old text is exact, record isolation scoped.
    nav={n:objs(logs/(n+'.log'),'MINIGAME_NAV_ACTUAL ',7) for n in ('nav-active','nav-off','nav-negative','nav-mixed')}
    if nav['nav-off']!=nav['nav-negative']:raise ValueError('ordinary/negative actual navigated state and visible text differ')
    for m,expected in [(9,'GOAL 8 OBJ · CHAIN 4+ · NO RECORD'),(10,'GATE 1 · AIM RIGHT · NO RECORD')]:
        act=next(x for x in nav['nav-active'] if x['mode']==m);off=next(x for x in nav['nav-off'] if x['mode']==m);mix=next(x for x in nav['nav-mixed'] if x['mode']==m)
        if act['guidance']!=expected or not act['guidance_visible'] or act['status_visible'] or not act['recordless'] or off!=mix:raise ValueError('actual active/negative header guidance not preserved')
    exact={}
    for kind,refpath,prefix,count in [('advanced',old('artist-chain','published-advanced.log'),'RESULT ',41),('tire',old('bowling-rack','published-trials.log'),'RESULT ',19),('long',old('derby-terrain','published-long.log'),'LONG TRIAL RESULT ',7),('ring-manual',old('ring-landing','published-manual.log'),'RING ACTUAL STAGE ',8)]:
        ss=[rows(refpath,prefix,count),rows(logs/('off-'+kind+'.log'),prefix,count),rows(logs/('negative-'+kind+'.log'),prefix,count)]
        if kind=='ring-manual':ss.append(rows(logs/'active-ring-manual.log',prefix,count))
        if any(x!=ss[0] for x in ss[1:]):raise ValueError(f'actual published/ordinary/negative parity differs {kind}')
        exact[kind]={'result_count':count,'result_sha256':sha('\n'.join(ss[0]).encode())}
    for kind in ('advanced','long'):
        rec=record(base,'off-'+kind)
        if rec!=record(base,'negative-'+kind):raise ValueError(f'ordinary record bytes differ {kind}')
        exact[kind]['ordinary_record_sha256']=sha(rec)
    if exact['advanced']['ordinary_record_sha256']!='d080609b5d9a0e1617ceaf3f0d5bee174355087960f3991bc8ddb526c3edf1a8' or exact['long']['ordinary_record_sha256']!='a17353ee8b7689b4930c81e54c7139a0275a63ca63448c45bf431e65a242325c':raise ValueError('record bytes differ from independent release proof')
    for n in ('active-derby-time','active-ring','derby-time-only'):
        if record(base,n)!=b'[sentinel]\nscore=123\n':raise ValueError(f'active ordinary record sentinel altered {n}')
    active_exact={}
    pairs=[('active-bowling',old('bowling-rack','review-final.log'),'BOWLING_REVIEW_ACTUAL ',17),('active-speed',old('speed-intent','review.log'),'SPEED_INTENT_ACTUAL ',11),('active-artist',old('artist-chain','review.log'),'ARTIST_REVIEW_ACTUAL ',18),('active-ring',old('ring-landing','active.log'),'RING_GOAL_ACTUAL ',16),('derby-terrain-only',old('derby-terrain','review-final.log'),'DERBY REVIEW ACTUAL ',5),('derby-time-only',old('derby-time','active.log'),'DERBY_TIME_ACTUAL ',7)]
    for n,oldlog,pre,count in pairs:
        x,y=objs(oldlog,pre,count),objs(logs/(n+'.log'),pre,count)
        if n=='active-bowling':
            for z in x+y:z['pin_pin_pairs']=sorted(z['pin_pin_pairs'])
        if x!=y:raise ValueError(f'actual independent active result differs {n}')
        active_exact[n]={'rows':count,'sha256':digest_obj(x)}
    # Both Derby flags active: qualification metadata only added to exact actual terrain solver.
    x=objs(old('derby-terrain','review-final.log'),'DERBY REVIEW ACTUAL ',5);both=objs(logs/'active-derby-terrain.log','DERBY REVIEW ACTUAL ',5)
    for r in both:
        for k in ('qualified','qualification_status','qualification_target_s'):r['result'].pop(k)
    if x!=both:raise ValueError('Derby terrain physics changed when both flags active')
    active_exact['active-derby-terrain']={'rows':5,'sha256_without_time_metadata':digest_obj(x)}
    time=objs(logs/'active-derby-time.log','DERBY_TIME_ACTUAL ',7)
    for r in time:
        z=r['result'];assert z['points']==z['spins']*100+(100 if z['success'] and not z['safety_stop'] else 0)
        if r['label']=='untouched_minimum' and not (z['success'] and not z['qualified'] and r['past_deadline_still_running']):raise ValueError('real minimum missed time no longer retries')
        if r['label']=='deliberate_safe' and not (z['success'] and z['qualified']):raise ValueError('legitimate full route failed qualification')
        if r['label']=='over_power' and not(z['safety_stop'] and not z['qualified']):raise ValueError('real safety failure qualification wrong')
    active_exact['active-derby-time']={'rows':7,'first_stage_revision':time[0]['result']['course_revision'],'actual_routes':time}
    tr={n:traces(base/'traces',n) for n in checks}
    print(json.dumps({'result':'GREEN','actual_assertion_suites':checks,'ordinary_parity':exact,'independent_active_parity':active_exact,'navigation':nav,'actual_trace_statistics':tr,'total_trace_events':sum(x['events'] for x in tr.values()),'total_actual_launches':sum(x['launches'] for x in tr.values()),'total_trace_sessions':sum(x['sessions'] for x in tr.values())},indent=2))
if __name__=='__main__':main()
