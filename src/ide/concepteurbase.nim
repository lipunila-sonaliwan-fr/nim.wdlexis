# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - atelier : outils écrits en Lexis+ et embarqués (concepteur de bases DuckDB,
#   concepteur RAD)
#
# Chaque outil est un fichier .prg (outils/concepteurbase.prg, outils/concepteurrad.prg :
# les mêmes fichiers que ceux de l'atelier Lexis+) embarqué dans wdlexis+. Il tourne dans
# son propre interpréteur, sur son propre fil, indépendamment du programme exécuté ou
# débogué : sa fenêtre vit dans l'application de l'IDE. Une seule fenêtre par outil ;
# l'ouvrir de nouveau rappelle sa procédure d'entrée dans le même interpréteur.

import std/[os, locks, atomics, strutils]
import ../lexis/[api, fonctions]
import ../paquets/tous
from ../lexis/lexer import SyntaxError

const
  CbSource = staticRead("outils/concepteurbase.prg")
  RadSource = staticRead("outils/concepteurrad.prg")

type
  EmbeddedTool = ref object
    title, source, fileName, entry: string
    lock: Lock
    L: Interp                    # interpréteur de l'outil (nil : fermé)
    busy: Atomic[int]            # appels en cours depuis l'IDE (le fil ne s'arrête pas pendant)
    report: proc (msg: string) {.closure, gcsafe.}

  ToolRequest = object
    tool: EmbeddedTool
    L: Interp
    args: seq[Value]

proc newTool(title, source, fileName, entry: string): EmbeddedTool =
  result = EmbeddedTool(title: title, source: source, fileName: fileName, entry: entry)
  initLock(result.lock)

var cbTool = newTool("concepteur de bases", CbSource, "concepteurbase.prg", "CB_OUVRIR")
var radTool = newTool("concepteur RAD", RadSource, "concepteurrad.prg", "CR_OUVRIR")

proc report(t: EmbeddedTool, msg: string) =
  {.cast(gcsafe).}:
    if not t.report.isNil:
      try: t.report(msg)
      except Exception: discard

proc callEntry(r: ToolRequest) =
  ## Procédure d'entrée de l'outil, dans son interpréteur.
  let L = r.L
  L.enter()
  try:
    curCtx = Ctx()
    discard L.callName(r.tool.entry, r.args)
  except LexisStop: discard
  except LexisError as e: r.tool.report(e.msg)
  except CatchableError as e: r.tool.report(e.msg)
  finally:
    L.leave()

proc toolRun(r: ToolRequest) {.thread.} =
  {.cast(gcsafe).}:
    let L = r.L
    let t = r.tool
    L.enter()
    try:
      curCtx = Ctx()
      discard L.load(t.source, t.fileName)
    except SyntaxError as e:
      t.report(t.title & " : " & e.msg)
    except CatchableError as e:
      t.report(t.title & " : " & e.msg)
    L.leave()
    callEntry(r)
    # tant qu'une fenêtre est ouverte (ou qu'un appel de l'IDE est en cours)
    while true:
      L.enter()
      L.blocking:
        while (L.openWindows() > 0 or t.busy.load() > 0) and not L.stopRequested(): sleep(40)
      L.leave()
      var again = false
      withLock t.lock:
        if (L.openWindows() > 0 or t.busy.load() > 0) and not L.stopRequested(): again = true
        else: t.L = nil
      if not again: break
    L.enter()
    try: L.closeAllWindows()
    except Exception: discard
    try: L.shutdown()
    except Exception: discard
    L.leave()

proc openTool(t: EmbeddedTool, folder: string, args: seq[Value],
              onReport: proc (msg: string) {.closure, gcsafe.}) =
  ## Revient tout de suite si l'outil n'était pas ouvert ; sinon, le temps de son
  ## éventuelle boîte de dialogue.
  {.cast(gcsafe).}:
    t.report = onReport
    var L: Interp
    var fresh = false
    withLock t.lock:
      if t.L.isNil:
        L = newInterp()
        L.hosted = true
        L.scriptPath = (if folder.len > 0: folder else: getTempDir()) / t.fileName
        L.searchDirs = @[L.scriptPath.parentDir]
        openGlobals(L)
        # sortie : seuls les signaux « §… » (§rafraichir : fichiers du projet créés) vont à l'IDE
        L.output = proc (s: string) =
          if s.startsWith("§"): t.report(s.strip)
        L.errput = proc (s: string) = t.report(s)
        L.onError = proc (msg: string) = t.report(msg)
        t.L = L
        fresh = true
      else:
        L = t.L
        t.busy.atomicInc()
    let r = ToolRequest(tool: t, L: L, args: args)
    if fresh:
      # un fil par ouverture de l'outil (l'ancien a pu ne pas tout à fait finir)
      let th = createShared(Thread[ToolRequest])
      createThread(th[], toolRun, r)
    else:
      try: callEntry(r)
      finally: t.busy.atomicDec()

proc openDbDesigner*(path: string, create, dark: bool, folder: string,
                     onReport: proc (msg: string) {.closure, gcsafe.}) =
  ## Concepteur de bases : CB_OUVRIR(chemin, nouveau, sombre, dossier) ; path "" : boîte
  ## de dialogue ; create : nouvelle base.
  openTool(cbTool, folder, @[strV(path), boolV(create), boolV(dark), strV(folder)], onReport)

proc openRadDesigner*(path: string, dark: bool, folder: string,
                      onReport: proc (msg: string) {.closure, gcsafe.}) =
  ## Concepteur RAD : CR_OUVRIR(chemin, sombre, dossier) ; path "" : boîte de dialogue.
  openTool(radTool, folder, @[strV(path), boolV(dark), strV(folder)], onReport)

proc dbDesignerOpen*(): bool =
  {.cast(gcsafe).}:
    withLock cbTool.lock: result = not cbTool.L.isNil
