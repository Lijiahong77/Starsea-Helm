"""Replay the ordinary project entry in an isolated snapshot; never open a window."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROBE = "natural_ten_autoload.gd"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", required=True, type=Path, help="fresh evidence directory")
    parser.add_argument("--seed", type=int, default=71011, help="tactical pool seed only; not a wave override")
    parser.add_argument("--baseline", action="store_true", help="permit unimplemented main variants; never report a beam pass")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory(prefix="starsea-ten-",dir=os.environ.get("TMPDIR")) as name:
        stage = Path(name)
        for folder in ("assets", "features", "scripts", "scenes", "art_v01"):
            shutil.copytree(ROOT / folder, stage / folder)
        project = (ROOT / "project.godot").read_bytes()
        # Add an observer to the copied config. No --script / scene / main-loop override.
        if b"[autoload]" in project:
            raise ValueError("Merge the observer into existing autoloads before running")
        (stage / "project.godot").write_bytes(project + b'\n[autoload]\nTenWaveObserver="*res://natural_ten_autoload.gd"\n')
        shutil.copy2(ROOT / "tests" / PROBE, stage / PROBE)
        manifest = {str(f.relative_to(stage).as_posix()): hashlib.sha256(f.read_bytes()).hexdigest()
                    for f in sorted(stage.rglob('*')) if f.is_file()}
        (out / "manifest.json").write_text(json.dumps({"source_project_sha256":hashlib.sha256(project).hexdigest(), "snapshot":manifest}, indent=2),encoding="utf-8")
        env = dict(os.environ, TEN_SEED=str(args.seed), TEN_BASELINE=str(int(args.baseline)))
        common = [args.godot, "--headless", "--path", str(stage), "--log-file", str(stage / "engine.log")]
        for label, flags, limit in [("import", ["--editor", "--import"], 100), ("run", ["--fixed-fps", "60", "--quit-after", "180000"], 270)]:
            path = out / (label + ".log")
            with path.open("wb") as stream:
                result = subprocess.run(common + flags, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=limit)
            log = path.read_text(encoding="utf-8", errors="replace")
            if result.returncode or "SCRIPT ERROR" in log or "ERROR:" in log:
                print(log[-4500:]); return result.returncode or 1
        required = "TEN_BASELINE_COMPLETE" if args.baseline else "TEN_BEAM_PASS"
        print(log[-4500:]); return 0 if required in log else 1


if __name__ == "__main__":
    raise SystemExit(main())
