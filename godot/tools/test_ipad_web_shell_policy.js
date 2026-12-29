/* Synthetic DOM contract only. Actual Safari/iPad and Godot input still pending. */
"use strict";
const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const script=fs.readFileSync(process.argv[2],"utf8");
function fixture(query="") {
  let rect={left:18,top:32,width:1180,height:820};
  const events=new Map(),canvasEvents=new Map(),docEvents=new Map(),frames=[];
  let width=300,height=150,writes=0,now=0;
  const canvas={
    get width(){return width},set width(v){width=v;writes++},
    get height(){return height},set height(v){height=v;writes++},
    getBoundingClientRect:()=>({...rect}),
    addEventListener:(k,fn)=>canvasEvents.set(k,fn)
  };
  const doc={
    visibilityState:"visible",
    getElementById:id=>{assert.equal(id,"canvas");return canvas},
    addEventListener:(k,fn)=>docEvents.set(k,fn)
  };
  const vvEvents=new Map();
  const window={devicePixelRatio:2,innerWidth:1198,innerHeight:852,
    visualViewport:{width:1198,height:852,addEventListener:(k,fn)=>vvEvents.set(k,fn)},
    addEventListener:(k,fn)=>events.set(k,fn)};
  const ResizeObserverMock=class{constructor(f){this.cb=f}observe(c){assert.equal(c,canvas);events.set("ResizeObserver",this.cb)}};
  window.ResizeObserver=ResizeObserverMock;
  const ctx=vm.createContext({window,document:doc,performance:{now:()=>now},location:{search:query},URLSearchParams,
    requestAnimationFrame:f=>frames.push(f),ResizeObserver:ResizeObserverMock});
  vm.runInContext(script,ctx);
  const step=t=>{now=t;const jobs=frames.splice(0);for(const cb of jobs)cb(t)};
  const snapshot=()=>JSON.parse(JSON.stringify(window.__tireChaosIpadViewportSnapshot()));
  return {window,doc,events,vvEvents,docEvents,canvasEvents,frames,step,snapshot,get writes(){return writes},setRect:r=>{rect={...r}}};
}
{
 const a=fixture();
 assert.equal(a.window.__tireChaosIpadFullQualityProfile,true);
 assert.equal(a.window.__tireChaosTouchProfileRequested,true);
 assert.deepEqual(a.snapshot().backing,[2360,1640]);
 assert.deepEqual(a.snapshot().css_rect,[18,32,1180,820]);
 assert.equal(a.snapshot().automatic_downscale,false);
 assert.equal(a.writes,2);
 a.events.get("resize")();a.events.get("orientationchange")();a.vvEvents.get("resize")();
 assert.equal(a.frames.length,1);a.step(16.7);assert.equal(a.writes,2);
 a.setRect({left:0,top:44,width:820,height:1180});a.events.get("ResizeObserver")();a.step(33.4);
 assert.deepEqual(a.snapshot().backing,[1640,2360]);assert.equal(a.snapshot().landscape,false);
 assert.equal(a.writes,4);
 a.setRect({left:0,top:44,width:0,height:1180});a.events.get("resize")();a.step(50);
 assert.deepEqual(a.snapshot().backing,[1640,2360]);assert.equal(a.writes,4);
 assert.equal(a.window.__tireChaosIpadPerfSnapshot,undefined);
 assert.equal(a.canvasEvents.size,0); // shell doesn't intercept actual touch
}
{
 const a=fixture("?ipad-perf=1");
 a.step(0);a.step(16);a.step(32);
 a.doc.visibilityState="hidden";a.docEvents.get("visibilitychange")();a.step(1000);
 a.doc.visibilityState="visible";a.docEvents.get("visibilitychange")();a.step(1010);a.step(1030);
 let p=a.window.__tireChaosIpadPerfSnapshot();
 assert.equal(p.actual_callback_samples,3); assert.equal(p.p50_ms,16);assert.equal(p.p95_ms,20);assert.equal(p.p99_ms,20);
 assert.equal(p.complete,false);assert.equal(p.context_losses,0);
 a.canvasEvents.get("webglcontextlost")();assert.equal(a.window.__tireChaosIpadPerfSnapshot().context_losses,1);
 for(let i=0;i<1300;i++)a.step(1046+i*16);
 p=a.window.__tireChaosIpadPerfSnapshot();
 assert.equal(p.actual_callback_samples,1200);assert.equal(p.complete,true);assert.equal(a.frames.length,0);
 assert.equal(a.writes,2);
 assert.deepEqual(a.snapshot().backing,[2360,1640]);
}
console.log("Synthetic actual shell-source DOM policy: 2 suites PASS (resize, orientation, full DPR, no touch interception, bounded opt-in metrics)");
