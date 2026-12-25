"""Repeatable local QA. Requires Godot 4.8 and Python 3; no network."""
import argparse
import os
from pathlib import Path
import subprocess
import sys
import time

from validate_trace import validate

PROJECT = Path(__file__).resolve().parents[1]


def run(command, log, timeout):
    print("Running", log.name, flush=True)
    start = time.monotonic()
    with log.open("w", encoding="utf-8") as file:
        result = subprocess.run(command, cwd=PROJECT, stdout=file, stderr=subprocess.STDOUT,
                                timeout=timeout, check=False)
    print(f"{log.name}: {time.monotonic()-start:.1f}s (exit {result.returncode})", flush=True)
    if result.returncode:
        raise RuntimeError(f"Failed: {log}. Read the log for details.")
    text = log.read_text(encoding="utf-8", errors="replace")
    if "SCRIPT ERROR:" in text or "SHADER ERROR:" in text or "Shader compilation failed" in text:
        raise RuntimeError(f"Engine reported a script or shader error: {log}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--out", type=Path, default=PROJECT / "qa-output")
    parser.add_argument("--render", action="store_true", help="Also capture frame-by-frame Forward+ screenshots; needs working graphics/display.")
    parser.add_argument("--resolution", default="1280x720")
    args = parser.parse_args()
    output = args.out.resolve()
    output.mkdir(parents=True, exist_ok=True)
    base = [args.godot, "--path", str(PROJECT)]
    run(base+["--headless", "--editor", "--import", "--quit"], output/"import.log", 120)
    for script in ("smoke", "playtest", "ui_controls", "matrix"):
        trace = output / f"{script}.jsonl"
        extras = [] if script == "matrix" else ["--", f"--trace={trace}"]
        run(base+["--headless", "--fixed-fps", "120", "--script", f"tests/{script}.gd"]+extras,
            output / f"{script}.log", 180)
        if extras:
            validate(trace)
    if args.render:
        trace = output/"forward-plus.jsonl"
        run(base+["--audio-driver","Dummy","--rendering-method","forward_plus",
                  "--resolution",args.resolution,"--fixed-fps","120","--script","tests/playtest.gd",
                  "--",f"--trace={trace}",f"--capture-dir={output/'frames'}"],
            output/"forward-plus.log", 600)
        validate(trace)
    print(f"QA evidence: {output}")


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, subprocess.TimeoutExpired) as exc:
        print(exc, file=sys.stderr)
        sys.exit(1)
