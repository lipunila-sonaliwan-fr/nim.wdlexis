#!/bin/sh
# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# wdlexis+ : compile l'outil wdlexisgen pour tous les hôtes (Linux, macOS, Windows ;
# x64 et arm64) depuis un seul poste, avec Nim et le compilateur C de Zig.
# Résultat : gen/<système>-<arch>/wdlexisgen[.exe], à placer dans la chaîne de génération
# (Contents/Resources/gen d'un paquet macOS, ou gen/ à côté de l'atelier) : une application
# générée avec la chaîne (atelier) peut alors générer à son tour, sur chacun de ces systèmes.
#
#   outils/wdlexisgen_hotes.sh [zig] [cibles…]
#   ex. : outils/wdlexisgen_hotes.sh                          toutes les cibles, Zig trouvé seul
#         outils/wdlexisgen_hotes.sh macos-arm64 windows-x64  seulement ces cibles
#         outils/wdlexisgen_hotes.sh zig/macos-x64/zig        Zig imposé
#
# Zig : le premier utilisable parmi le 1er argument (s'il ne s'agit pas d'une cible), la variable
# WDLEXIS_ZIG, le Zig de la chaîne pour l'hôte (zig/<hôte>/zig, installé par outils/preparer_zig.sh ;
# sur un hôte arm64, à défaut, zig/<système>-x64/zig) et « zig » du PATH.
#
# Chaque cible est recompilée de zéro (ancien binaire supprimé, cache Nim neuf) : gen/ contient
# toujours la version courante de src/wdlexisgen.nim.
#
# wdlexisgen n'utilise que la bibliothèque standard de Nim (pas d'interface) : la
# compilation croisée par « zig cc » suffit. Sur un Mac, les binaires macOS sont signés :
# Developer ID si SIGN_ID est défini, sinon ad hoc. Produits hors d'un Mac, ils sont à
# signer sur un Mac (codesign, ou outils/signer_macos.sh pour un paquet .app).
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
TOUTES="linux-x64 linux-arm64 macos-x64 macos-arm64 windows-x64 windows-arm64"

# hôte courant : système et architecture (noms des cibles)
case "$(uname -m)" in
  x86_64|amd64)  HCPU=x64 ;;
  arm64|aarch64) HCPU=arm64 ;;
  *) HCPU="" ;;
esac
case "$(uname -s)" in
  Darwin) HOS=macos;   HEXE=zig ;;
  Linux)  HOS=linux;   HEXE=zig ;;
  MINGW*|MSYS*|CYGWIN*) HOS=windows; HEXE=zig.exe ;;
  *) HOS=""; HEXE=zig ;;
esac

# 1er argument : Zig, sauf si c'est une cible
ZIG=""
if [ $# -gt 0 ]; then
  case " $TOUTES " in
    *" $1 "*) ;;
    *) ZIG="$1"; shift ;;
  esac
fi
# premier Zig utilisable : argument, WDLEXIS_ZIG, chaîne du projet (zig/<hôte>/), PATH. Un Zig donné mais introuvable (ex. « zig » hors du PATH) n'empêche pas de prendre celui
# de la chaîne.
zig_ok() {                     # fichier exécutable (pas un dossier : « zig » est aussi le dossier
  case "$1" in                 # de la chaîne), ou commande du PATH
    "") return 1 ;;
    */*) [ -f "$1" ] && [ -x "$1" ] ;;
    *) command -v "$1" >/dev/null 2>&1 ;;
  esac
}
DEMANDE="$ZIG"
ZIG=""
for z in "$DEMANDE" "$WDLEXIS_ZIG" \
         "$HERE/zig/$HOS-$HCPU/$HEXE" "$HERE/zig/$HOS-x64/$HEXE" zig; do
  if zig_ok "$z"; then ZIG="$z"; break; fi
done
if [ -z "$ZIG" ]; then
  echo "Zig introuvable${DEMANDE:+ : $DEMANDE}" >&2
  echo "→ attendu : $HERE/zig/$HOS-$HCPU/$HEXE (outils/preparer_zig.sh), ou WDLEXIS_ZIG=/chemin/zig" >&2
  exit 1
fi
[ -n "$DEMANDE" ] && [ "$ZIG" != "$DEMANDE" ] && echo "Zig « $DEMANDE » introuvable : utilisation de $ZIG"
case "$ZIG" in */*) ZIG="$(cd "$(dirname "$ZIG")" && pwd)/$(basename "$ZIG")" ;; esac   # chemin absolu
if [ "$HOS" = macos ] && command -v xattr >/dev/null 2>&1; then          # Zig téléchargé : quarantaine
  xattr -d com.apple.quarantine "$ZIG" 2>/dev/null || true
