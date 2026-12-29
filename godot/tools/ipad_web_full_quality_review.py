"""Separate full-quality iPad Web shell profile; no ordinary runtime changes."""
from pathlib import Path
import re
MARKER = 'window.__tireChaosIpadFullQualityProfile = true;'
TOUCH_MARKER = 'window.__tireChaosTouchProfileRequested = true;'
ARG = '--ipad-full-quality-review'

def enabled(positive=False, negative=False):
    return bool(positive and not negative)

def unique(text, old, new):
    if text.count(old) != 1:
        raise RuntimeError("Unexpected dedicated iPad source shell marker: "+old[:100])
    return text.replace(old, new)

STYLE = """
    /* Dedicated iPad viewport: full actual device pixel ratio, safe edges.
       No orientation lock or automatic quality/DPR reduction. */
    #canvas {
      position:fixed;left:env(safe-area-inset-left,0px);top:env(safe-area-inset-top,0px);
      width:calc(100vw - env(safe-area-inset-left,0px) - env(safe-area-inset-right,0px));
      height:calc(100vh - env(safe-area-inset-top,0px) - env(safe-area-inset-bottom,0px));
      width:calc(100dvw - env(safe-area-inset-left,0px) - env(safe-area-inset-right,0px));
      height:calc(100dvh - env(safe-area-inset-top,0px) - env(safe-area-inset-bottom,0px));
      touch-action:none;overscroll-behavior:none;
    }
    #launch {
      padding:max(24px,env(safe-area-inset-top,0px)) max(24px,env(safe-area-inset-right,0px))
              max(24px,env(safe-area-inset-bottom,0px)) max(24px,env(safe-area-inset-left,0px));
      overflow:auto;touch-action:pan-y;
    }
    #play {min-height:44px;min-width:44px;touch-action:manipulation}
"""
SCRIPT = """
    window.__tireChaosIpadFullQualityProfile = true;
    window.__tireChaosTouchProfileRequested = true;
    const ipadCanvas = document.getElementById("canvas");
    function ipadViewportSnapshot() {
      const r=ipadCanvas.getBoundingClientRect();
      return {css_rect:[r.left,r.top,r.width,r.height],backing:[ipadCanvas.width,ipadCanvas.height],
        dpr:window.devicePixelRatio || 1,inner:[window.innerWidth,window.innerHeight],
        visual_viewport:window.visualViewport ? [window.visualViewport.width,window.visualViewport.height] : null,
        automatic_downscale:false,landscape:r.width>=r.height};
    }
    window.__tireChaosIpadViewportSnapshot = ipadViewportSnapshot;
    let ipadResizePending=false;
    function resizeIpadCanvas() {
      ipadResizePending=false;
      const r=ipadCanvas.getBoundingClientRect();
      const dpr=window.devicePixelRatio || 1;
      if (!(Number.isFinite(dpr) && dpr>0 && r.width>0 && r.height>0)) return;
      const w=Math.max(1,Math.round(r.width*dpr)), h=Math.max(1,Math.round(r.height*dpr));
      // Actual official Godot policy 0 observes external backing changes;
      // update only changed sizes, never touch input or gameplay state.
      if (ipadCanvas.width!==w) ipadCanvas.width=w;
      if (ipadCanvas.height!==h) ipadCanvas.height=h;
    }
    function queueIpadResize() {
      if (!ipadResizePending) {ipadResizePending=true;requestAnimationFrame(resizeIpadCanvas);}
    }
    window.addEventListener("resize",queueIpadResize);
    window.addEventListener("orientationchange",queueIpadResize);
    window.addEventListener("pageshow",queueIpadResize);
    if (window.visualViewport) {
      window.visualViewport.addEventListener("resize",queueIpadResize);
      window.visualViewport.addEventListener("scroll",queueIpadResize);
    }
    if (window.ResizeObserver) new ResizeObserver(queueIpadResize).observe(ipadCanvas);
    resizeIpadCanvas();
    // Opt-in bounded local timing witness only; no tracking, no upload,
    // no render/quality/tire/clock modifications. Omit hidden-tab gaps.
    if (new URLSearchParams(location.search).get("ipad-perf")==="1") {
      const samples=[];let last=null;const maxSamples=1200;
      const perfStart=performance.now();
      let contextLosses=0;
      ipadCanvas.addEventListener("webglcontextlost",()=>{contextLosses++;});
      document.addEventListener("visibilitychange",()=>{last=null;});
      function frame(t) {
        if (document.visibilityState==="visible") {
          if (last!==null && t>last && samples.length<maxSamples) samples.push(t-last);
          last=t;
        } else last=null;
        if(samples.length<maxSamples) requestAnimationFrame(frame);
      }
      requestAnimationFrame(frame);
      window.__tireChaosIpadPerfSnapshot=()=> {
        const sorted=samples.slice().sort((a,b)=>a-b);
        const q=p=>sorted.length ? sorted[Math.min(sorted.length-1,Math.ceil(p*sorted.length)-1)] : null;
        return {actual_callback_samples:samples.length,callback_delta_ms:samples.slice(),
          p50_ms:q(.5),p95_ms:q(.95),p99_ms:q(.99),actual_elapsed_ms:performance.now()-perfStart,
          context_losses:contextLosses,viewport:ipadViewportSnapshot(),complete:samples.length===maxSamples,
          caveat:"browser callback cadence only, not GPU duration or authenticated physical device"};
      };
    }
"""

def stage_review(stage:Path):
    presets=stage/"export_presets.cfg"
    shell=stage/"web/shell.html"
    raw=presets.read_text()
    raw=unique(raw,"html/canvas_resize_policy=2","html/canvas_resize_policy=0")
    src=shell.read_text()
    if src.count('name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover"') != 1 or src.count('id="canvas"') != 1:
        raise RuntimeError("Dedicated iPad shell requires exact viewport-fit=cover and one actual canvas")
    src=unique(src,"  </style>",STYLE+"\n  </style>")
    src=unique(src,"    const engine = new Engine(GODOT_CONFIG);",SCRIPT+"\n    const engine = new Engine(GODOT_CONFIG);")
    src=unique(src,'? {args: [...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]}',
                     '? {args: [...(GODOT_CONFIG.args || []), "--", "--v04-world-preview", "--ipad-full-quality-review"]}')
    src=unique(src,'document.querySelector(".eyebrow").textContent = "TIRE CHAOS / V0.4 WORLD PREVIEW";',
                     'document.querySelector(".eyebrow").textContent = "TIRE CHAOS / IPAD FULL QUALITY REVIEW";')
    src=unique(src,'document.getElementById("hint").textContent = "Experimental terrain preview. WebGL 2 compatibility renderer; full effects remain desktop-only.";',
                     'document.getElementById("hint").textContent = "Full-resolution iPad 3D WebGL 2 review. Rotate to landscape for best experience; touch UI under review. Native-only effects remain unavailable in WebGL.";' )
    src=unique(src,"          await engine.startGame({...previewArgs, onProgress(current,total) {",
                     "          resizeIpadCanvas();\n          await engine.startGame({...previewArgs, onProgress(current,total) {")
    presets.write_text(raw);shell.write_text(src)

def verify_exported_shell(html):
    if html.count(MARKER)!=1 or html.count(TOUCH_MARKER)!=1 or html.count('"'+ARG+'"')!=1:
        raise RuntimeError("Dedicated actual iPad profile marker/argument mismatch")
    if len(re.findall(r'"canvasResizePolicy"\s*:\s*0\b',html))!=1:
        raise RuntimeError("Actual iPad shell must use external canvas size policy 0")
