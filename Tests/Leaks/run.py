#!/usr/bin/env python3
"""Compila el motor de Goteras (QuizzyWatch/WatchArcade.swift + WatchLeaksView.swift) para macOS
con unos sustitutos mínimos y juega partidas simuladas con el piloto automático: sin simulador ni
interfaz. Comprueba que el fontanero se coloca por puestos (justo bajo cada junta y en los bidones)
y que, colocado en su puesto, recoge todas las gotas. DEVELOPER_DIR por comando."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
with tempfile.TemporaryDirectory(prefix='quizzy-leaks-') as t:
    work = Path(t)
    here = Path(__file__).parent
    parts = [here / 'stubs.swift', root / 'QuizzyWatch/WatchArcade.swift', root / 'QuizzyWatch/WatchLeaksView.swift', here / 'main.swift']
    src = work / 'Checks.swift'
    src.write_text('\n'.join(p.read_text() for p in parts))
    out = work / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O', '-D', 'DEBUG',
                    '-module-cache-path', '/tmp/quizzy-leaks-module-cache', str(src), '-o', str(out)],
                   env=env, check=True, timeout=600)
    subprocess.run([str(out)] + __import__('sys').argv[1:], env=env, check=True, timeout=900)
