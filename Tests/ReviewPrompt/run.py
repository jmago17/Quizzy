#!/usr/bin/env python3
"""Petición de valoración: compila las reglas puras (`enum ReviewRule` de Quizzy/Support/ReviewPrompt.swift)
para macOS y comprueba cuándo se pide. DEVELOPER_DIR por comando."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
text = (root / 'Quizzy/Support/ReviewPrompt.swift').read_text()
rule = text[text.index('enum ReviewRule'):text.index('// Fin de las reglas puras.')]
with tempfile.TemporaryDirectory(prefix='quizzy-review-') as t:
    src = Path(t) / 'Checks.swift'
    src.write_text('import Foundation\n' + rule + (Path(__file__).parent / 'main.swift').read_text())
    out = Path(t) / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-Onone', '-module-cache-path',
                    '/tmp/quizzy-review-module-cache', str(src), '-o', str(out)], env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=600)
