# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - génération d'applications en ligne de commande (sans interface)
#
#   wdlexisgen <dossier_du_projet> [options]
#     --type=console|graphique|service|bibliotheque-lexis|bibliotheque
#                               bibliotheque-lexis : bibliothèque Lexis+ (distribution/lib/<nom>.lxb,
#                               chargée par paquet("nom")) ; bibliotheque : bibliothèque OS (.so/.dylib/.dll)
#     --cibles=linux-x64,linux-arm64,macos-x64,macos-arm64,windows-x64,windows-arm64|toutes
#     --archive                 distribution en archive (zip / tar.gz) au lieu d'un dossier
#     --sans-bibliotheques      ne pas intégrer linOS / macOS / winOS et ttf
#     --icone=image.png         icône (type graphique) ; --cadrage=gauche,haut,cote (fractions)
#     --principal=fichier.prg   fichier principal (défaut : principal.prg)
#     --chaine                  embarque la chaîne de génération (Zig, rtc, bibliothèques, wdlexisgen) :
#                               l'application générée (atelier…) peut générer pour tous les systèmes
#     --sans-chaine             n'embarque pas la chaîne
#     --signature="Developer ID Application: Nom (EQUIPE)"   macOS : signature Developer ID
#                               (sur un Mac ; sinon signature ad hoc). Notarisation : outils/signer_macos.sh
#     --sauver                  enregistre ces paramètres dans le projet (.wdlexis/application.ini)
#     --journal                 sortie pour un programme (boîte « Générer l'application » de l'exemple
#                               atelier) : « J<tab>genre<tab>texte » et « P<tab>fraction<tab>libellé » ;
#                               une ligne « annuler » sur l'entrée standard interrompt la génération
#
# Sans option, les paramètres enregistrés par l'atelier (bouton [Sauver]) sont utilisés.
# Même chaîne que la boîte « Générer l'application » de l'atelier (ide/toolchain.nim).

import std/[os, strutils, terminal, atomics, sequtils]
import ide/[toolchain, imagetools]
import wdgpath   # Windows : DLL cherchées aussi dans winOS (OpenSSL...)

proc usage() =
  echo "wdlexisgen <dossier_du_projet> [--type=...] [--cibles=...] [--archive] [--sans-bibliotheques]"
  echo "           [--icone=image] [--cadrage=g,h,c] [--principal=fichier.prg] [--chaine] [--signature=ID] [--sauver]"

var gCancel: Atomic[bool]
var gWatcher: Thread[void]

when defined(posix):
  proc cExit(code: cint) {.importc: "_exit", header: "<unistd.h>", noreturn.}
elif defined(windows):
  proc cExit(code: cint) {.importc: "_exit", header: "<process.h>", noreturn.}
else:
  proc cExit(code: cint) {.importc: "_exit", header: "<stdlib.h>", noreturn.}

proc watchStdin() {.thread.} =
  ## --journal : « annuler » sur l'entrée standard demande l'interruption.
  var line = ""
  try:
    while stdin.readLine(line):
      if line.strip == "annuler":
        gCancel.store(true)
        return
  except CatchableError: discard

proc chainDir(): string =
  ## Dossier de la chaîne de génération (rtc/, zig/…) : celui de wdlexisgen (ou Contents/Resources
  ## d'un paquet macOS, voir chainRoot), ou deux niveaux plus haut quand l'outil est rangé dans
  ## gen/<cible>/ de la chaîne (dans Resources sur macOS).
  let a = getAppDir()
  for d in [a, a.parentDir.parentDir]:
    let r = chainRoot(d)
    if dirExists(r / "rtc") or dirExists(r / "zig"): return d
  a

