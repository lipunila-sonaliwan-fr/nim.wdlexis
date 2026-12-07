#!/bin/sh
# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# wdlexis+ : installe Zig 0.17.0 (officiel, ziglang.org) pour un ou plusieurs hôtes dans
# zig/<système>-<arch>/zig[.exe], avec une bibliothèque zig/lib commune à tous les hôtes
# (allégée par outils/elaguer_zig.sh) et contrôle SHA-256.
#
#   outils/preparer_zig.sh                         hôte courant
#   outils/preparer_zig.sh linux-arm64 macos-x64   hôtes : linux-x64 linux-arm64 macos-x64
#                                                  macos-arm64 windows-x64 windows-arm64
#   outils/preparer_zig.sh toutes                  les six
#
# Les anciens noms (x86_64-linux, aarch64-macos…) sont acceptés.
# Nécessite curl (ou wget), tar, et unzip pour les hôtes Windows.
set -e
VERSION=0.17.0
HERE="$(cd "$(dirname "$0")/.." && pwd)"
TOUTES="linux-x64 linux-arm64 macos-x64 macos-arm64 windows-x64 windows-arm64"

if [ $# -eq 0 ]; then
  case "$(uname -m)" in
    x86_64|amd64) a=x64 ;;
    arm64|aarch64) a=arm64 ;;
    *) echo "architecture non prise en charge : $(uname -m)" >&2; exit 1 ;;
  esac
  case "$(uname -s)" in
    Darwin) set -- macos-$a ;;
    Linux) set -- linux-$a ;;
    MINGW*|MSYS*|CYGWIN*) set -- windows-$a ;;
    *) echo "système non pris en charge : $(uname -s)" >&2; exit 1 ;;
  esac
fi
[ "$1" = toutes ] && set -- $TOUTES

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$HERE/zig"
for cible in "$@"; do
  case "$cible" in                                # anciens noms
    x86_64-linux) cible=linux-x64 ;;    aarch64-linux) cible=linux-arm64 ;;
    x86_64-macos) cible=macos-x64 ;;    aarch64-macos) cible=macos-arm64 ;;
    x86_64-windows) cible=windows-x64 ;; aarch64-windows) cible=windows-arm64 ;;
  esac
  case "$cible" in
    linux-x64)     host=x86_64-linux;    sum=1cbe9df9f27e6b78d14ccbca43b6703a404ef79ef1c463de901d7f088d4e2026; ext=tar.xz ;;
    linux-arm64)   host=aarch64-linux;   sum=9e8d11661d4ae3bd57702a3832781e23ad151dde5798e16a5ccd503f65234ff8; ext=tar.xz ;;
    macos-x64)     host=x86_64-macos;    sum=4f9a1c5269aa17ebda5e6d3c2b89d6cbf36f7d2b22a0306e9ab98f25f95529c6; ext=tar.xz ;;
    macos-arm64)   host=aarch64-macos;   sum=b607e9b9234790a008116ae5bdb71c6243b84b9fb42a53a9e70fde41c06c536a; ext=tar.xz ;;
    windows-x64)   host=x86_64-windows;  sum=b5663f69581dcf391293fbf16c06cb80d81d806545ce618b4d0bab7f0eb8c428; ext=zip ;;
    windows-arm64) host=aarch64-windows; sum=0a59d91fa1cb40cf068e9b0954434ce973500c7a2ea749f1e01af62cdab52d26; ext=zip ;;
    *) echo "hôte inconnu : $cible (hôtes : $TOUTES)" >&2; exit 1 ;;
  esac
  name=zig-$host-$VERSION
  url=https://ziglang.org/download/$VERSION/$name.$ext
  echo "== $cible"
  echo "Téléchargement : $url"
  if command -v curl >/dev/null 2>&1; then curl -fL -o "$tmp/$name.$ext" "$url"
  else wget -O "$tmp/$name.$ext" "$url"; fi
  if command -v sha256sum >/dev/null 2>&1; then got=$(sha256sum "$tmp/$name.$ext" | cut -d' ' -f1)
  else got=$(shasum -a 256 "$tmp/$name.$ext" | cut -d' ' -f1); fi
  [ "$got" = "$sum" ] || { echo "empreinte SHA-256 incorrecte : $got" >&2; exit 1; }
  echo "Empreinte SHA-256 vérifiée."
  (cd "$tmp" && if [ "$ext" = zip ]; then unzip -q "$name.zip"; else tar xf "$name.tar.xz"; fi)
  exe=zig; [ "$ext" = zip ] && exe=zig.exe
  rm -rf "$HERE/zig/$cible"
  mkdir -p "$HERE/zig/$cible"
  cp "$tmp/$name/$exe" "$HERE/zig/$cible/$exe"
  chmod +x "$HERE/zig/$cible/$exe"
  cp "$tmp/$name/LICENSE" "$HERE/zig/LICENSE"
  if [ ! -f "$HERE/zig/lib/std/std.zig" ]; then        # bibliothèque identique pour tous les hôtes
    rm -rf "$HERE/zig/lib"
    cp -R "$tmp/$name/lib" "$HERE/zig/lib"
    sh "$HERE/outils/elaguer_zig.sh" "$HERE/zig/lib"
  fi
  rm -rf "$tmp/$name" "$tmp/$name.$ext"
  echo "Zig $VERSION installé : zig/$cible/$exe"
done
[ "$(uname -s)" = Darwin ] && xattr -dr com.apple.quarantine "$HERE/zig" 2>/dev/null || true
for d in linZG macZG winZG; do
  [ -d "$HERE/$d" ] && echo "ancien dossier $d/ inutilisé : il peut être supprimé"
done
exit 0
