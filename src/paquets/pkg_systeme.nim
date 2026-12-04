# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet systeme (global)
#
#   systeme.temps([date]) systeme.horloge() systeme.date([format], [t]) systeme.ecart(a, b)
#   systeme.env(nom) systeme.fixerenv(nom, v) systeme.executer(cmd) systeme.capturer(cmd)
#   systeme.supprimer(chemin) systeme.renommer(a, b) systeme.nomtemporaire()
#   systeme.quitter([code]) systeme.attendre(secondes) systeme.plateforme() systeme.args

import std/[os, osproc, times, strutils, monotimes, streams, locks]
from std/unicode import toRunes, `$`
import ../lexis/api
import ../lexis/sansfenetre

type LexisExit* = object of LexisStop
  code*: int

let progStart = getMonoTime()

const
  JoursSemaine = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
  Mois = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
          "août", "septembre", "octobre", "novembre", "décembre"]

proc tmField(t: LTable, name: string, def: int, required = true): int =
  let v = t.field(name)
  if v.kind == vkNil:
    if required: rtError("champ « " & name & " » manquant dans la table de date")
    return def
  var ok: bool
  result = int(toInteger(v, ok))
  if not ok: rtError("champ « " & name & " » invalide dans la table de date")

proc strftime(fmt: string, dt: DateTime): string =
  var i = 0
  let wd = (ord(dt.weekday) + 1) mod 7          # 0 = dimanche.
  while i < fmt.len:
    if fmt[i] != '%' or i + 1 >= fmt.len:
      result.add fmt[i]
      inc i
      continue
    let c = fmt[i + 1]
    i += 2
    case c
    of 'Y': result.add $dt.year
    of 'y': result.add align($(dt.year mod 100), 2, '0')
    of 'm': result.add align($ord(dt.month), 2, '0')
    of 'd': result.add align($dt.monthday, 2, '0')
    of 'H': result.add align($dt.hour, 2, '0')
    of 'M': result.add align($dt.minute, 2, '0')
    of 'S': result.add align($dt.second, 2, '0')
    of 'A': result.add JoursSemaine[wd]
    of 'a': result.add JoursSemaine[wd][0 .. 2]
    of 'B': result.add Mois[ord(dt.month) - 1]
    of 'b': result.add $Mois[ord(dt.month) - 1].toRunes[0 .. 2]
    of 'j': result.add align($(dt.yearday + 1), 3, '0')
    of 'w': result.add $wd
    of 'c': result.add JoursSemaine[wd] & " " & $dt.monthday & " " & Mois[ord(dt.month) - 1] & " " &
                       $dt.year & " " & dt.format("HH:mm:ss")
    of 'x': result.add dt.format("dd/MM/yyyy")
    of 'X', 'T': result.add dt.format("HH:mm:ss")
    of 'F': result.add dt.format("yyyy-MM-dd")
    of 'Z': result.add dt.timezone.name
    of '%': result.add '%'
    else: rtError("conversion invalide « %" & $c & " » dans systeme.date")

#
# systeme.lancer : processus lancé en arrière-plan, sortie reçue ligne par ligne
#

type
  RunProc = ref object of LUser
    owner: Interp
    onLine, onEnd: Value
    p: Process
    lock: Lock
    running, stopped: bool
    code: int
    thr: ptr Thread[RunProc]

var runMethods: LTable

proc runCall(r: RunProc, h: Value, ev: LTable) =
  if h.kind == vkNil: return
  let L = r.owner
  if L.stopRequested(): return
  L.enter()
  try:
    curCtx = Ctx()
    discard L.call(h, @[tableV(ev)])
  except LexisStop: discard
  except LexisError as e: L.onError(e.msg & "\n" & e.traceback)
  except Exception as e: L.onError("erreur interne dans systeme.lancer : " & e.msg)
  finally: L.leave()

proc runMain(r: RunProc) {.thread.} =
  {.cast(gcsafe).}:
    var line = ""
    try:
      let o = r.p.outputStream
      while o.readLine(line):
        var stop = false
        withLock r.lock: stop = r.stopped
        if stop: break
        let ev = newLTable()
        ev.set "ligne", strV(line.strip(leading = false, chars = {'\r'}))
        r.runCall(r.onLine, ev)
    except CatchableError: discard
    var code = -1
    try: code = r.p.waitForExit()
    except CatchableError: discard
    try: r.p.close()
    except CatchableError: discard
    var stopped = false
    withLock r.lock:
      r.running = false
      r.code = code
      stopped = r.stopped
    let ev = newLTable()
    ev.set "code", intV(code)
    ev.set "arrete", boolV(stopped)
    r.runCall(r.onEnd, ev)

proc checkRun(L: Interp, a: seq[Value], fname: string): RunProc =
  let v = arg(a, 1)
  if v.kind != vkUser or not (v.u of RunProc): rtError("« " & fname & " » : appelez-la avec « : » (processus:" & fname & "())")
  RunProc(v.u)

