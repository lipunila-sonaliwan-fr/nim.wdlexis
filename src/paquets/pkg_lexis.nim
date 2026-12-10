# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet lexis : le langage vu depuis Lexis+ (outils d'atelier)
#
#   pbs = lexis.verifier(source, {nom = "principal.prg", projet = dossier})
#   pour chaque p dans pbs : ? p.ligne, p.genre, p.message
#
#   x = lexis.executer("principal.prg", {sursortie = @SORTIE, surfin = @FIN})
#   x:envoyer("réponse")          && pour saisir() / es.lire() du programme
#   x:arreter()
#
# lexis.executer lance le programme dans un interpréteur neuf, sur son propre fil :
# l'appelant reste libre (fenêtres réactives). Sa sortie, ses demandes de saisie
# et sa fin sont transmises par un fil « répartiteur » qui appelle les procédures
# sursortie(texte), surdemande(invite) et surfin(ev) sous le verrou de
# l'interpréteur appelant, comme les gestionnaires de l'interface ; sans
# sursortie, la sortie s'accumule et se lit avec x:lire().
#
# Les fenêtres créées par le programme exécuté vivent dans la même application.
#
# Débogage : lexis.executer(chemin, {deboguer = vrai, pasapas = vrai,
# pointsarret = {{source = chemin, lignes = {12, 30}}}, surpause = @PAUSE}).
# À chaque pause, surpause(ev) reçoit {source, ligne, pile, globales} : pile[1] est
# le cadre courant {nom, source, ligne, variables}, chaque variable {nom, valeur,
# genre, portee}. Le programme attend alors x:continuer(), x:pas(), x:passer() ou
# x:sortir() ; x:pause() l'interrompt à la prochaine instruction.

import std/[locks, strutils, os, sets, algorithm, tables]
from std/unicode import runeLen
import ../lexis/[api, zones]
from ../lexis/lexer import SyntaxError
from ../lexis/parser import Program, parseChunk
import ../ide/[lexislang, lexislint, langdocs, langservice, formateur, inspecteur]
from ../ide/lexisanalyse import OccKind
import ../lexis/profiler
import pkg_profileur          # reportV : rapport du profileur en table Lexis+
from pkg_systeme import LexisExit
import pkg_interface    # openWindows, closeAllWindows : fenêtres du programme exécuté.

type
  EvKind = enum ekOut, ekAsk, ekEnd, ekPause, ekProfile

  VarData = object
    name, value, kind, scope: string
    expandable: bool               # table : contenu consultable (x:table)

  FrameData = object
    name, source: string
    line: int                      # 1-based.
    vars: seq[VarData]

  PauseData = object
    source: string
    line: int
    frames: seq[FrameData]         # [0] = cadre courant.
    globals: seq[VarData]

  ExecEvent = object
    kind: EvKind
    text: string
    ok: bool
    source: string
    line: int
    pause: PauseData
    profile: Profiler

  LExec* = ref object of LUser
    path: string
    args: seq[string]
    owner: Interp                  # interpréteur appelant (l'atelier).
    child: Interp                  # interpréteur du programme exécuté.
    lock: Lock
    cond: Cond                     # nouvel événement, nouvelle saisie ou arrêt.
    events: seq[ExecEvent]
    inputs: seq[string]
    pending: string                # sortie non lue (sans sursortie).
    running, waiting, stopping, ended: bool
    ownerClosed: bool              # l'appelant s'est terminé : plus aucun appel vers lui.
    endEv: ExecEvent
    hOut, hAsk, hEnd, hPause, hProfile: Value
    debug, stepFirst, paused, profile: bool
    breakpoints: seq[(string, seq[int])]    # posés avant le lancement.
    dbg: Debugger
    pauseCtx: Ctx                  # pile arrêtée (débogueur en pause) : modification des variables.
    runner, dispatcher: ptr Thread[LExec]   # détachés : se terminent avec le programme.

var execMethods {.threadvar.}: LTable

#
# Analyse
#

proc lintOpts(o: LTable): LintOptions =
  LintOptions(flagGlobals: optField(o, "globales", true), unknownCalls: optField(o, "appelsinconnus", true),
              skipCollisions: not optField(o, "collisions", true), skipTypes: not optField(o, "types", true),
              skipTypeHints: not optField(o, "suggestions", true))

proc sevName(s: Severity): string =
  case s
  of sevError: "erreur"
  of sevWarning: "avertissement"
  of sevInfo: "info"

proc verify(source, name, project: string, opts: LintOptions): seq[Value] =
  let lines = source.replace("\r\n", "\n").split('\n')
  let (toks, _) = lexAll(lines)
  let (_, local) = collectSymbols(lines, toks)
  var known = local
  var idx = initProjectIndex()
  if project.len > 0:
    idx = indexProject(project)
    known = idx.knownNamesFor(local)
  let full = if project.len > 0 and not name.isAbsolute: project / name else: name
  for d in lint(lines, toks, known, opts, full, idx):
    # colonnes en caractères (1-based) pour Lexis+.
    let l = if d.line < lines.len: lines[d.line] else: ""
    let col = l[0 ..< min(d.col, l.len)].runeLen + 1
    result.add record({"ligne": intV(d.line + 1), "colonne": intV(col), "longueur": intV(d.len),
                       "genre": strV(sevName(d.sev)), "message": strV(d.msg)})

