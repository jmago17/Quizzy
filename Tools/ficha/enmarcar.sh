#!/bin/bash
# Pone el marco real del dispositivo a las capturas en bruto con `frames` (~/.local/bin/frames) y las compone.
# Uso: enmarcar.sh <dir_trabajo> <python_con_pillow>
#   <dir_trabajo>/shots/{es,en}/*.png   capturas de iPhone 18 Pro (1206×2622)  → marco «iPhone 18 Pro», plata
#   <dir_trabajo>/pad/{es,en}/*.png     capturas de iPad Pro 13" (2064×2752)   → marco «iPad Pro 2024 13»
#   <dir_trabajo>/raw/APP_WATCH_ULTRA   capturas del reloj (422×514)           → «Watch Ultra 3», correa Alpine negra
# Salida: <dir_trabajo>/out2/{iphone,ipad}-{es,en}/NN-juego.jpg, listas para `asc screenshots upload`.
# Ojo: `frames frame -o` SOBRESCRIBE si dos entradas se llaman igual; por eso cada tanda va a su carpeta.
set -euo pipefail
S=$1; PY=${2:-python3}; HERE=$(cd "$(dirname "$0")" && pwd)
ORDER=murdoku,hub,wordle,anygram,decoder,arrows,crossword,planes,watch
rm -rf "$S/framed" "$S/out2"; mkdir -p "$S/framed/watch"
frames frame -o "$S/framed/watch" "$S/raw/APP_WATCH_ULTRA" > /dev/null
for l in es en; do
  mkdir -p "$S/framed/iphone-$l" "$S/framed/ipad-$l"
  frames frame -o "$S/framed/iphone-$l" -c Silver "$S/shots/$l" > /dev/null
  frames frame -o "$S/framed/ipad-$l" "$S/pad/$l" > /dev/null
  for k in iphone ipad; do "$PY" "$HERE/compose.py" $k $l "$S/framed/$k-$l" "$S/framed/watch" "$S/out2/$k-$l" $ORDER; done
done
