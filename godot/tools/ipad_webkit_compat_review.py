"""Held dedicated iPad WebKit compatibility review: staged virtual keyboard and
explicit passive local capability diagnostics. No runtime/game settings changes.
"""
from pathlib import Path
import json
from ipad_web_full_quality_review import MARKER, unique

VK_MARKER = "window.__tireChaosIpadVirtualKeyboardReview = true;"
DIAGNOSTIC_MARKER = "const TC_IPAD_CAPABILITIES_REVIEW = true;"

def enabled(positive=False, negative=False):
    return bool(positive and not negative)

def require_profile(dedicated: bool, keyboard: bool, capabilities: bool):
    if (keyboard or capabilities) and not dedicated:
        raise RuntimeError("iPad WebKit review requires the explicit full-quality dedicated profile")

# No UA, raw keys, text, coordinates, pointer IDs, storage contents, external
# sends, timers, context creation or input interception. Only event kinds and
# capability availability, bounded local counts, explicit build+URL opt-in.
DIAGNOSTIC_SCRIPT = r"""
    const TC_IPAD_CAPABILITIES_REVIEW = true;
    (() => {
      const q = new URLSearchParams(location.search);
      if (q.get("ipad-capabilities") !== "1" || q.get("no-ipad-capabilities") === "1") return;
      const canvas = document.getElementById("canvas");
      const play = document.getElementById("play");
      if (!canvas || !play) return;
      const MAX = 4096;
      const counts = Object.create(null);
      const lifecycle = [];
      let playActivation = null;
      let storage = {estimate: "unavailable", persisted: "unavailable"};
      const inc = key => { counts[key] = Math.min(MAX, (counts[key] || 0) + 1); };
      function activation() {
        const a = navigator.userActivation;
        return a ? {active: !!a.isActive, has_been_active: !!a.hasBeenActive} : null;
      }
      function focusKind() {
        const el = document.activeElement;
        return el === canvas ? "canvas" : el && el.tagName === "INPUT" ? "input" :
          el && el.tagName === "TEXTAREA" ? "textarea" : "other";
      }
      function eventKind(kind, evt) {
        if (!evt.isTrusted) return;
        inc(kind);
        if (lifecycle.length >= 32) lifecycle.shift();
        lifecycle.push({kind, visible: document.visibilityState, focus: focusKind(),
          persisted: (kind === "window_pageshow" || kind === "window_pagehide") ? !!evt.persisted : null});
      }
      const passive = {capture: true, passive: true};
      for (const kind of ["pointerdown", "pointerup", "pointercancel"]) {
        canvas.addEventListener(kind, evt => {
          if (!evt.isTrusted) return;
          const type = ["mouse", "touch", "pen"].includes(evt.pointerType) ? evt.pointerType : "other";
          inc(kind + "_" + type);
        }, passive);
      }
      // Canvas only; counted event kind, never inspect a key or text value.
      for (const kind of ["touchstart", "touchend", "touchcancel", "mousedown", "mouseup", "wheel", "keydown", "keyup"]) {
        canvas.addEventListener(kind, evt => { if (evt.isTrusted) inc(kind); }, passive);
      }
      play.addEventListener("click", evt => {
        if (!evt.isTrusted) return;
        inc("play_click");
        playActivation = activation();
      }, passive);
      for (const kind of ["webglcontextlost", "webglcontextrestored", "focus", "blur"]) {
        canvas.addEventListener(kind, evt => eventKind(kind, evt), passive);
      }
      for (const kind of ["visibilitychange", "fullscreenchange", "webkitfullscreenchange", "focusin", "focusout"]) {
        document.addEventListener(kind, evt => eventKind(kind, evt), passive);
      }
      for (const kind of ["pagehide", "pageshow", "orientationchange", "resize", "focus", "blur"]) {
        window.addEventListener(kind, evt => eventKind("window_" + kind, evt), passive);
      }
      if (window.visualViewport) {
        window.visualViewport.addEventListener("resize", evt => eventKind("visual_viewport_resize", evt), passive);
      }
      // Read-only API availability/result. No storage requests, writes,
      // private values or exact quota/usage values retained or returned.
      try {
        if (navigator.storage && typeof navigator.storage.estimate === "function") {
          storage.estimate = "pending";
          Promise.resolve(navigator.storage.estimate()).then(value => {
            storage.estimate = value && Number.isFinite(value.quota) && Number.isFinite(value.usage) ? "available" : "invalid";
          }, () => { storage.estimate = "rejected"; });
        }
        if (navigator.storage && typeof navigator.storage.persisted === "function") {
          storage.persisted = "pending";
          Promise.resolve(navigator.storage.persisted()).then(value => {
            storage.persisted = typeof value === "boolean" ? value : "invalid";
          }, () => { storage.persisted = "rejected"; });
        }
      } catch (_) {
        storage.estimate = "unavailable";
        storage.persisted = "unavailable";
      }
      const media = query => typeof window.matchMedia === "function" ? !!window.matchMedia(query).matches : null;
      function storageAvailable() { try { return !!navigator.storage; } catch (_) { return false; } }
      function actualTouchAction(el) { return el && typeof window.getComputedStyle === "function" ? window.getComputedStyle(el).touchAction : null; }
      function overlayWitness() {
        const overlay = document.getElementById("launch");
        return {canvas_touch_action: actualTouchAction(canvas), body_touch_action: actualTouchAction(document.body),
          launch_touch_action: actualTouchAction(overlay), launch_scroll: overlay ? [overlay.clientHeight, overlay.scrollHeight, overlay.scrollTop] : null};
      }
      window.__tireChaosIpadCompatibilitySnapshot = () => ({
        review: true,
        dedicated_profile: window.__tireChaosIpadFullQualityProfile === true,
        configured_virtual_keyboard: GODOT_CONFIG.experimentalVK === true,
        configured_threads: GODOT_THREADS_ENABLED === true,
        capabilities: {
          touch_points: Number.isFinite(navigator.maxTouchPoints) ? navigator.maxTouchPoints : null,
          touch_event: "ontouchstart" in window, pointer_event: typeof window.PointerEvent === "function",
          pointer_coarse: media("(pointer: coarse)"), pointer_fine: media("(pointer: fine)"),
          any_pointer_coarse: media("(any-pointer: coarse)"), any_pointer_fine: media("(any-pointer: fine)"),
          hover: media("(hover: hover)"), any_hover: media("(any-hover: hover)"),
          secure_context: window.isSecureContext === true, cross_origin_isolated: window.crossOriginIsolated === true,
          shared_array_buffer: typeof window.SharedArrayBuffer === "function", wasm: typeof window.WebAssembly === "object",
          webgl2_constructor: typeof window.WebGL2RenderingContext === "function",
          audio_context_constructor: typeof window.AudioContext === "function" || typeof window.webkitAudioContext === "function",
          audio_worklet_node: typeof window.AudioWorkletNode === "function",
          fullscreen_api: typeof canvas.requestFullscreen === "function" || typeof canvas.webkitRequestFullscreen === "function",
          orientation_api: !!(window.screen && window.screen.orientation),
          visual_viewport: !!window.visualViewport,
          idb_api: "indexedDB" in window, storage_api: storageAvailable(),
          standalone: media("(display-mode: standalone)") === true || navigator.standalone === true
        },
        current: {
          activation: activation(), play_activation: playActivation ? {...playActivation} : null,
          visibility: document.visibilityState, focus: focusKind(),
          fullscreen: !!(document.fullscreenElement || document.webkitFullscreenElement),
          viewport: typeof window.__tireChaosIpadViewportSnapshot === "function" ? window.__tireChaosIpadViewportSnapshot() : null,
          storage: {...storage}, overlay: overlayWitness()
        },
        events: {...counts}, lifecycle: lifecycle.map(row => ({...row})),
        caveat: "Passive capability and event-kind counts only; no actual GPU/audio/storage/keyboard or physical device qualification."
      });
    })();
"""

