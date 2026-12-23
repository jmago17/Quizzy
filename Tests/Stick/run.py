#!/usr/bin/env python3
"""Compila `ArcadeStick` (la clase, sin el selector de SwiftUI) para macOS y comprueba su respuesta al pulgar."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
with tempfile.TemporaryDirectory(prefix='quizzy-stick-') as t:
    code = (root / 'Quizzy/Games/ArcadeStick.swift').read_text().replace('#if os(iOS)', '', 1).split('/// «Dedo | Joystick»')[0]
    src = Path(t) / 'Checks.swift'
    src.write_text(code + (Path(__file__).parent / 'main.swift').read_text())
    out = Path(t) / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O', str(src), '-o', str(out)], env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=60)
