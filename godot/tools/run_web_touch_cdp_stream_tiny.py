#!/usr/bin/env python3
"""Actual tiny synthetic HTTP transport test, not a game or iPad claim.

Uses the exact production QA incremental stream collector with real pinned
Chrome. No fetch other than the original browser requests. Synthetic PCK
8 MiB and WASM 4 MiB deliberately chunked; no game/source asset download.
"""
import argparse, hashlib, http.server, json, pathlib, threading, time
from urllib.parse import urlsplit
from playwright.sync_api import sync_playwright
from web_touch_cdp_stream import InitialResponseStream, PROTECTED, SMALL, LARGE

CHROME_SHA="e11fc9ce65c96313476f7ee9844b6fb6a9220fb048693cfe9eee00acf4170a9f"
CHROME_VERSION="151.0.7922.34"
CHROME_BYTES=196975952

def sha_file(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
    return h.hexdigest()
def main():
    p=argparse.ArgumentParser();p.add_argument("--chromium",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
    browser_file=a.chromium.resolve()
    assert browser_file.is_file() and browser_file.stat().st_size==CHROME_BYTES and sha_file(browser_file)==CHROME_SHA,"exact pinned Chrome required; no distro/browser download fallback"
    assert not a.out.exists();a.out.mkdir(parents=True)
    data={
      "index.html":b"<!doctype html><meta charset=utf-8><title>Tiny CDP byte witness</title><script src=index.js></script>",
      "index.js":b"Promise.all([fetch('index.wasm').then(r=>r.arrayBuffer()),fetch('index.pck').then(r=>r.arrayBuffer())]).then(x=>{window.actualSizes=x.map(y=>y.byteLength);window.witnessReady=true}).catch(e=>{window.witnessFailure=String(e)})",
      "index.wasm":bytes(reversed(range(256)))*16384,
      "index.pck":bytes(range(256))*32768,
    }
    inv={n:{"bytes":len(b),"sha256":hashlib.sha256(b).hexdigest()} for n,b in data.items()};requests=[];collector=None;evidence=[];report={"status":"RED","synthetic_http_transport":True,"actual_game":False,"actual_hardware_ipad":False,"browser_sha256":CHROME_SHA,"expected":inv}
    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self,*args):pass
        def do_GET(self):
            path=urlsplit(self.path).path
            if not path.startswith("/tirechaos/"):self.send_error(404);return
            name=path.removeprefix("/tirechaos/") or "index.html"
            if name not in data:self.send_error(404);return
            requests.append({"path":name,"actual_method":self.command})
            body=data[name];self.send_response(200);self.send_header("Content-Length",str(len(body)));self.send_header("Cache-Control","no-store")
            self.send_header("Content-Type","text/html" if name.endswith(".html") else ("application/javascript" if name.endswith(".js") else "application/octet-stream"));self.end_headers()
            for off in range(0,len(body),65536):
                self.wfile.write(body[off:off+65536]);self.wfile.flush()
                if name in LARGE:time.sleep(.003)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),Handler)
    threading.Thread(target=server.serve_forever,daemon=True).start();base=f"http://127.0.0.1:{server.server_port}/tirechaos/"
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=str(browser_file),headless=True,args=["--no-sandbox","--disable-dev-shm-usage"])
            report["actual_browser_version"]=browser.version
            assert browser.version==CHROME_VERSION
            ctx=browser.new_context();page=ctx.new_page();cdp=ctx.new_cdp_session(page)
            # Tiny fixture only: let a genuine response prefix arrive before
            # enabling stream. No fetching or synthesizing any CDP bytes.
            class RealSession:
                def on(self,*args):return cdp.on(*args)
                def send(self,method,params):
                    if method=="Network.streamResourceContent":time.sleep(.025)
                    return cdp.send(method,params)
            collector=InitialResponseStream(RealSession(),inv,base)
            page.goto(base,wait_until="domcontentloaded",timeout=30000)
            page.wait_for_function("window.witnessReady === true",timeout=30000)
            assert page.evaluate("window.actualSizes")==[inv["index.wasm"]["bytes"],inv["index.pck"]["bytes"]]
            collector.verify(evidence)
            large_rows=[r for r in evidence if r["path"] in LARGE]
            tiny_rows=[r for r in evidence if r["path"] in SMALL]
            assert len(large_rows)==len(tiny_rows)==2
            assert all(r["streamed_bytes"]>0 and r["stream_events"]>1 and not r["small_body_retrieved"] and r["expected"]["bytes"]>1024*1024 for r in large_rows),large_rows
            assert sum(r["buffered_bytes"] for r in large_rows)>0,large_rows
            assert all(r["small_body_retrieved"] and r["streamed_bytes"]==0 and r["buffered_bytes"] is None and r["expected"]["bytes"]<=1024*1024 for r in tiny_rows),tiny_rows
            assert sorted(r["path"] for r in requests)==sorted(PROTECTED),requests
            browser.close();report["status"]="GREEN"
    finally:
        server.shutdown();report["actual_http_requests"]=requests
        if collector is not None:report["actual_stream"]=collector.snapshot()
        (a.out/"actual-tiny-cdp-stream.json").write_text(json.dumps(report,indent=2)+"\n")
    print("Actual tiny pinned-Chrome streaming transport passed; no actual game/device claim.",flush=True)
if __name__=="__main__":main()
