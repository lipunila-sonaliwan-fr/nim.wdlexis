## Mesure : interprétation par l'arbre / fermetures compilées (tests/bench/calculs.prg).
##   nim c -r -d:release tests/t_bench.nim [programme.prg]
## Chaque cas est exécuté dans les deux modes ; un écart de résultat est signalé.
import std/[os, times, strutils, monotimes]
import ../src/lexis/[api]
import ../src/paquets/tous_sans_interface

proc mesure(L: Interp, nom: string, n: int64): (float, string) =
  let t0 = getMonoTime()
  let r = L.callName(nom, @[intV(n)])
  ((getMonoTime() - t0).inMicroseconds.float / 1000.0, display(first(r)))

let prg = if paramCount() >= 1: paramStr(1) else: currentSourcePath.parentDir / "bench" / "calculs.prg"
let L = newFullInterp()
L.scriptPath = prg
L.enter()
curCtx = Ctx()
discard L.loadProgram(prg)
let cas = [("FIB", 25'i64), ("FIBT", 25'i64), ("BOUCLE", 2_000_000'i64), ("BOUCLET", 2_000_000'i64),
           ("FLOT", 2_000_000'i64), ("FLOTT", 2_000_000'i64), ("TABLES", 300_000'i64), ("CHAINES", 500_000'i64), ("POUR", 3_000_000'i64), ("POURT", 3_000_000'i64)]
echo "cas        arbre(ms)  fermetures(ms)  gain"
for (nom, n) in cas:
  L.arbre = true
  discard L.mesure(nom, n div 10)
  let (ta, ra) = L.mesure(nom, n)
  L.arbre = false
  discard L.mesure(nom, n div 10)
  let (tf, rf) = L.mesure(nom, n)
  echo nom.alignLeft(10), ($ta.formatFloat(ffDecimal, 1)).align(10), ($tf.formatFloat(ffDecimal, 1)).align(16),
       ("x" & (ta / tf).formatFloat(ffDecimal, 2)).align(7), (if ra == rf: "" else: "  ÉCART " & ra & " / " & rf)