proc defineRunMethods() =
  runMethods = newLib()
  runMethods.fn "ecrire", proc (L: Interp, a: seq[Value]): seq[Value] =
    # p:ecrire(texte) : envoie une ligne sur l'entrée standard du processus.
    let r = L.checkRun(a, "ecrire")
    let t = L.checkStr(a, 2, "ecrire")
    var ok = false
    withLock r.lock: ok = r.running
    if ok:
      try:
        r.p.inputStream.write(t & "\n")
        r.p.inputStream.flush()
      except CatchableError, OSError: ok = false
    @[boolV(ok)]
  runMethods.fn "arreter", proc (L: Interp, a: seq[Value]): seq[Value] =
    let r = L.checkRun(a, "arreter")
    var run = false
    withLock r.lock:
      r.stopped = true
      run = r.running
    if run:
      try: r.p.terminate()
      except CatchableError, OSError: discard
  runMethods.fn "actif", proc (L: Interp, a: seq[Value]): seq[Value] =
    let r = L.checkRun(a, "actif")
    var x = false
    withLock r.lock: x = r.running
    @[boolV(x)]
  runMethods.fn "code", proc (L: Interp, a: seq[Value]): seq[Value] =
    let r = L.checkRun(a, "code")
    var x = 0
    var run = false
    withLock r.lock:
      x = r.code
      run = r.running
    if run: @[nilV] else: @[intV(x)]

proc newRun(L: Interp, cmd: string, onLine, onEnd: Value): Value =
  if runMethods.isNil: defineRunMethods()
  let r = RunProc(owner: L, onLine: onLine, onEnd: onEnd)
  initLock(r.lock)
  try:
    r.p = startProcess(cmd, options = {poEvalCommand, poStdErrToStdOut, poUsePath} + SansFenetre)
  except CatchableError, OSError:
    rtError("systeme.lancer : lancement impossible : " & cmd)
  r.running = true
  r.thr = createShared(Thread[RunProc])
  createThread(r.thr[], runMain, r)
  L.closers.add proc () =
    {.cast(gcsafe).}:
      var run = false
      withLock r.lock:
        r.stopped = true
        run = r.running
      if run:
        try: r.p.terminate()
        except CatchableError, OSError: discard
  L.wrap(r, "systeme.processus", runMethods)

