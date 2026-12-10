# appel.nim : utiliser la bibliothèque Lexis+ « geometrie » depuis Nim.
#   nim c -r appel.nim
import std/json

const lib = when defined(windows): "geometrie.dll"
            elif defined(macosx): "libgeometrie.dylib"
            else: "./libgeometrie.so"

proc wdlexis_appeler(procedure, args: cstring): cstring {.importc, dynlib: lib, cdecl.}
proc wdlexis_liberer(r: cstring) {.importc, dynlib: lib, cdecl.}
proc wdlexis_derniere_erreur(): cstring {.importc, dynlib: lib, cdecl.}
proc wdlexis_terminer() {.importc, dynlib: lib, cdecl.}

proc appeler(procedure: string, args: JsonNode): JsonNode =
  let r = wdlexis_appeler(procedure, $args)
  if r.isNil: raise newException(ValueError, $wdlexis_derniere_erreur())
  result = parseJson($r)
  wdlexis_liberer(r)

echo appeler("surface", %*[3, 4.5])                 # 13.5
echo appeler("cercle", %*[2])["SURFACE"].getFloat   # 12.566...
echo appeler("saluer", %*["Ada"]).getStr
echo appeler("total", %*[[1, 2, 3.5]])
try: discard appeler("saluer", %*[42])
except ValueError as e: echo "erreur : ", e.msg
wdlexis_terminer()
