"""Run actual Godot processes against fresh, project-local station slots; no display/user save access."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import uuid

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / '.godot' / 'station-checkpoint-tests'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True)
    parser.add_argument('--out', required=True, type=Path, help='new evidence directory')
    a = parser.parse_args()
    a.out.mkdir(parents=True, exist_ok=False)
    prefix = 'run_' + uuid.uuid4().hex + '_'
    source = BASE / (prefix + 'create')
    def run(mode):
        fixture = BASE / (prefix + mode)
        if mode not in ('create', 'isolated'):
            shutil.copytree(source, fixture)
            if mode == 'failwrite': (fixture / 'station.json.tmp').mkdir()
            if mode in ('backup', 'bad'): (fixture / 'station.json').write_bytes(b'{truncated')
            if mode == 'bad':
                # Valid digest but invalid schema (no mounted-turret report).
                body = '{"version":1,"stop":8,"total":8}'
                (fixture / 'station.json.bak').write_text(json.dumps({'payload':body,'sha256':hashlib.sha256(body.encode()).hexdigest()}), encoding='utf-8')
        cmd = [a.godot, '--headless', '--path', str(ROOT), '--fixed-fps', '60', '--log-file',
               str((a.out / (mode + '-engine.log')).resolve()), '--script', 'res://tests/station_checkpoint.gd', '--']
        if mode != 'isolated': cmd += ['--station-checkpoint-test=' + prefix + mode]
        result = subprocess.run(cmd + [mode], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        (a.out / (mode + '.log')).write_bytes(result.stdout)
        log = result.stdout.decode('utf-8', 'replace')
        marker = {'create':'REQUEST_SAVE_EXIT','isolated':'PASS ordinary headless','failwrite':'RETRY_SAVE_EXIT'}.get(mode, 'STATION_CHECKPOINT ' + mode + ' failures=0')
        if result.returncode or 'FAIL ' in log or 'ERROR:' in log or marker not in log:
            raise RuntimeError(mode + ': ' + log)
        if mode == 'failwrite':
            committed = json.loads(json.loads((fixture / 'station.json').read_text('utf-8'))['payload'])
            assert committed['slots']['port'] == 'flak', 'retry did not commit the new physical fit'
        print(mode + ': PASS', flush=True)
    for mode in ('create', 'resume', 'failwrite', 'backup', 'bad', 'bench', 'isolated'): run(mode)
    shutil.copy2(source / 'station.json.oracle', a.out / 'observed-station.json')
    print('PASS station checkpoint cross-process and faults')

if __name__ == '__main__': main()