proc byteColOf(line: string, charCol: int): int =
  # colonne en caractères (1-based) -> octets (0-based)
  var n = 1
  var i = 0
  while i < line.len and n < charCol:
    let c = ord(line[i])
    i += (if c < 0x80: 1 elif c < 0xE0: 2 elif c < 0xF0: 3 else: 4)
    inc n
  min(i, line.len)

proc servicePos(L: Interp, a: seq[Value], fname: string): (Workspace, string, int, int) =
  # lexis.definition / usages / infobulle (source, ligne, colonne, [{nom=, projet=}])
  let src = L.checkStr(a, 1, fname)
  let line = int(L.checkInt(a, 2, fname)) - 1
  let col = int(L.checkInt(a, 3, fname))
  let o = if arg(a, 4).kind == vkTable: a[3].t else: nil
  let project = optField(o, "projet", "")
  let name = optField(o, "nom", "document.prg")
  let path = if name.isAbsolute or project.len == 0: name else: project / name
  let ws = newWorkspace(project)
  ws.setText(path, src)
  let lines = src.replace("\r\n", "\n").split('\n')
  let lt = if line >= 0 and line < lines.len: lines[line] else: ""
  (ws, norm(path), line, byteColOf(lt, col))

proc locV(ws: Workspace, r: RefLoc): Value =
  let lines = ws.textOf(r.file).split('\n')
  let lt = if r.line < lines.len: lines[r.line] else: ""
  let col = lt[0 ..< min(r.col, lt.len)].runeLen + 1
  record({"chemin": strV(r.file), "ligne": intV(r.line + 1), "colonne": intV(col), "longueur": intV(r.len),
          "genre": strV(if r.decl: "déclaration" else: $r.kind), "declaration": boolV(r.decl),
          "code": strV(lt.strip)})

proc structureOf(source: string): seq[Value] =
  let lines = source.replace("\r\n", "\n").split('\n')
  let (toks, _) = lexAll(lines)
  let (syms, _) = collectSymbols(lines, toks)
  for s in syms:
    result.add record({"nom": strV(s.display), "genre": strV($s.kind),
                       "ligne": intV(s.line + 1), "colonne": intV(s.col + 1)})

proc listV(items: seq[Value]): Value =
  let t = newLTable(items.len)
  for v in items: t.arr.add v
  tableV(t)

#
# Exécution
#

proc push(x: LExec, e: ExecEvent) =
  withLock x.lock:
    if e.kind == ekOut and x.events.len > 0 and x.events[^1].kind == ekOut:
      x.events[^1].text.add e.text      # regroupe les sorties rapprochées.
    else:
      x.events.add e
    broadcast(x.cond)

proc locate(msg: string): (string, int) =
  # « source.prg:ligne: message » -> (source, ligne)
  let i = msg.toLowerAscii.find(".prg:")
  if i < 0: return ("", 0)
  var k = i + 5
  var n = 0
  while k < msg.len and msg[k] in Digits:
    n = n * 10 + (ord(msg[k]) - ord('0'))
    inc k
  (msg[0 ..< i + 4], n)

#
# Instantané des variables (comme ide/session.nim, en données Nim : il est pris
# sur le fil du programme et converti en tables Lexis+ par le répartiteur).
#

proc short(L: Interp, v: Value, depth = 0): string =
  case v.kind
  of vkStr:
    var s = v.s
    if s.len > 80: s = s[0 ..< 80] & "…"
    "\"" & s.replace("\n", "\\n") & "\""
  of vkTable:
    if depth > 0: return "{…}"
    var parts: seq[string]
    var n = 0
    for k, x in v.t.pairs:
      inc n
      if parts.len < 8:
        let ks = if k.kind == vkStr: k.s else: "[" & rawToString(k) & "]"
        parts.add ks & "=" & L.short(x, depth + 1)
    "{" & parts.join(", ") & (if n > 8: ", … (" & $n & ")" else: "") & "}"
  of vkFunc:
    if v.f.native: "fonction intégrée " & v.f.name else: "@" & v.f.name
  of vkUser: rawToString(v)
  else: display(v)

proc kindOf(v: Value): string =
  case v.kind
  of vkInt: "entier"
  of vkNum: "décimal"
  else: typeName(v)

proc frameVars(L: Interp, f: Frame): seq[VarData] =
  if f.proto.isNil: return
  for i, c in f.slots:
    if not c.isNil and i < f.proto.slotNames.len:
      result.add VarData(name: f.proto.slotNames[i], value: L.short(c.v), kind: kindOf(c.v),
                         scope: (if i < f.proto.nparams: "paramètre" else: "locale"),
                         expandable: c.v.kind == vkTable)

proc snapshot(L: Interp, c: Ctx, builtin: HashSet[string]): PauseData =
  for i in countdown(c.frames.high, 0):
    let f = c.frames[i]
    if f.proto.isNil: continue
    result.frames.add FrameData(name: (if f.fnName.len > 0: f.fnName else: f.proto.name),
                                source: f.proto.source, line: f.line, vars: L.frameVars(f))
  if result.frames.len > 0:
    result.source = result.frames[0].source
    result.line = result.frames[0].line
  for k, v in L.globals.pairs:
    if k.kind == vkStr and k.s notin builtin:
      result.globals.add VarData(name: k.s.toLowerAscii, value: L.short(v), kind: kindOf(v), scope: "globale",
                                 expandable: v.kind == vkTable)
  let z = L.currentZoneInfo()
  if z.len > 0:
    result.globals.add VarData(name: "zone", value: z, kind: "zone", scope: "base")
  result.globals.sort(proc (a, b: VarData): int = cmp(a.name, b.name))

