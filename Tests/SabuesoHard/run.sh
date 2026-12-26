#!/bin/bash
# Sabueso Medio y Difícil (con objetos): compila los modelos de producción (sin simulador) y comprueba cada caso por fuerza bruta.
# Uso: Tests/SabuesoHard/run.sh [casos]   (por defecto 600; reparte entre 4 procesos)
set -euo pipefail
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode-beta.app/Contents/Developer}
N=${1:-600}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 - "$W" <<'P'
import sys
from pathlib import Path
R = Path('Quizzy')
def block(t, s):
    a = t.index(s); i = t.index('{', a) + 1; d = 1
    while d: d += (t[i] == '{') - (t[i] == '}'); i += 1
    return t[a:i]
def bare(t): return t.split('\n', 1)[1].rstrip().removesuffix('#endif')
m = (R/'Games/MurdokuGame.swift').read_text()
Path(sys.argv[1], 'main.swift').write_text('\n'.join([
    (R/'Support/AppLanguage.swift').read_text(),
    block((R/'Games/PuzzleModels.swift').read_text(), 'struct GridCell'),
    block((R/'Games/PuzzleGenerator.swift').read_text(), 'struct SeededGenerator'),
    block(m, 'struct MurdokuSetting'), block(m, 'struct MurdokuPuzzle'),
    bare((R/'Games/MurdokuHard.swift').read_text()), bare((R/'Games/MurdokuCast.swift').read_text()),
    bare((R/'Games/MurdokuItems.swift').read_text()),
    block((R/'Games/MurdokuTable.swift').read_text(), 'struct MurdokuCarryNotes'),
    Path('Tests/SabuesoHard/checks.swift').read_text()]))
P
xcrun swiftc -O -swift-version 5 "$W/main.swift" -o "$W/t"
pids=(); for k in 0 1 2 3; do "$W/t" $((k * N / 4)) $(((k + 1) * N / 4)) & pids+=($!); done
for p in "${pids[@]}"; do wait "$p"; done
echo "PASS SabuesoHard: $N casos de cada nivel"
