#!/usr/bin/env python3
"""Flotilla: compila el modelo (Quizzy/Games/FleetModel.swift) para macOS y comprueba reglas, generador
(pistas ambiguas pero acotadas, jugador automático en ≤ 4 rondas), sesión guardada y tiempos."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
gen = (root / 'Quizzy/Games/PuzzleGenerator.swift').read_text()
rng = gen[gen.index('struct SeededGenerator'):gen.index('struct NaturalClue')]
model = (root / 'Quizzy/Games/FleetModel.swift').read_text().split('\n', 1)[1].rsplit('#endif', 1)[0]
with tempfile.TemporaryDirectory(prefix='quizzy-fleet-') as t:
    src = Path(t) / 'Checks.swift'
    src.write_text('import Foundation\n' + rng + model + (Path(__file__).parent / 'main.swift').read_text())
    out = Path(t) / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O', '-module-cache-path',
                    '/tmp/quizzy-fleet-module-cache', str(src), '-o', str(out)], env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=600)