proc varsV(vs: seq[VarData]): Value =
  let t = newLTable(vs.len)
  for v in vs:
    t.arr.add record({"nom": strV(v.name), "valeur": strV(v.value), "genre": strV(v.kind),
                      "portee": strV(v.scope), "table": boolV(v.expandable)})
  tableV(t)

proc pauseV(p: PauseData): Value =
  let pile = newLTable(p.frames.len)
  for f in p.frames:
    pile.arr.add record({"nom": strV(f.name), "source": strV(f.source), "ligne": intV(f.line),
                         "variables": varsV(f.vars)})
  record({"source": strV(p.source), "ligne": intV(p.line), "pile": tableV(pile),
          "globales": varsV(p.globals)})

proc normSource(p: string): string =
  if p.len == 0: "" else: absolutePath(p).normalizedPath

proc runChild(x: LExec) {.thread.} =
  {.cast(gcsafe).}:
    let L = newInterp()
    L.hosted = true
    L.scriptPath = x.path
    L.args = x.args
    L.searchDirs = @[x.path.parentDir]
    openGlobals(L)
    var builtin = initHashSet[string]()
    for k, _ in L.globals.pairs:
      if k.kind == vkStr: builtin.incl k.s
    if x.debug:
      let d = newDebugger()
      d.active = true
      d.mode = if x.stepFirst: smInto else: smRun
      for (src, lines) in x.breakpoints: d.setBreakpoints(src, lines)
      d.onPause = proc (L: Interp, c: Ctx) =
        withLock x.lock:
          x.paused = true
          x.pauseCtx = c
        x.push(ExecEvent(kind: ekPause, pause: snapshot(L, c, builtin)))
      L.dbg = d
      withLock x.lock: x.dbg = d
    L.output = proc (s: string) = x.push(ExecEvent(kind: ekOut, text: s))
    L.errput = L.output
    L.onError = proc (msg: string) = x.push(ExecEvent(kind: ekOut, text: "\n[erreur] " & msg & "\n"))
    L.input = proc (prompt: string): (bool, string) =
      if prompt.len > 0: x.push(ExecEvent(kind: ekOut, text: prompt))
      x.push(ExecEvent(kind: ekAsk, text: prompt))
      L.blocking:
        withLock x.lock:
          x.waiting = true
          while x.inputs.len == 0 and not x.stopping: wait(x.cond, x.lock)
          x.waiting = false
          if x.inputs.len > 0:
            result = (true, x.inputs[0])
            x.inputs.delete(0)
          else: result = (false, "")
    withLock x.lock: x.child = L
    var ev = ExecEvent(kind: ekEnd, ok: true)
    L.enter()
    curCtx = Ctx()
    if x.profile: discard L.startProfiler()
    try:
      var vargs: seq[Value]
      for a in x.args: vargs.add strV(a)
      discard L.runFile(x.path, vargs)
      if L.openWindows() > 0:
        L.blocking:
          while L.openWindows() > 0 and not L.stopRequested(): sleep(30)
      ev.text = if L.stopRequested(): "arrêté" else: "terminé"
    except SyntaxError as e:
      ev = ExecEvent(kind: ekEnd, ok: false, text: e.msg, source: e.source, line: e.line)
    except LexisExit as e:
      ev.text = "systeme.quitter(" & $e.code & ")"
    except LexisStop:
      ev.text = "arrêté"
    except LexisError as e:
      ev = ExecEvent(kind: ekEnd, ok: false, text: e.msg & "\n" & e.traceback, source: e.source, line: e.line)
      if e.source.len == 0: (ev.source, ev.line) = locate(e.msg)
    except IOError, OSError:
      ev = ExecEvent(kind: ekEnd, ok: false, text: "lecture impossible : " & x.path)
    except Exception as e:
      ev = ExecEvent(kind: ekEnd, ok: false, text: "erreur interne : " & e.msg)
    if x.profile:
      let p = L.stopProfiler()
      if not p.isNil: x.push(ExecEvent(kind: ekProfile, profile: p))
    try: L.closeAllWindows()
    except Exception: discard
    try: L.shutdown()
    except Exception: discard
    L.leave()
    withLock x.lock:
      x.child = nil
      x.running = false
    x.push(ev)

proc deliver(x: LExec, h: Value, args: seq[Value]) =
  # Appelle un gestionnaire de l'interpréteur appelant (fil répartiteur).
  let L = x.owner
  template closed(): bool =
    (block:
      var c = false
      withLock x.lock: c = x.ownerClosed
      c)
  if h.kind == vkNil or closed() or L.stopRequested(): return
  L.enter()
  try:
    if closed(): return
    curCtx = Ctx()
    discard L.call(h, args)
  except LexisStop: discard
  except LexisError as e: L.onError(e.msg & "\n" & e.traceback)
  except Exception as e: L.onError("erreur interne dans un gestionnaire de lexis.executer : " & e.msg)
  finally:
    L.leave()