proc main(): int =
  var root, mainRel = ""
  var opts: seq[(string, string)]
  for i in 1 .. paramCount():
    let a = paramStr(i)
    if a.startsWith("--"):
      let p = a.find('=')
      if p > 0: opts.add (a[2 ..< p], a[p + 1 .. ^1]) else: opts.add (a[2 .. ^1], "")
    elif root.len == 0: root = a
  if root.len == 0 or not dirExists(root):
    usage()
    return 1
  for (k, v) in opts:
    if k == "principal": mainRel = v
  let info = analyzeProject(root, mainRel)
  var s = loadSettings(info)
  var save = false
  for (k, v) in opts:
    case k
    of "type":
      for a in AppType:
        if $a == v: s.appType = a
    of "cibles":
      s.targets = {}
      for c in v.split(','):
        if c == "toutes": s.targets = {tgLinuxX64 .. tgWinArm64}
        for t in Target:
          if $t == c.strip: s.targets.incl t
    of "archive": s.dist = dmArchive
    of "dossier": s.dist = dmFolder
    of "sans-bibliotheques": s.bundleLibs = false
    of "bibliotheques": s.bundleLibs = true
    of "icone": s.iconPath = absolutePath(v)
    of "cadrage":
      let n = v.split(',')
      if n.len == 3: s.crop = Crop(left: parseFloat(n[0]), top: parseFloat(n[1]), side: parseFloat(n[2]))
    of "chaine": s.embedChain = true
    of "sans-chaine": s.embedChain = false
    of "signature": s.signId = v
    of "sauver": save = true
    of "journal": discard
    of "principal": discard
    of "aide", "help":
      usage()
      return 0
    else:
      stderr.writeLine "option inconnue : --", k
      return 1
  if info.usesUi and s.appType != atBibliothequeLexis: s.appType = atGraphique
  if save: saveSettings(info, s)
  let journal = opts.anyIt(it[0] == "journal")
  let color = isatty(stdout) and not journal
  var hooks: BuildHooks
  if journal:
    createThread(gWatcher, watchStdin)           # global : jamais rejoint (un fil local le serait
                                                 # à la sortie de main, bloqué sur l'entrée standard)
    hooks.log = proc (kind: LogKind, text: string) =
      {.cast(gcsafe).}:
        let g = case kind
          of lgStep: "etape"
          of lgDone: "ok"
          of lgFinal: "final"
          of lgCommand: "commande"
          of lgWarning: "avertissement"
          of lgError: "erreur"
          of lgOutput: "texte"
        var first = true
        for l in text.splitLines:
          stdout.write "J\t", (if first: g else: "suite"), "\t", l, "\n"
          first = false
        stdout.flushFile()
    var lastP = -1
    hooks.progress = proc (f: float, label: string) =
      {.cast(gcsafe).}:
        let pc = int(f * 1000)
        if pc != lastP:
          lastP = pc
          stdout.write "P\t", formatFloat(f, ffDecimal, 3), "\t", label, "\n"
          stdout.flushFile()
    hooks.cancelled = proc (): bool =
      {.cast(gcsafe).}: gCancel.load()
    let code = (if build(info, s, chainDir(), hooks): 0 else: 2)
    # sortie immédiate : exit() viderait aussi stdin, verrouillé par le fil qui le lit (blocage)
    stdout.flushFile()
    stderr.flushFile()
    cExit(cint(code))
  hooks.log = proc (kind: LogKind, text: string) =
    {.cast(gcsafe).}:
      let (pre, post) =
        if not color: ("", "")
        else:
          case kind
          of lgStep: ("\e[33m", "\e[0m")
          of lgWarning: ("\e[38;5;208m", "\e[0m")
          of lgError: ("\e[31m", "\e[0m")
          of lgDone, lgFinal: ("\e[32m", "\e[0m")
          of lgCommand: ("\e[37m$ ", "\e[0m")
          else: ("", "")
      if kind in {lgStep, lgDone, lgFinal}: echo ""
      echo pre, (if kind == lgCommand and not color: "$ " else: ""), text, post
      if kind in {lgStep, lgDone}: echo ""
  hooks.progress = proc (f: float, label: string) = discard
  hooks.cancelled = proc (): bool = false
  if build(info, s, chainDir(), hooks): 0 else: 2

when isMainModule:
  quit main()
