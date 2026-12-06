#!/usr/bin/env python3
"""Compila el modelo del Sudoku (Quizzy/Games/SudokuModel.swift) para macOS y comprueba el generador:
rejillas válidas, solución única, nivel medido con el calificador, determinismo por semilla, tiempos y el
guardado de la partida. Sin simulador. DEVELOPER_DIR por comando."""
import os, subprocess, tempfile, re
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
stub = 'import Foundation\nenum AppLanguage { static func text(_ es: String, _ en: String) -> String { es } }\n'
with tempfile.TemporaryDirectory(prefix='quizzy-sudoku-') as t:
    work = Path(t); src = work / 'Checks.swift'
    src.write_text('\n'.join([stub, seeded, core(root / 'Quizzy/Games/SudokuModel.swift'), (Path(__file__).parent / 'main.swift').read_text()]))
    out = work / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O',
                    '-module-cache-path', '/tmp/quizzy-sudoku-module-cache', str(src), '-o', str(out)], env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=900)