proc dispatch(x: LExec) {.thread.} =
  {.cast(gcsafe).}:
    var done = false
    while not done:
      var evs: seq[ExecEvent]
      withLock x.lock:
        while x.events.len == 0: wait(x.cond, x.lock)
        evs = x.events
        x.events.setLen(0)
      for e in evs:
        case e.kind
        of ekOut:
          if x.hOut.kind != vkNil: x.deliver(x.hOut, @[strV(e.text)])
          else:
            withLock x.lock: x.pending.add e.text
        of ekAsk: x.deliver(x.hAsk, @[strV(e.text)])
        of ekPause: x.deliver(x.hPause, @[pauseV(e.pause)])
        of ekProfile:
          if x.hProfile.kind != vkNil: x.deliver(x.hProfile, @[reportV(e.profile)])
        of ekEnd:
          withLock x.lock:
            x.endEv = e
            x.ended = true
          let t = newLTable()
          t.set "ok", boolV(e.ok)
          t.set "message", strV(e.text)
          t.set "source", strV(e.source)
          t.set "ligne", intV(e.line)
          x.deliver(x.hEnd, @[tableV(t)])
          done = true

proc resume(x: LExec, mode: StepMode) =
  var d: Debugger
  withLock x.lock:
    d = x.dbg
    x.paused = false
    x.pauseCtx = nil
  if not d.isNil: d.command(mode)

proc stopExec(x: LExec) =
  var d: Debugger
  withLock x.lock:
    x.stopping = true
    d = x.dbg
    if not x.child.isNil:
      x.child.requestStop()
      try: x.child.closeAllWindows()
      except Exception: discard
    broadcast(x.cond)
  if not d.isNil: x.resume(smRun)    # débloque un programme en pause.

proc breakpointsOf(L: Interp, v: Value): seq[(string, seq[int])] =
  # {{source = chemin, lignes = {…}}, …} ou {["chemin"] = {…}, …}
  proc lines(L: Interp, lv: Value): seq[int] =
    if lv.kind != vkTable: return
    for i in 1 .. lv.t.rawLen:
      var ok: bool
      let n = int(toInteger(lv.t.rawGet(intV(i)), ok))
      if ok: result.add n
  if v.kind != vkTable: return
  for i in 1 .. v.t.rawLen:
    let e = v.t.rawGet(intV(i))
    if e.kind == vkTable:
      result.add (normSource(optField(e.t, "source", "")), L.lines(e.t.rawGet(cle("lignes"))))
  for k, e in v.t.pairs:
    if k.kind == vkStr: result.add (normSource(k.s), L.lines(e))

proc checkExec(L: Interp, a: seq[Value], fname: string): LExec =
  checkUser[LExec](L, a, 1, fname, "exécution")

proc handlerOf(L: Interp, o: LTable, name: string): Value =
  if o.isNil: return nilV
  let v = o.rawGet(cle(name))
  if v.kind != vkNil and not L.callable(v):
    rtError("lexis.executer : « " & name & " » doit être une procédure (@NOM)")
  v

proc startExec(L: Interp, path: string, o: LTable): Value =
  var p = path
  if not p.isAbsolute:
    p = (if L.scriptPath.len > 0: L.scriptPath.parentDir else: getCurrentDir()) / p
  p = absolutePath(p).normalizedPath
  if not fileExists(p): rtError("lexis.executer : fichier introuvable « " & p & " »")
  let x = LExec(path: p, owner: L, running: true)
  if not o.isNil:
    let av = o.rawGet(cle("arguments"))
    if av.kind == vkTable:
      for i in 1 .. av.t.rawLen: x.args.add L.tostr(av.t.rawGet(intV(i)))
    elif av.kind != vkNil: x.args = L.tostr(av).splitWhitespace()
  x.hOut = L.handlerOf(o, "sursortie")
  x.hAsk = L.handlerOf(o, "surdemande")
  x.hEnd = L.handlerOf(o, "surfin")
  x.hPause = L.handlerOf(o, "surpause")
  x.hProfile = L.handlerOf(o, "surprofil")
  x.profile = optField(o, "profil", false) or x.hProfile.kind != vkNil
  x.debug = optField(o, "deboguer", false) or x.hPause.kind != vkNil
  x.stepFirst = optField(o, "pasapas", false)
  if not o.isNil: x.breakpoints = L.breakpointsOf(o.rawGet(cle("pointsarret")))
  initLock(x.lock)
  initCond(x.cond)
  x.runner = createShared(Thread[LExec])
  x.dispatcher = createShared(Thread[LExec])
  createThread(x.dispatcher[], dispatch, x)
  createThread(x.runner[], runChild, x)
  L.closers.add proc () =
    # Pas d'attente ici (l'appelant tient son verrou) : le programme est arrêté
    # et ses fils se terminent seuls.
    withLock x.lock: x.ownerClosed = true
    x.stopExec()
  L.wrap(x, "execution", execMethods)

#
# Paquet
#

proc hostTargetName(): string =
  ## cible de l'hôte, au format des dossiers gen/<cible> de la chaîne de génération
  when defined(windows): (when defined(arm64): "windows-arm64" else: "windows-x64")
  elif defined(macosx): (when defined(arm64): "macos-arm64" else: "macos-x64")
  else: (when defined(arm64): "linux-arm64" else: "linux-x64")

proc toolDirs(): seq[string] =
  ## dossiers où chercher les outils (lexis.outil), comme la chaîne de wdlexis+
  let app = getAppDir().normalizedPath
  var roots = @[app]
  if app.endsWith("Contents" / "MacOS"):
    roots.add app.parentDir / "Resources"          # paquet macOS : données dans Resources
  for r in roots:
    result.add r
    result.add r / "gen" / hostTargetName()
  result.add app.parentDir

