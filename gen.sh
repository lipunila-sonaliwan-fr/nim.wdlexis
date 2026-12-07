#!/bin/sh
# wdlexis+ : reconstruit l'atelier, le runtime, les icônes, le runtime C (rtc/)
# et les outils de génération (wdlexisgen local + gen/<cible>/ pour tous les hôtes).
#   sh gen.sh
# Zig des outils gen/ : WDLEXIS_ZIG, sinon le Zig de la chaîne (macZG/ linZG/), sinon zig du PATH.
# Sur un Mac, SIGN_ID="Developer ID Application: …" signe gen/macos-*/ en Developer ID.
set -e
cd "$(dirname "$0")"
rm -rf rtc
rm -rf gen
nimble atelier
nimble runtime
nimble icones
nimble rtc
nimble generateur
nimble generateurs
# sh outils/app_macos.sh
