#!/bin/bash
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
S=${FICHA_OUT:-/tmp/kuizzy-ficha}; mkdir -p $S; D=~/Developer/Quizzy-20261114; BID=com.maromeapps.quizzies
exec > $S/cap2.log 2>&1
PHONE=E3699AA5-87BA-44FF-9E18-650E64E5532F
PAD=$(xcrun simctl create "Kuizzy-ficha-ipad-tmp" "$1" com.apple.CoreSimulator.SimRuntime.iOS-27-3); echo "PAD=$PAD"; echo $PAD > $S/pad.uuid
trap 'for U in $PHONE $PAD; do xcrun simctl shutdown $U 2>/dev/null; done; xcrun simctl delete $PAD; echo "pad borrado rc=$?"; echo DONE' EXIT
prep() { U=$1
  xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null
  xcrun simctl install $U $D/dd/Build/Products/Debug-iphonesimulator/Quizzy.app; echo "install rc=$?"
  xcrun simctl status_bar $U override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
  xcrun simctl ui $U appearance dark
  for k in anygram murdoku murdle decoder wordle arrows crossword minicross wordsearch maze hashtag quartiles; do for key in "nr.seenRules.$k" "nr.seenRules.en.$k" "pz.rules.seen.$k"; do xcrun simctl spawn $U defaults write $BID "$key" -bool true; done; done
}
shot() { local dir=$1 name=$2 wait=$3; shift 3
  xcrun simctl terminate $U $BID 2>/dev/null
  env SIMCTL_CHILD_NR_PASS=1 "$@" xcrun simctl launch $U $BID >/dev/null; sleep $wait
  mkdir -p $S/$dir; xcrun simctl io $U screenshot $S/$dir/$name.png 2>/dev/null; echo "$dir $name rc=$?"
}
words() { if [ $1 = es ]; then G=CARTA,TINTE; T=TOR; else G=CRANE,MOIST; T=SHO; fi; }
prep $PHONE
for lang in es en; do xcrun simctl spawn $U defaults write $BID appLanguage $lang; words $lang
  shot shots/$lang wordle 30 SIMCTL_CHILD_NR_GAME=wordle SIMCTL_CHILD_NR_WORDLE_FIXTURE=1 SIMCTL_CHILD_NR_WORDLE_GUESSES=$G SIMCTL_CHILD_NR_WORDLE_TYPE=$T
done
xcrun simctl status_bar $PHONE clear; xcrun simctl shutdown $PHONE
prep $PAD
for lang in es en; do xcrun simctl spawn $U defaults write $BID appLanguage $lang; words $lang
  shot pad/$lang hub 45
  shot pad/$lang murdoku 25 SIMCTL_CHILD_NR_GAME=murdoku SIMCTL_CHILD_NR_MURDOKU_DEMO=marks
  shot pad/$lang wordle 16 SIMCTL_CHILD_NR_GAME=wordle SIMCTL_CHILD_NR_WORDLE_FIXTURE=1 SIMCTL_CHILD_NR_WORDLE_GUESSES=$G SIMCTL_CHILD_NR_WORDLE_TYPE=$T
  shot pad/$lang anygram 16 SIMCTL_CHILD_NR_GAME=anygram SIMCTL_CHILD_NR_ANYFOUND=6
  shot pad/$lang decoder 16 SIMCTL_CHILD_NR_GAME=decoder SIMCTL_CHILD_NR_DECODER_FIXTURE=mid
  shot pad/$lang arrows 14 SIMCTL_CHILD_NR_GAME=arrows SIMCTL_CHILD_NR_ARROWS_LEVEL=4
  if [ $lang = es ]; then shot pad/$lang minicross 14 SIMCTL_CHILD_NR_CROSS_BIG=1; else shot pad/$lang minicross 14 SIMCTL_CHILD_NR_GAME=minicross; fi
  shot pad/$lang planes 11 SIMCTL_CHILD_NR_GAME=planes SIMCTL_CHILD_NR_DEMO=1
done
