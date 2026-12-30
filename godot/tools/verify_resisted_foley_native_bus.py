#!/usr/bin/env python3
"""Independent actual native stereo PCM gate for isolated product audio source, not a physical gameplay hit or hardware recording."""
import argparse,hashlib,json,math,struct
from pathlib import Path

def require(ok,label):
    if not ok: raise ValueError(label)

def metrics(data):
    require(len(data)%8==0 and len(data)>0,"actual nonempty stereo float32 data")
    samples=list(struct.iter_unpack('<ff',data)); peak=energy=0.; nonzero=clipped=0
    for a,b in samples:
        require(math.isfinite(a) and math.isfinite(b),"actual finite mixer samples")
        q=max(abs(a),abs(b));peak=max(peak,q);energy+=a*a+b*b
        nonzero+=q>.00001;clipped+=q>=1.
    return dict(frames=len(samples),peak=peak,rms=math.sqrt(energy/(2*len(samples))),nonzero=nonzero,clipped=clipped,finite=True)

def main():
    p=argparse.ArgumentParser();p.add_argument('root',type=Path);a=p.parse_args();out={}
    for arm in ('stock','positive','negative'):
        folder=a.root/arm; r=json.loads((folder/'report.json').read_text()); on=arm=='positive'
        require(r['arm']==arm and r['actual_native_display']=='X11' and r['actual_mix_rate']>=22050 and r['failures']==0 and r['discarded_frames']==0 and not r['physical_gameplay_claim'] and not r['physical_speaker_claim'],f'{arm} actual native source/exit contract')
        require(r['baseline']['frames']>0 and r['baseline']['nonzero']==0 and r['audio_events']==(3 if on else 0),f'{arm} actual original Impact bus baseline/events')
        require([x['material'] for x in r['cases']]==['wood','metal','stone'],f'{arm} original three material cues')
        result=[]
        for i,c in enumerate(r['cases']):
            b=(folder/f'material-{i}-f32le.pcm').read_bytes();m=metrics(b)
            require(hashlib.sha256(b).hexdigest()==c['raw_sha256'],f'{arm} {i} raw PCM identity')
            require(all(m[k]==c['metrics'][k] for k in ('frames','nonzero','clipped','finite')) and abs(m['peak']-c['metrics']['peak'])<1e-6 and abs(m['rms']-c['metrics']['rms'])<1e-6,f'{arm} {i} independent PCM readback')
            require(r['actual_mix_rate']*.8<=m['frames']<=r['actual_mix_rate']*2 and m['clipped']==0,f'{arm} {i} real mixer duration and no clipping')
            if on:
                require(c['voice_count']==1 and c['actual_stream_matched'] and c['cue']['contact_type']=='resisted_target' and c['cue']['fracture'] is False and c['cue']['cue']==c['material'] and m['peak']>.0001 and m['nonzero']>0,f'{arm} {i} actual audible-frequency PCM witness')
            else:require(c['voice_count']==0 and c['cue']=={} and m['nonzero']==0 and m['peak']<=1e-5,f'{arm} {i} disabled/negative silence')
            result.append(m)
        out[arm]={'actual_audio_events':r['audio_events'],'actual_mix_rate':r['actual_mix_rate'],'original_bus_gain_db':r['original_bus_gain_db'],'original_master_gain_db':r['original_master_gain_db'],'actual_pcm':result}
    require(len({(v['actual_mix_rate'],v['original_bus_gain_db'],v['original_master_gain_db']) for v in out.values()})==1,'same original native audio gain and mix rate')
    print(json.dumps({'actual_isolated_native_source_pcm_qualified':True,'physical_gameplay_claim':False,'physical_hardware_listening_claim':False,'arms':out},indent=2))
if __name__=='__main__':main()
