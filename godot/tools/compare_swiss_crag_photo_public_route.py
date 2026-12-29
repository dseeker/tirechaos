#!/usr/bin/env python3
"""Compare real exact stock/positive/negative Swiss route logs; no render claims."""
import argparse, hashlib, json, pathlib, re

def rows(log, prefix):
    matches = [line[len(prefix):] for line in log.splitlines() if line.startswith(prefix)]
    if len(matches) != 1:
        raise ValueError(f"{prefix}: expected one actual row, got {len(matches)}")
    return json.loads(matches[0])

def digest(value):
    return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(",",":"),allow_nan=False).encode()).hexdigest()

def compare(raw, oracle, out):
    arms = {}
    errors = []
    for arm in ("stock","positive","negative"):
        try:
            path=raw/f"{arm}.log"
            log=path.read_text()
            if (raw/f"{arm}.exit").read_text().strip()!="0":
                raise ValueError("actual process not successful")
            if re.search(r"SCRIPT ERROR:|PARSE ERROR:|^ERROR:",log,re.M|re.I):
                raise ValueError("actual process reported engine error")
            if len(re.findall(r"^SWISS CRAG PHOTO PUBLIC ROUTE (?:17/17|18/18) failures=0$",log,re.M))!=1:
                raise ValueError("strict fixture pass witness absent")
            visual=rows(log,"SWISS CRAG PHOTO VISUAL ")
            collider=rows(log,"SWISS CRAG PHOTO COLLIDERS ")
            physical=rows(log,"SWISS CRAG PHOTO PHYSICAL ROWS ")
            summary=rows(log,"SWISS CRAG PHOTO ROUTE ACTUAL ")
            positive=arm=="positive"
            expected_stride=[48,208] if positive else [0,256]
            if visual["arm"]!=arm or visual["crags"]!=positive or visual["photo"]!=positive or len(visual["strides"])!=256 or [visual["strides"].count(2),visual["strides"].count(4)]!=expected_stride:
                raise ValueError("actual visual flag/stride witness wrong")
            if visual["coarse_triangles"]!=(455680 if positive else 311296):
                raise ValueError("actual coarse mesh indexed triangle count wrong")
            if not all(collider[k]["shapes"]>0 and re.fullmatch(r"[a-f0-9]{64}",collider[k]["sha256"]) for k in ("ready","end")):
                raise ValueError("actual physical collider shape witnesses missing")
            if positive and visual["photo_size"]!=[2048,2048]:
                raise ValueError("actual photo missing")
            if not positive and visual["photo"] is not False:
                raise ValueError("negative/default photo active")
            if len(physical)<91 or [r["tick"] for r in physical]!=[-1]+list(range(len(physical)-1)):
                raise ValueError("actual full physical rows missing or nonsequential")
            if not all(r["support"]["ok"] for r in physical):
                raise ValueError("actual row missing support")
            if summary["score"]!=494 or summary["post_contact_ticks"]!=90 or summary["missing_support_ticks"]!=0 or summary["below_ticks"]!=0:
                raise ValueError("actual ledger/support summary not qualified")
            arms[arm]={"visual":visual,"collider":collider,"rows":physical,"summary":summary,"raw_sha256":hashlib.sha256(path.read_bytes()).hexdigest(),"rows_sha256":digest(physical)}
        except Exception as e:
            errors.append(f"{arm}: {e}")
    if len(arms)==3:
        if not (arms["stock"]["rows"]==arms["positive"]["rows"]==arms["negative"]["rows"]):
            errors.append("native headless physics rows differ across the three actual arms")
        if not (arms["stock"]["collider"]==arms["positive"]["collider"]==arms["negative"]["collider"]):
            errors.append("actual resident physical collider hashes differ across arms")
        if not (arms["stock"]["summary"]==arms["positive"]["summary"]==arms["negative"]["summary"]):
            errors.append("actual route summaries differ across arms")
        current_prior=dict(arms["stock"]["summary"])
        current_prior.pop("recipe")
        if current_prior!=oracle["predecessor_stock_summary_except_catalog_labels"]:
            errors.append("actual stock route differs from previously verified predecessor stock summary")
    report={"scope":"native headless only; actual source options and complete route state; no screenshot, performance or public release claim",
            "source":"a03888ca39db3a1d408dfcca55c02ece1f3dced8","actual_arms":arms,"errors":errors,"pass":not errors}
    out.write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
    for e in errors: print(e)
    print("SWISS CRAG PHOTO MATCHED PASS" if not errors else "SWISS CRAG PHOTO MATCHED FAIL")
    return not errors

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("raw",type=pathlib.Path)
    p.add_argument("oracle",type=pathlib.Path)
    p.add_argument("out",type=pathlib.Path)
    a=p.parse_args()
    raise SystemExit(0 if compare(a.raw,json.loads(a.oracle.read_text()),a.out) else 1)