proc openLexis(L: Interp): Value =
  initLangDocs()
  execMethods = newLib()
  let em = execMethods
  em.fn "envoyer", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkExec(a, "envoyer")
    let s = L.optStr(a, 2, "envoyer", "")
    withLock x.lock:
      x.inputs.add s
      broadcast(x.cond)
  em.fn "lire", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkExec(a, "lire")
    var s = ""
    withLock x.lock:
      s = x.pending
      x.pending = ""
    @[strV(s)]
  em.fn "actif", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkExec(a, "actif")
    var r = false
    withLock x.lock: r = not x.ended
    @[boolV(r)]
  em.fn "attentesaisie", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkExec(a, "attentesaisie")
    var r = false
    withLock x.lock: r = x.waiting
    @[boolV(r)]
  em.fn "arreter", proc (L: Interp, a: seq[Value]): seq[Value] =
    L.checkExec(a, "arreter").stopExec()
  em.fn "attendre", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkExec(a, "attendre")
    L.blocking:
      while true:
        var e = false
        withLock x.lock: e = x.ended
        if e or L.stopRequested(): break
        sleep(10)
    var ok = false
    withLock x.lock: ok = x.endEv.ok
    @[boolV(ok)]
  em.fn "chemin", proc (L: Interp, a: seq[Value]): seq[Value] =
    @[strV(L.checkExec(a, "chemin").path)]
  # débogage
  em.fn "continuer", proc (L: Interp, a: seq[Value]): seq[Value] =
    L.checkExec(a, "continuer").resume(smRun)
  em.fn "pas", proc (L: Interp, a: seq[Value]): seq[Value] =
    L.checkExec(a, "pas").resume(smInto)
  em.fn "passer", proc (L: Interp, a: seq[Value]): seq[Value] =
    L.checkExec(a, "passer").resume(smOver)
  em.fn "sortir", proc (L: Interp, a: seq[Value]): seq[Value] =
    L.checkExec(a, "sortir").resume(smOut)
  em.fn "pause", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkExec(a, "pause")
    var d: Debugger
    withLock x.lock: d = x.dbg
    if d.isNil: rtError("x:pause : programme lancé sans « deboguer = vrai »")
    d.active = true
    d.requestPause()
  em.fn "modifier", proc (L: Interp, a: seq[Value]): seq[Value] =
    # x:modifier(nom, valeur, [cadre], [portee]) : programme en pause, change la valeur d'une
    # variable (chaîne, entier, décimal, logique ; même type qu'avant). cadre : 1 = courant
    # (rang dans pause.pile) ; portee « globale » pour une variable globale.
    # Rend la valeur affichée ; erreur Lexis+ (à capturer) si la modification est refusée.
    let x = L.checkExec(a, "modifier")
    let name = L.checkStr(a, 2, "modifier")
    let text = L.tostr(arg(a, 3))
    let frameIdx = (if arg(a, 4).kind == vkNil: 1 else: int(L.checkInt(a, 4, "modifier"))) - 1
    let scope = L.optStr(a, 5, "modifier", "")
    var c: Ctx
    var child: Interp
    withLock x.lock:
      c = x.pauseCtx
      child = x.child
    if c.isNil or child.isNil or not x.paused: rtError("le programme n'est pas en pause")
    proc parseLike(old: Value): (bool, Value, string) = parseValue(old, text)
    if scope == "globale":
      for k, v in child.globals.pairs:
        if k.kind == vkStr and cmpIgnoreCase(k.s, name) == 0:
          let (ok, nv, msg) = parseLike(v)
          if not ok: rtError(msg)
          child.globals.rawSet(k, nv)
          return @[strV(child.short(nv))]
      rtError("variable globale introuvable : " & name)
    var n = 0
    for i in countdown(c.frames.high, 0):
      let f = c.frames[i]
      if f.proto.isNil: continue
      if n == frameIdx:
        for j, cell in f.slots:
          if not cell.isNil and j < f.proto.slotNames.len and cmpIgnoreCase(f.proto.slotNames[j], name) == 0:
            let (ok, nv, msg) = parseLike(cell.v)
            if not ok: rtError(msg)
            cell.v = nv
            return @[strV(child.short(nv))]
        rtError("variable introuvable : " & name)
      inc n
    rtError("cadre de pile introuvable")
  proc pausedRoot(L: Interp, a: seq[Value], fname: string): (Interp, Value, seq[string]) =
    # (interpréteur du programme, variable de départ, chemin de clefs) pour x:table…
    let x = L.checkExec(a, fname)
    let name = L.checkStr(a, 2, fname)
    let frameIdx = (if arg(a, 3).kind == vkNil: 1 else: int(L.checkInt(a, 3, fname))) - 1
    let scope = L.optStr(a, 4, fname, "")
    var path: seq[string]
    let pv = arg(a, 5)
    if pv.kind == vkTable:
      for i in 1 .. pv.t.rawLen: path.add L.tostr(pv.t.rawGet(intV(i)))
    var c: Ctx
    var child: Interp
    withLock x.lock:
      c = x.pauseCtx
      child = x.child
    if c.isNil or child.isNil or not x.paused: rtError("le programme n'est pas en pause")
    let (ok, root) = child.rootValue(c, frameIdx, name, scope)
    if not ok: rtError("variable introuvable : " & name)
    (child, root, path)
  em.fn "table", proc (L: Interp, a: seq[Value]): seq[Value] =
    # x:table(nom, [cadre], [portee], [chemin]) : en pause, entrées de la table (variable
    # puis clefs codées du chemin) : {nom, valeur, genre, clef, table}.
    let (child, root, path) = L.pausedRoot(a, "table")
    let (ok, es, msg) = child.tableEntries(root, path)
    if not ok: rtError(msg)
    var items: seq[Value]
    for e in es:
      items.add record({"nom": strV(e.name), "valeur": strV(e.value), "genre": strV(e.kind),
                        "clef": strV(e.key), "table": boolV(e.expandable)})
    @[listV(items)]
  em.fn "modifiertable", proc (L: Interp, a: seq[Value]): seq[Value] =
    # x:modifiertable(nom, cadre, portee, chemin, clef, valeur) : rend la valeur affichée.
    let (child, root, path) = L.pausedRoot(a, "modifiertable")
    let (ok, shown) = child.setEntry(root, path, L.checkStr(a, 6, "modifiertable"), L.tostr(arg(a, 7)))
    if not ok: rtError(shown)
    @[strV(shown)]
  em.fn "supprimerentree", proc (L: Interp, a: seq[Value]): seq[Value] =
    # x:supprimerentree(nom, cadre, portee, chemin, clef)
    let (child, root, path) = L.pausedRoot(a, "supprimerentree")
    let (ok, msg) = child.setEntry(root, path, L.checkStr(a, 6, "supprimerentree"), "", remove = true)
    if not ok: rtError(msg)
  em.fn "enpause", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkExec(a, "enpause")
    var r = false
    withLock x.lock: r = x.paused
    @[boolV(r)]
  em.fn "pointsarret", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkExec(a, "pointsarret")
    let src = normSource(L.checkStr(a, 2, "pointsarret"))
    var lines: seq[int]
    let lv = arg(a, 3)
    if lv.kind == vkTable:
      for i in 1 .. lv.t.rawLen:
        var ok: bool
        let n = int(toInteger(lv.t.rawGet(intV(i)), ok))
        if ok: lines.add n
    var d: Debugger
    withLock x.lock: d = x.dbg
    if not d.isNil: d.setBreakpoints(src, lines)
  # Métatable enregistrée dès maintenant dans l'interpréteur : execMethods est
  # propre au fil courant, et lexis.executer est souvent appelé depuis un
  # gestionnaire d'événement (autre fil), où il serait vide.
  discard L.userMeta("execution", execMethods)

  let m = newLib()
  m.fn "charger", proc (L: Interp, a: seq[Value]): seq[Value] =
    # Charge les procédures d'un fichier .prg dans le programme en cours
    # (extensions) ; renvoie la liste de leurs noms. Instructions en tête refusées.
    let path = L.checkStr(a, 1, "charger")
    var src = ""
    try: src = L.readSource(path)
    except IOError, OSError: rtError("lexis.charger : lecture impossible de « " & path & " »")
    var prog: Program
    try: prog = parseChunk(src, path)
    except SyntaxError as e: rtError("lexis.charger : " & e.msg)
    try: discard L.registerProgram(prog, false)
    except SyntaxError as e: rtError("lexis.charger : " & e.msg)
    let t = newLTable()
    for i, p in prog.procs: t.rawSet(intV(i + 1), strV(p.name))
    @[tableV(t)]
  m.fn "procedure", proc (L: Interp, a: seq[Value]): seq[Value] =
    # Référence d'une procédure par son nom (nul si inconnue) : appeler(ref, ...).
    @[L.procs.getOrDefault(L.checkStr(a, 1, "procedure").toUpperAscii, nilV)]
  m.fn "verifier", proc (L: Interp, a: seq[Value]): seq[Value] =
    let src = L.checkStr(a, 1, "verifier")
    let o = if arg(a, 2).kind == vkTable: a[1].t else: nil
    @[listV(verify(src, optField(o, "nom", "fichier"), optField(o, "projet", ""), lintOpts(o)))]
  m.fn "definition", proc (L: Interp, a: seq[Value]): seq[Value] =
    let (ws, path, line, col) = L.servicePos(a, "definition")
    var items: seq[Value]
    for r in ws.definition(path, line, col): items.add ws.locV(r)
    @[listV(items)]
  m.fn "usages", proc (L: Interp, a: seq[Value]): seq[Value] =
    let (ws, path, line, col) = L.servicePos(a, "usages")
    var items: seq[Value]
    for r in ws.references(path, line, col, true): items.add ws.locV(r)
    @[listV(items)]
  m.fn "infobulle", proc (L: Interp, a: seq[Value]): seq[Value] =
    let (ws, path, line, col) = L.servicePos(a, "infobulle")
    let h = ws.hover(path, line, col)
    if not h.found or h.markdown.len == 0: return @[nilV]
    @[strV(plainHover(h.markdown))]
  m.fn "formater", proc (L: Interp, a: seq[Value]): seq[Value] =
    # lexis.formater(source, [dossier]) : conventions du .lexisformat du dossier (ou parent).
    let src = L.checkStr(a, 1, "formater")
    let dir = L.optStr(a, 2, "formater", "")
    let r = formatText(src, if dir.len > 0: loadFormatOptions(dir) else: defaultFormat())
    @[record({"texte": strV(r.text), "modifie": boolV(r.changed), "ok": boolV(r.safe),
              "message": strV(r.message)})]
  m.fn "accentuer", proc (L: Interp, a: seq[Value]): seq[Value] =
    # lexis.accentuer(source) : mots-clés et noms connus écrits avec leurs accents, rien d'autre.
    let r = accentuerTexte(L.checkStr(a, 1, "accentuer"))
    @[record({"texte": strV(r.text), "modifie": boolV(r.changed), "ok": boolV(r.safe),
              "message": strV(r.message)})]
  m.fn "conventions", proc (L: Interp, a: seq[Value]): seq[Value] =
    # lexis.conventions([dossier]) : {fichier, texte} du .lexisformat en vigueur (fichier
    # vide : conventions par défaut, texte prêt à enregistrer).
    let dir = L.optStr(a, 1, "conventions", "")
    let f = if dir.len > 0: findFormatFile(dir) else: ""
    if f.len > 0:
      try: return @[record({"fichier": strV(f), "texte": strV(readFile(f))})]
      except IOError, OSError: discard
    @[record({"fichier": strV(""), "texte": strV(formatOptionsText(defaultFormat()))})]
  m.fn "structure", proc (L: Interp, a: seq[Value]): seq[Value] =
    @[listV(structureOf(L.checkStr(a, 1, "structure")))]
  m.fn "graphe", proc (L: Interp, a: seq[Value]): seq[Value] =
    # Graphe du projet (vue projet) : fichiers .prg du dossier, triés, avec leurs
    # procédures et fonctions et les procédures du projet que chacune appelle.
    let root = L.checkStr(a, 1, "graphe")
    let g = projectGraph(root)
    proc names(xs: seq[string]): Value =
      var v: seq[Value]
      for x in xs: v.add strV(x)
      listV(v)
    var files: seq[Value]
    for f in g.files:
      var ents: seq[Value]
      for e in f.entities:
        ents.add record({"nom": strV(e.name), "affichage": strV(e.display),
                         "genre": strV(if e.kind == symFunc: "fonction" else: "procedure"),
                         "ligne": intV(e.line + 1), "derniere": intV(e.lastLine + 1), "appels": names(e.calls)})
      files.add record({"chemin": strV(f.path), "relatif": strV(f.rel), "lignes": intV(f.lines),
                        "appels": names(f.calls), "entites": listV(ents)})
    @[record({"dossier": strV(root), "fichiers": listV(files)})]
  m.fn "documentation", proc (L: Interp, a: seq[Value]): seq[Value] =
    let only = L.optStr(a, 1, "documentation", "")
    var items: seq[Value]
    for e in apiEntries():
      if only.len > 0 and cmpIgnoreCase(e.section, only) != 0: continue
      items.add record({"paquet": strV(e.section), "signature": strV(e.signature), "typee": strV(e.typed),
                        "resultat": strV(e.retType), "nom": strV(e.name),
                        "proprietaire": strV(e.owner), "methode": boolV(e.isMethod),
                        "description": strV(e.doc)})
    @[listV(items)]
  m.fn "paquets", proc (L: Interp, a: seq[Value]): seq[Value] =
    var items: seq[Value]
    for p in packages():
      items.add record({"nom": strV(p.name), "description": strV(p.description), "global": boolV(p.global)})
    @[listV(items)]
  m.fn "motscles", proc (L: Interp, a: seq[Value]): seq[Value] =
    var ks: seq[string]
    for k in Keywords: ks.add k
    @[toV(ks)]
  m.fn "outil", proc (L: Interp, a: seq[Value]): seq[Value] =
    # Chemin d'un outil livré avec le runtime (wdlexisgen...), nul s'il est absent. Mêmes
    # emplacements que la chaîne de génération de wdlexis+ (ide/toolchain.chainRoot) : à côté
    # de l'exécutable, dans Contents/Resources d'un paquet macOS, et leur sous-dossier
    # gen/<cible de l'hôte> ; puis le dossier parent.
    let n = L.checkStr(a, 1, "outil")
    for dir in toolDirs():
      for cand in [dir / n, dir / n.addFileExt(ExeExt)]:
        if fileExists(cand): return @[strV(cand)]
    @[nilV]
  m.fn "executer", proc (L: Interp, a: seq[Value]): seq[Value] =
    let path = L.checkStr(a, 1, "executer")
    let o = if arg(a, 2).kind == vkTable: a[1].t else: nil
    @[L.startExec(path, o)]
  tableV(m)

