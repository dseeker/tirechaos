#!/usr/bin/env python3
"""Launch an opt-in Godot GPU profiling or RenderDoc capture session."""
import argparse
import shlex
import shutil
import subprocess
from pathlib import Path


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot', default='godot', help='Godot executable')
    p.add_argument('--project', type=Path, default=Path(__file__).resolve().parents[1])
    p.add_argument('--renderdoc', action='store_true', help='Open via RenderDoc capture CLI (requires separate installation)')
    p.add_argument('--capture-dir', type=Path, default=Path('gpu-profiles'))
    p.add_argument('--dry-run', action='store_true')
    p.add_argument('game_args', nargs=argparse.REMAINDER)
    args = p.parse_args()
    project = args.project.resolve()
    if not (project / 'project.godot').is_file():
        p.error(f'No project.godot at {project}')
    command = [args.godot, '--path', str(project), '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan', '--gpu-profile']
    if args.renderdoc:
        command += ['--generate-spirv-debug-info']
    if args.game_args:
        command += args.game_args if args.game_args[0] == '--' else ['--', *args.game_args]
    if args.renderdoc:
        output = args.capture_dir.resolve()
        command = ['renderdoccmd', 'capture', '-c', str(output / 'tire-chaos'), *command]
    print(shlex.join(command), flush=True)
    if args.dry_run:
        return 0
    if not shutil.which(args.godot):
        p.error('Godot executable not found')
    if args.renderdoc:
        if not shutil.which('renderdoccmd'):
            p.error('Install RenderDoc separately, or omit --renderdoc')
        output.mkdir(parents=True, exist_ok=True)
    return subprocess.call(command)


if __name__ == '__main__':
    raise SystemExit(main())
