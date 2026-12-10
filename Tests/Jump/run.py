#!/usr/bin/env python3
"""Compila el motor de Brinco (QuizzyWatch/WatchArcade.swift + WatchJumpView.swift) para macOS con unos
sustitutos mínimos y comprueba la tinta y las mejoras (escudo, submarino, casco, tinta triple), además de
partidas con el piloto automático. Sin simulador ni interfaz. DEVELOPER_DIR por comando.
Las partidas usan QW_JUMP_CRABS=1 y QW_JUMP_ITEMS=1 (muchos cangrejos y mejoras) en el proceso de prueba."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
with tempfile.TemporaryDirectory(prefix='quizzy-jump-') as t:
    work = Path(t)
    here = Path(__file__).parent
    parts = [here / 'stubs.swift', root / 'QuizzyWatch/WatchArcade.swift', root / 'QuizzyWatch/WatchJumpView.swift', here / 'main.swift']
    src = work / 'Checks.swift'
    src.write_text('\n'.join(p.read_text() for p in parts))
    out = work / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O', '-D', 'DEBUG',
                    '-module-cache-path', '/tmp/quizzy-jump-module-cache', str(src), '-o', str(out)],
                   env=env, check=True, timeout=600)
    subprocess.run([str(out)] + __import__('sys').argv[1:], env=dict(env, QW_JUMP_CRABS='1', QW_JUMP_ITEMS='1'), check=True, timeout=900)
