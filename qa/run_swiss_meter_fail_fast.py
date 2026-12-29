#!/usr/bin/env python3
"""Preserve original native gates, terminate individual failed script arm promptly."""
import argparse,os,re,signal,subprocess,time
from pathlib import Path
ERROR=re.compile(rb'SCRIPT ERROR:|PARSE ERROR:|Shader compilation failed|shader error|ERROR:.*(?:invalid shader|shader compilation|shader parser|compiling shader|shader_rd\.cpp)|QA native meter (?:exact source sky shader unavailable|actual typed sky shader default unavailable)',re.I)
P=argparse.ArgumentParser();P.add_argument('--log',required=True,type=Path);P.add_argument('command',nargs=argparse.REMAINDER);A=P.parse_args()
cmd=A.command[1:] if A.command and A.command[0]=='--' else A.command
if not cmd:raise SystemExit(2)
stop=0
def on_signal(sig,_):
    global stop;stop=sig
for sig in (signal.SIGTERM,signal.SIGINT):signal.signal(sig,on_signal)
def terminate(p):
    try:os.killpg(p.pid,signal.SIGTERM)
    except ProcessLookupError:return
    try:p.wait(timeout=8)
    except subprocess.TimeoutExpired:
        try:os.killpg(p.pid,signal.SIGKILL)
        except ProcessLookupError:pass
        p.wait(timeout=5)
status=0
with A.log.open('wb',buffering=0) as writer,A.log.open('rb',buffering=0) as reader:
    p=subprocess.Popen(cmd,stdout=writer,stderr=subprocess.STDOUT,start_new_session=True)
    tail=b''
    while True:
        b=reader.read();tail+=b
        if ERROR.search(tail):
            writer.write(b'\nQA_FAIL_FAST: actual original script/shader failure gate observed; process terminated, raw retained\n')
            terminate(p);status=125;break
        tail=tail[-8192:]
        if stop:
            terminate(p);status=128+stop;break
        code=p.poll()
        if code is not None:
            b=reader.read()
            if ERROR.search(tail+b):status=125
            else:status=code
            break
        time.sleep(.25)
raise SystemExit(status)
