#!/usr/bin/env python3
'''Compile the standalone contract and write ABI and bytecode artifacts.'''

import json
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'AccessBitmapMatrix.sol'
ARTIFACTS = ROOT / 'artifacts'


def main() -> int:
    solc = shutil.which('solc')
    if solc is None:
        print('solc not found on PATH', file=sys.stderr)
        return 1
    ARTIFACTS.mkdir(exist_ok=True)
    command = [solc, '--combined-json', 'abi,bin', str(SOURCE)]
    completed = subprocess.run(command, capture_output=True, text=True)
    if completed.returncode != 0:
        print(completed.stderr, file=sys.stderr)
        return completed.returncode
    payload = json.loads(completed.stdout)
    contracts = payload.get('contracts', {})
    if not contracts:
        print('no contracts produced', file=sys.stderr)
        return 1
    name, data = next(iter(contracts.items()))
    stem = name.rsplit(':', 1)[-1]
    (ARTIFACTS / f'{stem}.abi.json').write_text(json.dumps(json.loads(data['abi']), indent=2) + '\n')
    (ARTIFACTS / f'{stem}.bin').write_text(data['bin'] + '\n')
    print(f'wrote artifacts for {stem}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
