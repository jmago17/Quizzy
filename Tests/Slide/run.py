#!/usr/bin/env python3
"""Compila `ArcadeSlide` y `TiltAim` (sin la parte de SwiftUI ni el sensor) para macOS y comprueba su respuesta."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
with tempfile.TemporaryDirectory(prefix='quizzy-slide-') as t:
    code = (root / 'Quizzy/Games/ArcadeSlide.swift').read_text().replace('#if os(iOS)', '', 1).split('/// «Dedo | Deslizar')[0]
    tilt = (root / 'Quizzy/Games/ArcadeTilt.swift').read_text()
    code += tilt[tilt.index('/// De grados a sitio'):tilt.index('/// El sensor de un arcade')]
    src = Path(t) / 'Checks.swift'
    src.write_text(code + (Path(__file__).parent / 'main.swift').read_text())
    out = Path(t) / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-O', str(src), '-o', str(out)], env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=60)