proc openSysteme(L: Interp): Value =
  let m = newLib()
  m.fn "temps", proc (L: Interp, a: seq[Value]): seq[Value] =
    if arg(a, 1).kind != vkTable: return @[intV(getTime().toUnix)]
    let t = a[0].t
    let dt = dateTime(tmField(t, "annee", 0), Month(tmField(t, "mois", 1)),
                      MonthdayRange(tmField(t, "jour", 1)),
                      HourRange(tmField(t, "heure", 12, false)),
                      MinuteRange(tmField(t, "minute", 0, false)),
                      SecondRange(tmField(t, "seconde", 0, false)), zone = local())
    @[intV(dt.toTime.toUnix)]
  m.fn "horloge", proc (L: Interp, a: seq[Value]): seq[Value] =
    @[numV(float64(inNanoseconds(getMonoTime() - progStart)) / 1e9)]
  m.fn "date", proc (L: Interp, a: seq[Value]): seq[Value] =
    var fmt = L.optStr(a, 1, "date", "%c")
    let tm = if arg(a, 2).kind == vkNil: getTime() else: fromUnix(L.checkInt(a, 2, "date"))
    var utc = false
    if fmt.startsWith("!"):
      utc = true
      fmt = fmt[1 .. ^1]
    let dt = if utc: tm.utc else: tm.local
    if fmt.startsWith("*t"):
      return @[record({"annee": intV(dt.year), "mois": intV(ord(dt.month)), "jour": intV(dt.monthday),
                       "heure": intV(dt.hour), "minute": intV(dt.minute), "seconde": intV(dt.second),
                       "joursemaine": intV((ord(dt.weekday) + 1) mod 7 + 1),
                       "jourannee": intV(dt.yearday + 1), "ete": boolV(dt.isDst)})]
    @[strV(strftime(fmt, dt))]
  m.fn "ecart", proc (L: Interp, a: seq[Value]): seq[Value] =
    @[numV(L.checkNum(a, 1, "ecart") - L.optNum(a, 2, "ecart", 0))]
  m.fn "env", proc (L: Interp, a: seq[Value]): seq[Value] =
    let n = L.checkStr(a, 1, "env")
    if existsEnv(n): @[strV(getEnv(n))] else: @[nilV]
  m.fn "fixerenv", proc (L: Interp, a: seq[Value]): seq[Value] =
    putEnv(L.checkStr(a, 1, "fixerenv"), L.checkStr(a, 2, "fixerenv"))
  m.fn "executer", proc (L: Interp, a: seq[Value]): seq[Value] =
    let cmd = L.checkStr(a, 1, "executer")
    var code: int
    L.blocking:
      if aUneConsole():
        code = execShellCmd(cmd)          # la sortie s'affiche dans la console courante
      else:
        # application à fenêtres sous Windows : pas de fenêtre d'invite de commandes
        try:
          # comme execShellCmd : interprété par cmd.exe (commandes internes, redirections)
          let shell = getEnv("COMSPEC", "cmd.exe")
          let p = startProcess(quoteShell(shell) & " /s /c \"" & cmd & "\"", options = {poEvalCommand, poStdErrToStdOut, poUsePath} + SansFenetre)
          discard p.outputStream.readAll()
          code = p.waitForExit()
          p.close()
        except OSError:
          code = -1
    @[intV(code)]
  m.fn "capturer", proc (L: Interp, a: seq[Value]): seq[Value] =
    let cmd = L.checkStr(a, 1, "capturer")
    var res: tuple[output: string, exitCode: int]
    L.blocking:
      res = execCmdEx(cmd, options = {poStdErrToStdOut, poUsePath} + SansFenetre)
    @[record({"sortie": strV(res.output), "code": intV(res.exitCode)})]
  m.fn "lancer", proc (L: Interp, a: seq[Value]): seq[Value] =
    let cmd = L.checkStr(a, 1, "lancer")
    @[L.newRun(cmd, arg(a, 2), arg(a, 3))]
  m.fn "supprimer", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkStr(a, 1, "supprimer")
    try:
      if dirExists(p): removeDir(p)
      elif fileExists(p): removeFile(p)
      else: return fail(p & " : fichier introuvable")
      @[boolV(true)]
    except OSError: fail(p & " : suppression impossible")
  m.fn "renommer", proc (L: Interp, a: seq[Value]): seq[Value] =
    let x = L.checkStr(a, 1, "renommer")
    try:
      moveFile(x, L.checkStr(a, 2, "renommer"))
      @[boolV(true)]
    except OSError, IOError: fail(x & " : renommage impossible")
  m.fn "nomtemporaire", proc (L: Interp, a: seq[Value]): seq[Value] =
    @[strV(getTempDir() / "wdlexis_" & $getCurrentProcessId() & "_" & $int(epochTime() * 1000))]
  m.fn "quitter", proc (L: Interp, a: seq[Value]): seq[Value] =
    var e = newException(LexisExit, "systeme.quitter")
    let v = arg(a, 1)
    e.code = if v.kind == vkBool: (if v.b: 0 else: 1) else: int(L.optInt(a, 1, "quitter", 0))
    raise e
  m.fn "attendre", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = L.checkNum(a, 1, "attendre")
    var left = int(s * 1000)
    L.blocking:
      while left > 0 and not L.stopRequested():
        sleep(min(left, 50))
        left -= 50
    L.checkStop()
  m.fn "plateforme", proc (L: Interp, a: seq[Value]): seq[Value] = @[strV(hostOS)]
  m.fn "dossierprogramme", proc (L: Interp, a: seq[Value]): seq[Value] =
    @[strV(if L.scriptPath.len > 0: L.scriptPath.parentDir else: getCurrentDir())]
  let argsT = newLTable()
  for i, s in L.args: argsT.rawSet(intV(i + 1), strV(s))
  argsT.rawSet(intV(0), strV(L.scriptPath))
  m.set "args", tableV(argsT)
  tableV(m)

registerPackage PackageDef(name: "systeme", global: true, open: openSysteme,
  description: "Système d'exploitation",
  docs: docs("systeme", [
    "système.temps([date])", "Heure actuelle (secondes Unix), ou date d'une table {année, mois, jour, heure, minute, seconde}.",
    "système.horloge()", "Temps écoulé depuis le lancement, en secondes (horloge monotone).",
    "système.date([format], [t])", "Date formatée : %Y %m %d %H %M %S %A (jour) %B (mois) %F %T %x... ; \"*t\" renvoie une table ; \"!\" en tête pour l'heure UTC.",
    "système.écart(t2, t1)", "Différence en secondes.",
    "système.env(nom)", "Variable d'environnement (nul si absente).",
    "système.fixerenv(nom, valeur)", "Définit une variable d'environnement.",
    "système.exécuter(commande)", "Exécute une commande système ; renvoie son code de retour.",
    "système.capturer(commande)", "Exécute une commande ; renvoie {sortie, code}.",
    "système.lancer(commande, [@LIGNE], [@FIN])", "Lance une commande en arrière-plan (sans fenêtre d'invite sous Windows) ; LIGNE(ev) reçoit chaque ligne de sortie (ev.ligne), FIN(ev) le code de retour (ev.code, ev.arrete). Renvoie un processus : p:ecrire(texte) (entrée standard), p:arreter(), p:actif(), p:code().",
    "système.supprimer(chemin)", "Supprime un fichier ou un dossier.",
    "système.renommer(ancien, nouveau)", "Renomme un fichier.",
    "système.nomtemporaire()", "Nom de fichier temporaire.",
    "système.quitter([code])", "Termine le programme.",
    "système.attendre(secondes)", "Pause (les fenêtres restent réactives).",
    "système.plateforme()", "\"linux\", \"macosx\", \"windows\"...",
    "système.dossierprogramme()", "Dossier du programme principal.",
    "système.args", "Arguments du programme ; système.args[0] est le chemin du programme."]))
