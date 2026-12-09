# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   Lexis+ - bibliothèques Lexis+ (.lxb) : malib = paquet("malib")
#
# Une bibliothèque Lexis+ est un projet généré avec le type « Bibliothèque Lexis+ » :
# un fichier <nom>.lxb qui contient l'arbre syntaxique embrouillé de ses fichiers .prg
# (voir embarque.nim, astbin.nim). paquet("nom") la charge quand aucun paquet intégré
# ne porte ce nom, et renvoie une table dont les champs sont ses procédures et
# fonctions : malib.CALCULER(12).
#
# Recherche de <nom>.lxb, dans l'ordre :
#   - le dossier lib/ du programme (projet en développement, ou ressources de
#     l'application générée : à côté de l'exécutable, Contents/Resources d'un .app) ;
#   - le dossier lib/ de chaque dossier de recherche de l'interpréteur ;
#   - le dossier lib/ à côté de l'exécutable ;
#   - macOS : Contents/Resources/lib du paquet .app.
#
# Espace de noms : les procédures de la bibliothèque s'appellent entre elles par leur
# nom, avant celles du programme (Proto.ns) ; elles n'entrent pas dans L.procs, deux
# bibliothèques peuvent donc déclarer les mêmes noms. Les variables globales restent
# celles de l'interpréteur. Les instructions en tête du fichier principal de la
# bibliothèque sont exécutées au premier chargement (initialisation).

import std/[os, strutils, tables]
import core, interp, astbin, embarque
from parser import Program

const ExtensionBibliotheque* = ".lxb"
const TypeBibliothequeLexis* = "bibliotheque-lexis"

proc dossiersBibliotheques*(L: Interp): seq[string] =
  proc ajouter(r: var seq[string], d: string) =
    if d.len == 0: return
    let n = normalizedPath(absolutePath(d))
    if n notin r: r.add n
  if L.scriptPath.len > 0: result.ajouter(L.scriptPath.absolutePath.parentDir / "lib")
  for d in L.searchDirs: result.ajouter(d / "lib")
  result.ajouter(getAppDir() / "lib")
  when defined(macosx):
    result.ajouter(getAppDir().parentDir / "Resources" / "lib")

proc trouverBibliotheque*(L: Interp, nom: string): string =
  let noms = [nom & ExtensionBibliotheque, nom.toLowerAscii & ExtensionBibliotheque]
  for d in L.dossiersBibliotheques():
    for n in noms:
      if fileExists(d / n): return d / n
  ""

proc ouvrirBibliotheque*(L: Interp, nom: string): Value =
  ## Table des procédures de la bibliothèque <nom>.lxb ; nil si elle est introuvable.
  let cache = "lib:" & nom.toLowerAscii
  let deja = L.loaded.rawGet(cache)
  if deja.kind != vkNil: return deja
  let chemin = L.trouverBibliotheque(nom)
  if chemin.len == 0: return nilV
  var entrees: seq[(string, string)]
  try: entrees = decoderProjet(readFile(chemin))
  except IOError, OSError: rtError("bibliothèque " & nom & " : lecture impossible (" & chemin & ")")
  except BundleError as e: rtError("bibliothèque " & nom & " : " & e.msg & " (" & chemin & ")")
  var genre, principal, signature = ""
  for (k, v) in entrees:
    case k
    of "@type": genre = v
    of "@principal": principal = v
    of "@ast": signature = v
    else: discard
  if genre != TypeBibliothequeLexis:
    rtError("bibliothèque " & nom & " : ce n'est pas une bibliothèque Lexis+ (" & chemin & ")")
  if signature != astSignature():
    rtError("bibliothèque " & nom & " : générée pour une autre version de Lexis+ (" & signature &
            ", ce runtime : " & astSignature() & ") ; régénérez-la")
  let ns = newTable[string, Value]()
  let pkg = newLTable()
  var init: Proto = nil
  for (k, v) in entrees:
    if not k.startsWith("ast:"): continue
    let rel = k[4 .. ^1]
    let source = "lib:" & nom & "/" & rel
    var prog: Program
    try: prog = deserializeProgram(v, source)
    except AstError as e: rtError("bibliothèque " & nom & " : " & e.msg)
    for p in prog.procs:
      if ns.hasKey(p.name):
        rtError(source & ":" & $p.line & ": procédure " & p.name & " définie deux fois dans la bibliothèque " & nom)
      p.ns = ns
      let f = funcV(LFunc(name: p.name, native: false, proto: p))
      ns[p.name] = f
      pkg.rawSet(p.name, f)
    prog.main.ns = ns
    if rel == principal: init = prog.main
    elif prog.main.body.len > 0:
      rtError(source & ":" & $prog.main.body[0].line &
              ": instruction hors procédure : seul le fichier principal peut contenir des instructions en tête")
  let r = tableV(pkg)
  L.loaded.rawSet(cache, r)
  if not init.isNil and init.body.len > 0:
    try:
      discard L.call(funcV(LFunc(name: "initialisation de " & nom, native: false, proto: init)), @[])
    except CatchableError:
      L.loaded.rawSet(cache, nilV)
      raise
  r