fi
command -v nim >/dev/null 2>&1 || { echo "nim introuvable dans le PATH" >&2; exit 1; }
[ -f "$HERE/src/wdlexisgen.nim" ] || { echo "src/wdlexisgen.nim introuvable dans $HERE" >&2; exit 1; }

CIBLES="${*:-$TOUTES}"
for c in $CIBLES; do                      # contrôle de toutes les cibles avant de compiler
  case " $TOUTES " in *" $c "*) ;; *) echo "cible inconnue : $c (cibles : $TOUTES)" >&2; exit 1 ;; esac
done

OUT="$HERE/gen"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "Zig : $ZIG ($("$ZIG" version 2>/dev/null || echo "version inconnue"))"
echo "Source : $HERE/src/wdlexisgen.nim"
ok=""; ko=""
for c in $CIBLES; do
  case "$c" in
    linux-x64)     OS=linux;   CPU=amd64; TRIPLE=x86_64-linux-gnu.2.28 ;;
    linux-arm64)   OS=linux;   CPU=arm64; TRIPLE=aarch64-linux-gnu.2.28 ;;
    macos-x64)     OS=macosx;  CPU=amd64; TRIPLE=x86_64-macos.11.0 ;;
    macos-arm64)   OS=macosx;  CPU=arm64; TRIPLE=aarch64-macos.11.0 ;;
    windows-x64)   OS=windows; CPU=amd64; TRIPLE=x86_64-windows-gnu ;;
    windows-arm64) OS=windows; CPU=arm64; TRIPLE=aarch64-windows-gnu ;;
  esac
  W="$TMP/zigcc-$c"
  printf '#!/bin/sh\nexec "%s" cc -target %s "$@"\n' "$ZIG" "$TRIPLE" > "$W"
  chmod +x "$W"
  EXE=wdlexisgen; [ "$OS" = windows ] && EXE=wdlexisgen.exe
  rm -rf "$OUT/$c"
  mkdir -p "$OUT/$c"
  echo "== $c ($TRIPLE)"
  if nim c -d:release --hints:off --os:$OS --cpu:$CPU --cc:clang \
        --clang.exe="$W" --clang.linkerexe="$W" \
        --nimcache:"$TMP/cache-$c" -o:"$OUT/$c/$EXE" "$HERE/src/wdlexisgen.nim"; then
    if [ "$OS" = macosx ] && [ "$HOS" = macos ] && command -v codesign >/dev/null 2>&1; then
      if [ -n "$SIGN_ID" ]; then
        codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$OUT/$c/$EXE"
        echo "   signé : $SIGN_ID"
      else
        codesign --force --sign - "$OUT/$c/$EXE"
        echo "   signé : ad hoc"
      fi
    fi
    command -v file >/dev/null 2>&1 && file "$OUT/$c/$EXE" | cut -d: -f2
    ok="$ok $c"
  else
    rm -rf "$OUT/$c"
    ko="$ko $c"
  fi
done
echo ""
echo "Outils : $OUT"
[ -n "$ok" ] && echo "  produits :$ok"
if [ -n "$ko" ]; then echo "  ÉCHECS :$ko" >&2; exit 1; fi
if [ "$HOS" != macos ] && echo "$ok" | grep -q macos; then
  echo "  macOS : binaires non signés, à signer sur un Mac (codesign --force --sign - gen/macos-*/wdlexisgen)"
fi
