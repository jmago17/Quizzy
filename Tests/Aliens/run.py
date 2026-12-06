#!/usr/bin/env python3
"""Compila el motor de Marcianitos (QuizzyWatch/WatchArcade.swift + WatchAliensView.swift) para macOS con
sustitutos mínimos y juega partidas simuladas con el piloto automático, en tamaño de reloj (opciones
apagadas, como siempre) y de iPhone (formaciones 10×5, entradas, tiradores, escuadrillas y nodriza).
Sin simulador ni interfaz. DEVELOPER_DIR por comando."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
with tempfile.TemporaryDirectory(prefix='quizzy-aliens-') as t:
    work = Path(t)
    here = Path(__file__).parent
    parts = [here / 'stubs.swift', root / 'QuizzyWatch/WatchArcade.swift', root / 'QuizzyWatch/WatchAliensView.swift', here / 'main.swift']
    src = work / 'Checks.swift'
    src.write_text('\n'.join(p.read_text() for p in parts))
    out = work / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O', '-D', 'DEBUG',
                    '-module-cache-path', '/tmp/quizzy-aliens-module-cache', str(src), '-o', str(out)],
                   env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=900)
