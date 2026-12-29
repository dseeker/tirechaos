# Exact held source synthetic profile and shell checks — not actual iPad proof

Source830c36c245dd5c962f6491dbeb0c012fdbb70cad. Independently fetched small exact source subset and matched Git blob hashes: build_web.py25204582836bd989e18b3ed1fd9e6c4865926b2b, shell helper65b6d14ac3b62283c01d121ccdfa8aaa591f5658, Python tests97315a689028fddeecb0e92c6106010a69688885, WebProfile8c3c03e9a484eac59b73f73bc2ee7218e8de586d, PlayerSettingsdfe3cc920d8dc5a40ea33299a073f6daff02358e, Descent62e5ea244323ef800d6f79b14763ad500c7f2f41, unchanged projectea29b8f6ef9dd252b7752f0157e5d4985cf7238f. No project import/export or full source checkout.

Python compile and five synthetic tests passed: explicit positive/negative, actual staged shell marker/quality argument/safe area, old fallback, dedicated 2048/.92 vs ordinary 1024/.82, physical source guards. Node24.24.0 `--check` actual exact shell source SCRIPT passed. New separate mocked DOM contract test 2 suites pass: synthetic CSS1180×820 at DPR2→2360×1640, one coalesced real resize callback, unchanged size no write, simulated rotation820×1180→1640×2360, invalid zero-width no write, no actual touch interception in shell listener registration, optional1200 bounded frame callbacks skips hidden gaps, p50/p95/p99, context-loss event count, no auto scale. Initial synthetic harness mistakenly omitted window.ResizeObserver (real browser API exists on window), failed before test rotation; fixed mock only and tests pass unchanged actual shell source. These are synthetic JS/Python checks, not Safari/WebGL, actual CSS layout, actual real touch or iPad device evidence.

Reproduce on exact source:
```sh
cd godot/tools
python -m py_compile build_web.py ipad_web_full_quality_review.py test_ipad_web_full_quality_review.py
python -m unittest -v test_ipad_web_full_quality_review
python -c 'from pathlib import Path; import ipad_web_full_quality_review as p; Path("/tmp/tc-ipad-shell-review.js").write_text(p.SCRIPT)'
node --check /tmp/tc-ipad-shell-review.js
node test_ipad_web_shell_policy.js /tmp/tc-ipad-shell-review.js
```
No release/host, no heavy local slot, no actual gameplay claims. Next actual GDScript parser and combined touch source QA only after independent review and resource handoff.
