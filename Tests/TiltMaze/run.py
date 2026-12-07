#!/usr/bin/env python3
"""Compila el Laberinto de bola (MazeModel + TiltMazeModel) para macOS y lo juega con el piloto automático en
cientos de semillas: todos se pueden resolver, la bola nunca atraviesa paredes ni sale del tablero, y los agujeros,
banderas y la meta están donde deben. Sin simulador. DEVELOPER_DIR por comando."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
def core(p):
    t = p.read_text()
    if t.startswith('#if os('): t = t.split('\n', 1)[1]
    t = t.rstrip()
    if t.endswith('#endif'): t = t[:-6]
    return t
gen = (root / 'Quizzy/Games/PuzzleGenerator.swift').read_text()
seeded = gen[gen.index('struct SeededGenerator'):gen.index('struct NaturalClue')]
models = (root / 'Quizzy/Games/PuzzleModels.swift').read_text()
grid = models[models.index('struct GridCell'):]
grid = grid[:grid.index('\n}\n') + 3]
with tempfile.TemporaryDirectory(prefix='quizzy-tiltmaze-') as t:
    work = Path(t); src = work / 'Checks.swift'
    src.write_text('\n'.join(['import Foundation\nimport CoreGraphics', seeded, grid,
                              core(root / 'Quizzy/Games/MazeModel.swift'), core(root / 'Quizzy/Games/TiltMazeModel.swift'),
                              (Path(__file__).parent / 'main.swift').read_text()]))
    out = work / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O',
                    '-module-cache-path', '/tmp/quizzy-tiltmaze-module-cache', str(src), '-o', str(out)], env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=900)