const lexisDocs = [
  "lexis.charger(chemin)", "Charge les procédures et fonctions d'un fichier .prg dans le programme en cours (extensions, greffons) ; renvoie la liste de leurs noms. Le fichier ne doit contenir que des procédures ; recharger le même fichier remplace ses procédures.",
  "lexis.procédure(nom)", "Référence d'une procédure ou d'une fonction par son nom (nul si elle n'existe pas) : appeler(ref, ...).",
  "lexis.vérifier(source, [{nom=, projet=, globales=, appelsinconnus=, collisions=, types=, suggestions=}])", "Analyse un texte Lexis+ comme l'atelier (syntaxe, variables non déclarées, appels inconnus, collisions de noms : même variable écrite S et s, variable qui porte le nom d'une procédure, d'un paquet ou d'une fonction intégrée, locale qui masque une globale, procédure définie deux fois ; types déclarés : littéraux incompatibles, arguments manquants, types inconnus ; suggestions : locales qui restent entières ou décimales, à déclarer) ; renvoie la liste des problèmes {ligne, colonne, longueur, genre, message}. genre : erreur, avertissement, info ; projet : dossier dont les procédures sont connues.",
  "lexis.graphe(dossier)", "Graphe du projet (vue projet de l'atelier) : {dossier, fichiers}, fichiers .prg triés par chemin (dossiers cachés exclus), chacun {chemin, relatif, lignes, appels, entités} ; entites : {nom (majuscules), affichage (nom(paramètres)), genre (procédure ou fonction), ligne, dernière, appels} ; appels : procédures du projet appelées (ou référencées par @NOM), celles du code de premier niveau pour le fichier.",
  "lexis.définition(source, ligne, colonne, [{nom=, projet=}])", "Définition du symbole à cette position (procédure, variable locale ou globale, paramètre), dans le texte (nom : son chemin) et les fichiers du projet : liste de {chemin, ligne, colonne, longueur, genre, déclaration, code}.",
  "lexis.usages(source, ligne, colonne, [{nom=, projet=}])", "Usages du symbole à cette position dans le texte et le projet (déclarations, appels, lectures, affectations, références @NOM) : liste de {chemin, ligne, colonne, longueur, genre, déclaration, code}.",
  "lexis.infobulle(source, ligne, colonne, [{nom=, projet=}])", "Texte d'infobulle du nom à cette position (signature et commentaires d'une procédure, type et portée d'une variable, documentation d'une fonction ou d'un paquet) ; nul sinon.",
  "lexis.formater(source, [dossier])", "Formate un texte Lexis+ selon les conventions du fichier .lexisformat du dossier (ou d'un parent ; par défaut sinon) : {texte, modifie, ok, message} ; ok faux : résultat refusé, texte d'origine rendu.",
  "lexis.accentuer(source)", "Écrit les mots-clés et les noms connus (fonctions, paquets) avec leurs accents (procédure, à, jusqu'à, système.exécuter…) sans rien changer d'autre ; sans effet sur le sens, Lexis+ ne distinguant pas les accents : {texte, modifie, ok, message} ; ok faux : résultat refusé, texte d'origine rendu.",
  "lexis.conventions([dossier])", "Conventions de formatage en vigueur : {fichier, texte} ; fichier vide : conventions par défaut (texte prêt à enregistrer sous .lexisformat).",
  "lexis.structure(source)", "Procédures, fonctions et variables globales définies dans un texte : liste de {nom, genre, ligne, colonne}.",
  "lexis.documentation([paquet])", "Documentation des fonctions intégrées et des paquets : liste de {paquet, signature, typée, résultat, nom, propriétaire, méthode, description} ; typée : signature avec ses types, résultat : type du résultat (\"\" si inconnu).",
  "lexis.paquets()", "Paquets disponibles : liste de {nom, description, global}.",
  "lexis.motsclés()", "Mots-clés du langage.",
  "lexis.exécuter(chemin, [{arguments=, sursortie=, surdemande=, surfin=, déboguer=, pasàpas=, pointsarrêt=, surpause=, profil=, surprofil=}])", "Exécute un programme .prg dans un interpréteur séparé, sans bloquer l'appelant ; renvoie l'exécution. sursortie : reçoit le texte écrit ; surdemande : reçoit l'invite d'une saisie ; surfin : reçoit {ok, message, source, ligne}. déboguer : active le débogueur ; pasàpas : pause sur la première instruction ; pointsarrêt : {{source=, lignes={…}}} ; surpause : reçoit {source, ligne, pile, globales} (variables {nom, valeur, genre, portée, table}). profil, surprofil : mesure le programme ; surprofil reçoit le rapport du profileur (avant surfin).",
  "lexis.outil(nom)", "Chemin d'un outil livré à côté du runtime (wdlexisgen…) ; nul s'il est absent.",
  "x:envoyer(texte)", "Fournit une ligne à la saisie en attente du programme exécuté.",
  "x:lire()", "Sortie accumulée depuis la dernière lecture (sans sursortie).",
  "x:actif()", "Vrai tant que le programme s'exécute.",
  "x:attentesaisie()", "Vrai si le programme attend une saisie.",
  "x:arrêter()", "Demande l'arrêt du programme (et ferme ses fenêtres).",
  "x:attendre()", "Attend la fin du programme ; renvoie vrai s'il s'est terminé sans erreur.",
  "x:chemin()", "Chemin du programme exécuté.",
  "x:continuer()", "Reprend l'exécution jusqu'au prochain point d'arrêt.",
  "x:pas()", "Pas à pas : exécute l'instruction et entre dans les procédures appelées.",
  "x:passer()", "Pas principal : exécute l'instruction sans entrer dans les procédures.",
  "x:sortir()", "Termine la procédure en cours puis s'arrête.",
  "x:pause()", "Interrompt le programme à la prochaine instruction.",
  "x:enpause()", "Vrai si le programme est en pause.",
  "x:pointsarrêt(source, lignes)", "Remplace les points d'arrêt d'un fichier pendant l'exécution.",
  "x:modifier(nom, valeur, [cadre], [portée])", "En pause : change une variable (même type, ou littéral : 12, 1.5, \"texte\", vrai, faux, nul, {}) ; rend la valeur affichée.",
  "x:table(nom, [cadre], [portée], [chemin])", "En pause : entrées de la table (variable puis clefs du chemin, codées comme le champ clef) : {nom, valeur, genre, clef, table}.",
  "x:modifiertable(nom, cadre, portée, chemin, clef, valeur)", "En pause : modifie ou ajoute une entrée (clef codée, ou saisie : entier, nom, \"texte exact\") ; rend la valeur affichée.",
  "x:supprimerentrée(nom, cadre, portée, chemin, clef)", "En pause : supprime une entrée de la table."]

registerPackage PackageDef(name: "lexis", open: openLexis,
  description: "Le langage depuis Lexis+ : analyse, documentation et exécution de programmes",
  docs: docs("lexis", lexisDocs))
