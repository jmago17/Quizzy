#!/usr/bin/env python3
"""Flechazo: compila el modelo (Quizzy/Games/ArrowsModel.swift) para macOS y comprueba que cada
tablero generado se puede vaciar, que la generación es estable por semilla y que el tablero va
lleno. DEVELOPER_DIR por comando."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
gen = (root / 'Quizzy/Games/PuzzleGenerator.swift').read_text()
rng = gen[gen.index('struct SeededGenerator'):gen.index('struct NaturalClue')]
model = (root / 'Quizzy/Games/ArrowsModel.swift').read_text().split('\n', 1)[1].rsplit('#endif', 1)[0]
head = 'import Foundation\nstruct GridCell: Hashable, Sendable { let row: Int; let col: Int }\n'
with tempfile.TemporaryDirectory(prefix='quizzy-arrows-') as t:
    src = Path(t) / 'Checks.swift'
    src.write_text(head + rng + model + (Path(__file__).parent / 'main.swift').read_text())
    out = Path(t) / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O', '-module-cache-path',
                    '/tmp/quizzy-arrows-module-cache', str(src), '-o', str(out)], env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=600)
