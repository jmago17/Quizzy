#!/bin/bash
# Capturas de la ficha en el iPhone 18 Pro (es y en). Uso: cap.sh
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
S=${FICHA_OUT:-/tmp/kuizzy-ficha}; mkdir -p $S; D=~/Developer/Quizzy-20261114
U=E3699AA5-87BA-44FF-9E18-650E64E5532F; BID=com.maromeapps.quizzies
exec > $S/cap.log 2>&1
trap 'xcrun simctl terminate $U $BID 2>/dev/null; xcrun simctl status_bar $U clear; xcrun simctl shutdown $U; echo DONE' EXIT
xcrun simctl boot $U; xcrun simctl bootstatus $U -b
xcrun simctl uninstall $U $BID 2>/dev/null
xcrun simctl install $U ${APP:-$D/dd/Build/Products/Debug-iphonesimulator/Quizzy.app}; echo "install rc=$?"
xcrun simctl status_bar $U override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl ui $U appearance dark
for k in anygram murdoku murdle decoder wordle arrows crossword minicross wordsearch maze fleet sudoku quartiles; do for key in "nr.seenRules.$k" "nr.seenRules.en.$k" "pz.rules.seen.$k"; do xcrun simctl spawn $U defaults write $BID "$key" -bool true; done; done
# Ojo: NR_GAME abre el juego cuando están todos los diarios generados. Con el .app Debug normal tarda más que estas esperas y
# sale la portada: compilar con SWIFT_OPTIMIZATION_LEVEL=-O y pasarlo en APP=.
shot() { # idioma nombre espera VAR=valor...
  local lang=$1 name=$2 wait=$3; shift 3
  xcrun simctl terminate $U $BID 2>/dev/null
  env SIMCTL_CHILD_NR_PASS=1 "$@" xcrun simctl launch $U $BID >/dev/null; sleep $wait
  mkdir -p $S/shots/$lang; xcrun simctl io $U screenshot $S/shots/$lang/$name.png 2>/dev/null; echo "$lang $name rc=$?"
}
for lang in es en; do
  xcrun simctl spawn $U defaults write $BID appLanguage $lang
  shot $lang hub 40
  shot $lang hub2 12
  shot $lang murdoku 25 SIMCTL_CHILD_NR_GAME=murdoku SIMCTL_CHILD_NR_MURDOKU_DEMO=marks
  T=PLA   # los juegos son siempre en español (2026-12-20), también con la interfaz en inglés
  shot $lang wordle 14 SIMCTL_CHILD_NR_GAME=wordle SIMCTL_CHILD_NR_WORDLE_FIXTURE=1 SIMCTL_CHILD_NR_WORDLE_TYPE=$T
  shot $lang anygram 16 SIMCTL_CHILD_NR_GAME=anygram SIMCTL_CHILD_NR_ANYFOUND=6
  shot $lang decoder 16 SIMCTL_CHILD_NR_GAME=decoder SIMCTL_CHILD_NR_DECODER_FIXTURE=mid
  shot $lang arrows 14 SIMCTL_CHILD_NR_GAME=arrows SIMCTL_CHILD_NR_ARROWS_LEVEL=4
  # Crucigrama: en español, el grande de los domingos (NR_CROSS_BIG); en inglés no hay grande, el mini del día.
  shot $lang minicross 14 SIMCTL_CHILD_NR_GAME=minicross   # 9×9 todos los días desde el 2026-12-20
  shot $lang planes 11 SIMCTL_CHILD_NR_GAME=planes SIMCTL_CHILD_NR_DEMO=1
  shot $lang paywall 12 SIMCTL_CHILD_NR_PAYWALL=1 SIMCTL_CHILD_NR_PASS=0
done