def stage_review(stage: Path, keyboard=False, capabilities=False):
    if not keyboard and not capabilities:
        return
    shell = stage/"web/shell.html"
    presets = stage/"export_presets.cfg"
    src = shell.read_text()
    raw = presets.read_text()
    if src.count(MARKER)!=1 or raw.count("html/canvas_resize_policy=0")!=1:
        raise RuntimeError("WebKit review requires already staged dedicated full-quality shell")
    if VK_MARKER in src or DIAGNOSTIC_MARKER in src:
        raise RuntimeError("WebKit review staging cannot be repeated")
    injection = ""
    if keyboard:
        raw = unique(raw, "html/experimental_virtual_keyboard=false", "html/experimental_virtual_keyboard=true")
        injection += "    "+VK_MARKER+"\n"
    if capabilities:
        injection += DIAGNOSTIC_SCRIPT+"\n"
    src = unique(src, "    const engine = new Engine(GODOT_CONFIG);", injection+"    const engine = new Engine(GODOT_CONFIG);")
    # Only a staged copy, not the original preset/shell. Avoid a write to
    # the preset for diagnostics-only so bytes remain unchanged.
    if keyboard:
        presets.write_text(raw)
    shell.write_text(src)

def verify_exported_shell(html: str, keyboard=False, capabilities=False):
    if not keyboard and not capabilities:
        return
    if html.count(MARKER)!=1 or html.count(VK_MARKER)!=int(bool(keyboard)) or html.count(DIAGNOSTIC_MARKER)!=int(bool(capabilities)):
        raise RuntimeError("Unexpected actual WebKit review marker inventory")
    key="const GODOT_CONFIG = "
    if html.count(key)!=1:
        raise RuntimeError("Missing or ambiguous actual Godot export config")
    config,_=json.JSONDecoder().raw_decode(html.split(key,1)[1].lstrip())
    if not isinstance(config,dict) or config.get("experimentalVK") is not bool(keyboard) or config.get("canvasResizePolicy")!=0:
        raise RuntimeError("Actual exporter keyboard or dedicated canvas config differs from review request")
