"""Bounded hosted proof process group watchdog; reports RSS proxy, not GPU RAM."""
import argparse,json,os,pathlib,signal,subprocess,time
p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=pathlib.Path,required=True);p.add_argument('--deadline-s',type=int,default=1100);p.add_argument('command',nargs=argparse.REMAINDER);a=p.parse_args()
assert a.command and a.command[0]=='--' and 1<=a.deadline_s<=1100
def mem():
 data={x.split(':')[0]:int(x.split()[1])*1024 for x in pathlib.Path('/proc/meminfo').read_text().splitlines() if x.startswith(('MemTotal:','MemAvailable:'))}
 total=data['MemTotal'];available=data['MemAvailable'];base=pathlib.Path('/sys/fs/cgroup')
 try:
  limit=(base/'memory.max').read_text().strip();current=int((base/'memory.current').read_text().strip())
  if limit!='max':total=min(total,int(limit));available=min(available,max(0,int(limit)-current))
 except (OSError,ValueError):pass
 return total//1048576,available//1048576
a.output.parent.mkdir(parents=True,exist_ok=True);total,available=mem();budget=min(8192,int(total*.75));floor=1024
with a.output.open('w') as log:
 def write(d):log.write(json.dumps(d)+'\n');log.flush()
 write({'preflight_total_mib':total,'available_mib':available,'group_rss_budget_mib':budget,'available_floor_mib':floor,'deadline_s':a.deadline_s,'rss_proxy':'sum of Linux RSS for process group, conservative duplicated shared pages; not GPU memory'})
 if available<5120:raise SystemExit('RED: available memory below 5GiB preflight')
 child=subprocess.Popen(a.command[1:],start_new_session=True);started=time.monotonic();peak=0
 try:
  while child.poll() is None:
   elapsed=time.monotonic()-started;_,available=mem()
   rows=subprocess.check_output(['ps','-eo','pgid=,rss='],text=True).splitlines();rss=sum(int(x.split()[1]) for x in rows if len(x.split())==2 and int(x.split()[0])==child.pid)//1024;peak=max(peak,rss)
   write({'elapsed_s':round(elapsed,2),'available_mib':available,'group_rss_mib':rss,'peak_group_rss_mib':peak})
   if elapsed>a.deadline_s or rss>budget or available<floor:
    write({'red':'deadline_or_group_rss_or_available_memory_budget'});os.killpg(child.pid,signal.SIGTERM)
    try:child.wait(timeout=10)
    except subprocess.TimeoutExpired:os.killpg(child.pid,signal.SIGKILL);child.wait()
    raise SystemExit(1)
   time.sleep(5)
  write({'returncode':child.returncode,'peak_group_rss_mib':peak,'elapsed_s':round(time.monotonic()-started,2)})
  raise SystemExit(child.returncode or 0)
 finally:
  # Leader may exit on a per-arm timeout while a renderer/Xvfb descendant
  # is still alive. Clean the entire dedicated process group, not just PID.
  try:os.killpg(child.pid,signal.SIGTERM)
  except ProcessLookupError:pass
  else:
   time.sleep(2)
   try:os.killpg(child.pid,signal.SIGKILL)
   except ProcessLookupError:pass
