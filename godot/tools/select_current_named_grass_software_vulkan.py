"""Select an observed isolated Mesa CPU software Vulkan device; no default-device inference."""
import argparse, json, os, pathlib, re, subprocess
SOFTWARE=re.compile(r'\b(?:llvmpipe|lavapipe)\b',re.I)

def parse_devices(report):
    devices=[]
    # Device type and name must occur in the same GPU block, never anywhere
    # else in the summary (instance layers/warnings/other GPU blocks).
    for match in re.finditer(r'(?ms)^\s*GPU(\d+)\s*:\s*\n(.*?)(?=^\s*GPU\d+\s*:\s*\n|\Z)',report):
        fields={k:v.strip() for k,v in re.findall(r'(?m)^\s*([A-Za-z][A-Za-z0-9]*)\s*=\s*(.*?)\s*$',match.group(2))}
        devices.append({'index':int(match.group(1)),**fields})
    return devices

def software_cpu(device):
    return device.get('deviceType')=='PHYSICAL_DEVICE_TYPE_CPU' and bool(SOFTWARE.search(device.get('deviceName','')))

def assert_selected_summary(selection,report):
    matches=[d for d in parse_devices(report) if d['index']==selection['index']]
    assert len(matches)==1 and software_cpu(matches[0]),'selected Vulkan index is not actual same-device CPU software adapter'
    expected=selection['deviceName'];assert matches[0]['deviceName']==expected,'selected Vulkan adapter name changed'
    for key in ('vendorID','deviceID','driverID','deviceUUID','driverUUID'):
        if key in selection:assert matches[0].get(key)==selection[key],f'selected Vulkan {key} changed'
    return matches[0]

def assert_godot_adapter(selection,log):
    lines=re.findall(r'(?m)^Vulkan\s+([^\n]+?)\s+-\s+Forward\+\s+-\s+Using Device\s+#(\d+)\s*:\s*(.*?)\s*$',log)
    assert len(lines)==1,'missing or ambiguous actual Godot Vulkan Forward+ adapter startup line'
    api,index,name=lines[0];assert int(index)==selection['index'],'actual Godot GPU index differs from selected Vulkan index'
    expected=selection['deviceName'];assert (name==expected or name.endswith(' - '+expected)) and SOFTWARE.search(expected),'actual Godot adapter name differs from selected same-device CPU software adapter'
    return {'index':int(index),'deviceName':expected,'godot_reported_name':name,'api':api,'software_native':True,'user_hardware_gpu':False}

def select(out):
    out.mkdir(parents=True,exist_ok=True)
    icds=sorted(pathlib.Path('/usr/share/vulkan/icd.d').glob('*.json'),key=lambda p:('lvp' not in p.name.lower(),p.name))
    if not icds:raise SystemExit('RED no installed Vulkan ICD JSON files')
    attempts=[]
    for i,icd in enumerate(icds):
        env=os.environ.copy();env['VK_DRIVER_FILES']=str(icd);env['VK_ICD_FILENAMES']=str(icd)
        target=out/f'icd-{i:02d}-{icd.name}.log'
        try:
            with target.open('wb') as log:r=subprocess.run(['vulkaninfo','--summary'],env=env,stdout=log,stderr=subprocess.STDOUT,timeout=15)
            status=r.returncode
        except subprocess.TimeoutExpired:status='timeout'
        except OSError as exc:
            status='oserror';target.write_text(str(exc)+'\n')
        report=target.read_text(errors='replace');devices=parse_devices(report);attempts.append({'icd':str(icd),'raw_summary':target.name,'returncode':status,'devices':devices})
        (out/'icd-attempts.json').write_text(json.dumps(attempts,indent=2)+'\n')
        if status!=0:continue
        options=sorted((d for d in devices if software_cpu(d)),key=lambda d:d['index'])
        if not options:continue
        selected={**options[0],'icd':str(icd),'observed_summary':target.name}
        assert_selected_summary(selected,report)
        (out/'selected-vulkan-device.json').write_text(json.dumps(selected,indent=2)+'\n')
        (out/'selected-vulkan-summary.log').write_bytes(target.read_bytes())
        print(json.dumps(selected),flush=True);return
    raise SystemExit('RED no isolated observed same-device CPU llvmpipe/lavapipe Vulkan adapter')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=pathlib.Path,required=True);a=p.parse_args();select(a.output)
