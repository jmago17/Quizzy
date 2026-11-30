#!/usr/bin/env python3
"""Kuizzy completo: compila las reglas de lo gratis (`enum FreeTier` de Quizzy/Support/KuizzyPass.swift) para
macOS con un `PuzzleKind` de sustituto y comprueba la alternancia de misterios, la lista del día y la
rotación de arcades. DEVELOPER_DIR por comando."""
import os, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
env = dict(os.environ, DEVELOPER_DIR=os.environ.get('DEVELOPER_DIR', '/Applications/Xcode-beta.app/Contents/Developer'))
env.pop('NR_PASS', None); env.pop('QW_PASS', None)
src_text = (root / 'Quizzy/Support/KuizzyPass.swift').read_text()
tier = src_text[src_text.index('enum FreeTier'):src_text.index('/// Estado de la compra.')]
models = (root / 'Quizzy/Games/PuzzleModels.swift').read_text()
cases = models[models.index('    case quartiles,'):].split('\n', 1)[0]
head = 'import Foundation\nenum PuzzleKind: String, CaseIterable {\n' + cases + '\n}\n'
with tempfile.TemporaryDirectory(prefix='quizzy-freetier-') as t:
    src = Path(t) / 'Checks.swift'
    src.write_text(head + tier + (Path(__file__).parent / 'main.swift').read_text())
    out = Path(t) / 'checks'
    subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', '-Onone', '-module-cache-path',
                    '/tmp/quizzy-freetier-module-cache', str(src), '-o', str(out)], env=env, check=True, timeout=600)
    subprocess.run([str(out)], env=env, check=True, timeout=600)
