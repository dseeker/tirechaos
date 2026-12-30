"""Isolated synthetic staging and passive listener contracts, not actual Safari."""
import subprocess, tempfile, unittest
from pathlib import Path
import ipad_web_full_quality_review as ipad
import ipad_webkit_compat_review as compat
import build_web
from test_ipad_web_full_quality_review import FIXTURE

PRESETS="html/canvas_resize_policy=2\nhtml/experimental_virtual_keyboard=false\n"
def stage(root):
    (root/"web").mkdir()
    (root/"web/shell.html").write_text(FIXTURE)
    (root/"export_presets.cfg").write_text(PRESETS)
    ipad.stage_review(root)
def pair(root):
    return ((root/"web/shell.html").read_bytes(),(root/"export_presets.cfg").read_bytes())
def exported(root,keyboard=False):
    return (root/"web/shell.html").read_text()+'\nconst GODOT_CONFIG = {"canvasResizePolicy":0,"experimentalVK":'+str(keyboard).lower()+'};'

class Compatibility(unittest.TestCase):
    def test_default_negative_byte_parity(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);stage(root);before=pair(root)
            for positive,negative in ((False,False),(True,True),(False,True)):
                active=compat.enabled(positive,negative)
                self.assertFalse(active)
                compat.stage_review(root,active,active)
                self.assertEqual(pair(root),before)
            self.assertTrue(compat.enabled(True,False))
    def test_ordinary_or_reuse_rejected_before_stage(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            for k,c in ((True,False),(False,True),(True,True)):
                with self.assertRaises(RuntimeError):build_web.configure_stage(root,False,True,False,k,c)
                with self.assertRaises(RuntimeError):build_web.configure_stage(root,True,True,True,k,c)
                with self.assertRaises(RuntimeError):build_web.configure_stage(root,False,False,True,k,c)
            self.assertEqual(list(root.iterdir()),[])
    def test_keyboard_only_exact_preset(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);stage(root);before=pair(root)
            compat.stage_review(root,True,False)
            shell,preset=pair(root)
            self.assertEqual(preset,before[1].replace(b"html/experimental_virtual_keyboard=false",b"html/experimental_virtual_keyboard=true"))
            self.assertIn(compat.VK_MARKER.encode(),shell)
            self.assertNotIn(compat.DIAGNOSTIC_MARKER.encode(),shell)
            compat.verify_exported_shell(exported(root,True),True,False)
            with self.assertRaises(RuntimeError):compat.verify_exported_shell(exported(root,False),True,False)
    def test_diagnostics_only_exact_preset_unchanged(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);stage(root);before=pair(root)
            compat.stage_review(root,False,True)
            shell,preset=pair(root)
            self.assertEqual(preset,before[1])
            self.assertNotIn(compat.VK_MARKER.encode(),shell)
            self.assertIn(compat.DIAGNOSTIC_MARKER.encode(),shell)
            compat.verify_exported_shell(exported(root),False,True)
            with self.assertRaises(RuntimeError):compat.verify_exported_shell(exported(root,True),False,True)
    def test_both_and_repeat_fail_closed(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);stage(root)
            compat.stage_review(root,True,True);compat.verify_exported_shell(exported(root,True),True,True)
            before=pair(root)
            with self.assertRaises(RuntimeError):compat.stage_review(root,True,True)
            self.assertEqual(pair(root),before)
    def test_non_dedicated_shell_refused(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);(root/"web").mkdir();(root/"web/shell.html").write_text(FIXTURE)
            (root/"export_presets.cfg").write_text(PRESETS)
            before=pair(root)
            with self.assertRaises(RuntimeError):compat.stage_review(root,True,False)
            self.assertEqual(pair(root),before)
    def test_passive_local_mocked_js_contract(self):
        # Actual Node execution of exact inserted JS with mock DOM only;
        # never claims a browser/device. No APIs permitted to mutate input,
        # context, quality, preference or storage; forbidden mock methods throw.
        harness=r"""
const vm=require('vm');
const assert=require('node:assert/strict');
const script=process.argv[1];
function setup(query) {
  const logged=[];
  function target(name) {
    return {addEventListener(kind,fn,opts) { logged.push({name,kind,fn,opts}); }};
  }
  const forbidden=()=>{throw Error('forbidden side effect');};
  const canvas=Object.assign(target('canvas'),{getContext:forbidden,requestFullscreen:forbidden});
  const play=target('play');
  const overlay={clientHeight:400,scrollHeight:520,scrollTop:0};
  const body={};
  const doc=Object.assign(target('document'),{getElementById:id=>id==='canvas'?canvas:id==='play'?play:id==='launch'?overlay:null,body,activeElement:canvas,visibilityState:'visible'});
  const window=Object.assign(target('window'),{visualViewport:target('visual'),__tireChaosIpadFullQualityProfile:true,
    __tireChaosIpadViewportSnapshot:()=>({backing:[1640,2360]}),
    PointerEvent:function(){},AudioContext:forbidden,WebGL2RenderingContext:function(){},SharedArrayBuffer:function(){},
    AudioWorkletNode:function(){},WebAssembly:{},crossOriginIsolated:false,isSecureContext:true,ontouchstart:null,indexedDB:{open:forbidden},
    screen:{orientation:{lock:forbidden}},matchMedia:q=>({matches:q==='(any-pointer: fine)'}),getComputedStyle:el=>({touchAction:el===overlay?'pan-y':'none'})});
  const navigator={maxTouchPoints:5,userActivation:{isActive:true,hasBeenActive:true},
    storage:{estimate:()=>Promise.resolve({usage:50,quota:100}),persisted:()=>Promise.resolve(false),persist:forbidden}};
  Object.defineProperty(navigator,'userAgent',{get:forbidden});
  Object.defineProperty(window,'localStorage',{get:forbidden});
  const ctx=vm.createContext({window,document:doc,navigator,location:{search:query},URLSearchParams,
    GODOT_CONFIG:{experimentalVK:true},GODOT_THREADS_ENABLED:false});
  vm.runInContext(script,ctx);
  function event(name,kind,extra={}) {
    const row=logged.find(e=>e.name===name&&e.kind===kind);
    assert.ok(row,kind);
    assert.ok(row.opts.passive && row.opts.capture);
    row.fn(Object.assign({isTrusted:true,preventDefault:forbidden,stopPropagation:forbidden},extra));
  }
  return {window,doc,logged,event};
}
(async()=>{
  for(const query of ['', '?ipad-capabilities=1&no-ipad-capabilities=1']){
    const x=setup(query);
    assert.equal(x.logged.length,0);assert.equal(x.window.__tireChaosIpadCompatibilitySnapshot,undefined);
  }
  const x=setup('?ipad-capabilities=1');
  assert.ok(x.logged.every(e=>e.opts.passive&&e.opts.capture));
  assert.ok(x.logged.filter(e=>['keydown','keyup'].includes(e.kind)).every(e=>e.name==='canvas'));
  x.event('canvas','pointerdown',{pointerType:'mouse'});
  x.event('canvas','pointerdown',{pointerType:'touch'});
  x.event('canvas','pointerdown',{pointerType:'pen'});
  x.event('canvas','pointerdown',{pointerType:'private-type'});
  x.event('canvas','pointerdown',{isTrusted:false,pointerType:'mouse'});
  x.event('canvas','touchcancel');
  x.event('play','click');
  x.event('canvas','webglcontextlost');
  x.event('window','pageshow',{persisted:true});
  x.doc.activeElement={tagName:'INPUT'};
  x.event('document','focusin');
  for(let i=0;i<5000;i++)x.event('canvas','wheel');
  await new Promise(resolve=>setImmediate(resolve));
  const result=x.window.__tireChaosIpadCompatibilitySnapshot();
  assert.equal(result.events.pointerdown_mouse,1);
  assert.equal(result.events.pointerdown_touch,1);
  assert.equal(result.events.pointerdown_pen,1);
  assert.equal(result.events.pointerdown_other,1);
  assert.equal(result.events.touchcancel,1);
  assert.equal(result.events.wheel,4096);
  assert.equal(result.events.webglcontextlost,1);
  assert.equal(result.current.storage.persisted,false);
  assert.equal(result.current.storage.estimate,'available');
  assert.equal(result.current.focus,'input');
  assert.equal(result.current.play_activation.active,true);
  assert.equal(result.capabilities.any_pointer_fine,true);
  assert.equal(result.configured_virtual_keyboard,true);
  assert.equal(result.current.overlay.canvas_touch_action,'none');
  assert.equal(result.current.overlay.launch_touch_action,'pan-y');
  assert.equal(result.current.overlay.launch_scroll[1],520);
  assert.equal(result.lifecycle.find(row=>row.kind==='window_pageshow').persisted,true);
  assert.ok(!JSON.stringify(result).includes('quota'));
  assert.ok(!JSON.stringify(result).includes('private-type'));
})().catch(err=>{console.error(err);process.exit(1)});
"""
        subprocess.run(["node","-e",harness,compat.DIAGNOSTIC_SCRIPT],check=True,timeout=10)
if __name__=="__main__":unittest.main()
