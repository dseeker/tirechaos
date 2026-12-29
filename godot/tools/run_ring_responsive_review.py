#!/usr/bin/env python3
"""Isolated ordinary saved-preference restart + optional actual native raster matrix.

No production gates, source edits, browser URL or forced game control writes.
Invoke after exact project import in the checked-out QA commit. For native
supply an independently selected live X11/Vulkan device; this is not GPU
performance or trailer art acceptance.
"""
import argparse, hashlib, json, os, pathlib, re, subprocess

KEY = "ring_compact_loft_hud"
PREFIX = "RING COMPACT ACTUAL "
PREF = "RING COMPACT PREF "

def one_json(log, prefix):
    rows = [json.loads(x[len(prefix):]) for x in log.splitlines() if x.startswith(prefix)]
    assert len(rows) == 1, (prefix, len(rows))
    return rows[0]

def run(args, folder, profile, expected, size=(720, 400), flags=(), capture=False, native=False, save=None):
    folder.mkdir()
    for part in ("config", "cache", "data"): (profile / part).mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, XDG_CONFIG_HOME=str(profile/"config"), XDG_CACHE_HOME=str(profile/"cache"), XDG_DATA_HOME=str(profile/"data"))
    cmd = [str(args.godot), "--path", str(args.project), "--fixed-fps", "120"]
    if native:
        assert env.get("DISPLAY"), "actual live X display must be provided"
        cmd += ["--display-driver", "x11", "--rendering-method", "forward_plus", "--resolution", f"{size[0]}x{size[1]}"]
    else: cmd += ["--headless"]
    cmd += ["--script", "res://tests/ring_compact_loft_review_qa.gd", "--", "--execute-ring-compact-loft-qa",
            f"--ring-compact-loft-qa-width={size[0]}", f"--ring-compact-loft-qa-height={size[1]}",
            f"--ring-compact-loft-qa-expect={'on' if expected else 'off'}", f"--trace={folder/'actual.jsonl'}", *flags]
    if capture: cmd += ["--capture-mode"]
    if native: cmd += [f"--ring-compact-loft-qa-native-out={folder/'png'}"]
    if save is not None: cmd += [f"--ring-compact-loft-qa-save={'on' if save else 'off'}"]
    with (folder/"console.log").open("w") as stream:
        try: rc = subprocess.run(cmd, env=env, text=True, stdout=stream, stderr=subprocess.STDOUT, timeout=args.timeout).returncode
        except subprocess.TimeoutExpired: rc = 124
    (folder/"rc.txt").write_text(str(rc))
    log = (folder/"console.log").read_text(errors="replace")
    assert rc != 124 and "SCRIPT ERROR:" not in log and "Parse Error:" not in log, log[-5000:]
    data = one_json(log, PREF if save is not None else PREFIX)
    data["rc"] = rc
    assert data["failures"] == len([x for x in log.splitlines() if x.startswith("FAIL ")])
    if save is not None:
        p = data["policy"]
        assert rc == data["failures"] == 0 and p["saved"] is save and p["runtime_effective"] is expected
        assert p["pending_restart"] is (save != expected)
    else:
        inherited_red = not expected and size[0] < 900
        assert (rc, data["failures"]) == ((1, 2) if inherited_red else (0, 0)), data
        assert data["rows"][0]["reflow"] is (expected and size[0] < 900)
        if inherited_red:
            assert not data["rows"][0]["inside"] and not data["actual_result"]
        else:
            assert all(x["inside"] and x["no_overlap"] and x["menu_clear"] for x in data["rows"])
            result = data["actual_result"]
            assert result["landed"] is True and result["points"] == result["score"] == 100 and result["distance"] < .20
    if native:
        from PIL import Image, ImageStat
        assert data["native_raster_requested"] and data["native_raster_written"] and data["native_raster_proven"] is False
        png_rows = data["native_frames"]
        expected_names = ["initial"] if inherited_red else (["initial", "resized-wide", "resized-narrow", "result"] if expected and size[0] < 900 else ["initial", "result"])
        assert [x["label"] for x in png_rows] == expected_names
        unique = set()
        for row in png_rows:
            p = folder/"png"/row["file"]
            assert p.name == row["label"]+".png" and p.is_file()
            digest = hashlib.sha256(p.read_bytes()).hexdigest()
            assert digest == row["sha256"] and digest not in unique
            unique.add(digest)
            actual_size = (960,540) if row["label"]=="resized-wide" else size
            assert row["renderer"] == "forward_plus" and row["draw_calls"] > 0 and row["primitives"] > 0
            assert tuple(row["size"]) == tuple(row["actual_view"]) == actual_size
            with Image.open(p) as im: im.verify()
            with Image.open(p) as im:
                im.load()
                assert im.format == "PNG" and im.size == actual_size and max(ImageStat.Stat(im.convert("RGB")).stddev) > 2
        data["independent_png_decode"] = True
    return data

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot",type=pathlib.Path,required=True)
    p.add_argument("--project",type=pathlib.Path,required=True)
    p.add_argument("--out",type=pathlib.Path,required=True)
    p.add_argument("--source",required=True)
    p.add_argument("--mode",choices=("saved","native"),required=True)
    p.add_argument("--timeout",type=int,default=180)
    a=p.parse_args(); a.project=a.project.resolve();a.out=a.out.resolve();a.godot=a.godot.resolve()
    assert re.fullmatch(r"[a-f0-9]{40}",a.source)
    # Exact caller checkout; import must have happened before this independent fixture.
    git=lambda *parts: subprocess.check_output(["git","-C",str(a.project),*parts],text=True).strip()
    assert git("rev-parse","HEAD")==a.source and not git("status","--porcelain","--untracked-files=no")
    a.out.mkdir(); rows={};errors=[]
    try:
        if a.mode=="saved":
            profile=a.out/"ordinary-profile"
            steps=[
                ("save-on",False,(720,400),(),True),
                ("restart-on-720",True,(720,400),(),None),
                ("explicit-negative-saved-on",False,(720,400),("--ring-compact-loft-hud","--no-ring-compact-loft-hud"),None),
                ("restart-on-800",True,(800,450),(),None),
                ("save-off",True,(720,400),(),False),
                ("restart-off-720",False,(720,400),(),None),
                ("restart-off-wide",False,(960,540),(),None)]
            for name,expected,size,flags,save in steps:
                try: rows[name]=run(a,a.out/name,profile,expected,size,flags,save=save)
                except Exception as e: errors.append([name,str(e)])
        else:
            for size in ((720,400),(800,450),(960,540)):
                for name,expected,flags in (("stock",False,()),("positive",True,("--ring-compact-loft-hud",)),("negative",False,("--ring-compact-loft-hud","--no-ring-compact-loft-hud"))):
                    arm=f"{size[0]}x{size[1]}-{name}"
                    try: rows[arm]=run(a,a.out/arm,a.out/(arm+"-profile"),expected,size,flags,capture=True,native=True)
                    except Exception as e: errors.append([arm,str(e)])
        completed=[x["actual_result"] for x in rows.values() if x.get("actual_result")]
        # Runtime/platform may differ in solver floating precision. Within the
        # exact fixed-step matrix, no UI layout must change the actual result.
        assert completed and all(x==completed[0] for x in completed)
        assert not errors, errors
    finally:
        drift=git("status","--porcelain","--untracked-files=no")
        (a.out/"actual-review.json").write_text(json.dumps({"source":a.source,"mode":a.mode,"rows":rows,"errors":errors,"tracked_drift":drift,"visual_editorial_accepted":False},indent=2))
        assert not drift, drift
if __name__=="__main__":main()
