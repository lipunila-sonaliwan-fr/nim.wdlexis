# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet vision : caméra (SDL3) et détection des mains (ONNX Runtime), sans Python.
#
#   s = vision.suivre{source = "camera", modeles = "~/.mains_lexis/modeles"}
#   tantque vrai
#     locale v = s:lire()                     && {n, t, l, h, fps, image, mains}
#     si v = nul
#       sortir
#     finsi
#     pour chaque m dans v.mains
#       ? m.cote, m.score, m.points[9][1], m.points[9][2]     && bout de l'index (0..1)
#     suivant
#   fintantque
#
#   d = vision.detecteur{modeles = "modeles"}            && détection synchrone sur une image
#   pour chaque m dans d:detecter(dessin.lire("main.png"))
#     ? m.cote, m.score
#   suivant
#
# Un fil d'exécution natif lit la source (caméra, image, dossier d'images), détecte les mains,
# dessine l'image annotée (squelette, calque de l'application) et l'écrit en BMP ; le programme
# Lexis+ lit les vues au fil de l'eau. Modèles : détecteur de paume et modèle de la main de
# MediaPipe, au format ONNX (vision/mains.nim) ; bibliothèque ONNX Runtime chargée à l'exécution
# (vision/ort.nim) ; caméra par l'API de SDL3 (vision/camera.nim).

import std/[os, strutils, locks, monotimes, times, algorithm, math]
import ../lexis/api
import llm_objets
import vision/[ort, mains, trace, camera]
from ../ide/imagedecode import decodeImageFile, RgbaImage
from ../ide/imagepure import encodePngPure

type
  MainVue = object
    cote: string
    presence, droite: float
    points: array[21, PointM]            # normalisés : x / l, y / h, z / l
  Vue = object
    n: int
    t, fps: float
    l, h: int
    image: string
    miroir: bool
    mains: seq[MainVue]

  Suivi = ref object
    verrou: Lock
    fil: Thread[pointer]
    # options
    source, cheminOnnx, paume, main, dossierImages, dossierProg: string
    fichiers: seq[string]
    numeroCamera, largeur, hauteur, largeurImage, maxMains, fils, limite, relance: int
    seuilPaume, seuilPresence, fps, duree: float
    miroir, ecrireImages, rapide, boucle, suiviMains, inverserCotes: bool
    # échanges avec le programme
    file: seq[Vue]
    maxFile: int
    elements: seq[Element]
    squeletteVisible, enPause, arret: bool
    captures: seq[string]
    # état
    pret, fini: bool
    erreur, raison, nomCamera: string
    l, h, images, perdues: int
    msPaume, msMain, fpsMesure: float

  LSuivi = ref object of LUser
    s: Suivi
  LDetecteur = ref object of LUser
    d: Detecteur
    inverserCotes: bool

var
  classeSuivi {.threadvar.}: Classe
  classeDetecteur {.threadvar.}: Classe

proc maintenant(): float = getMonoTime().ticks.float / 1e9

#
# Modèles
#

proc trouverModeles(dossier: string): (string, string) =
  ## premier détecteur de paume et premier modèle de main d'un dossier
  if not dirExists(dossier): return ("", "")
  var noms: seq[string]
  for k, p in walkDir(dossier):
    if p.endsWith(".onnx"): noms.add p
  noms.sort()
  for p in noms:
    let n = p.extractFilename.toLowerAscii
    if result[0] == "" and "palm" in n: result[0] = p
    elif result[1] == "" and ("hand" in n or "landmark" in n): result[1] = p

proc dossierDefaut(): string = getHomeDir() / ".mains_lexis" / "modeles"

proc lireOptionsModeles(L: Interp, o: LTable, fname: string): (string, string, string) =
  var paume = o.optField("paume", "")
  var main = o.optField("main", "")
  let dossier = expandTilde(o.optField("modeles", dossierDefaut()))
  if paume == "" or main == "":
    let (p, m) = trouverModeles(dossier)
    if paume == "": paume = p
    if main == "": main = m
  if paume == "" or main == "":
    rtError(fname & " : modèles introuvables dans « " & dossier & " » : il faut un détecteur de paume " &
            "(palm*.onnx) et un modèle de main (hand*.onnx) ; mains.telecharger(\"natif\") les télécharge")
  (expandTilde(paume), expandTilde(main), o.optField("onnxruntime", ""))

proc configurer(d: Detecteur, o: LTable) =
  d.maxMains = o.optField("mains", 2)
  d.seuilPaume = o.optField("seuil", 0.5)
  d.seuilPresence = o.optField("presence", 0.8)
  d.relance = o.optField("relance", 10)
  case o.optField("normalisation_paume", "auto")
  of "01": d.normPaume = 0
  of "-11": d.normPaume = 1
  else: discard
  case o.optField("normalisation_main", "auto")
  of "01": d.normMain = 0
  of "-11": d.normMain = 1
  else: discard

#
# Conversions
#

proc versImage(r: RgbaImage): Image =
  result = Image(width: r.w, height: r.h, pixels: newSeq[uint8](r.w * r.h * 3))
  for i in 0 ..< r.w * r.h:
    for c in 0 .. 2: result.pixels[3 * i + c] = r.px[4 * i + c]

proc lireFichierImage(p: string): Image =
  case p.splitFile.ext.toLowerAscii
  of ".bmp": readBmp(p)
  of ".ppm", ".pnm": readPpm(p)
  else: versImage(decodeImageFile(p))

proc enregistrerImage(img: Image, p: string) =
  case p.splitFile.ext.toLowerAscii
  of ".png":
    var r = RgbaImage(w: img.width, h: img.height, px: newSeq[uint8](img.width * img.height * 4))
    for i in 0 ..< img.width * img.height:
      for c in 0 .. 2: r.px[4 * i + c] = img.pixels[3 * i + c]
      r.px[4 * i + 3] = 255
    writeFile(p, encodePngPure(r))
  of ".ppm": img.writePpm(p)
  else: img.writeBmp(p)

proc mainVue(m: MainDetectee, w, h: int, inverser: bool): MainVue =
  var droite = m.droiteLisse >= 0.5
  if inverser: droite = not droite
  result.cote = if droite: "Droite" else: "Gauche"
  result.presence = m.presence
  result.droite = m.droite
  for i in 0 ..< 21:
    result.points[i] = (m.points[i].x / w.float, m.points[i].y / h.float, m.points[i].z / w.float)

proc mainV(m: MainVue): Value =
  let t = newLTable()
  t.set("cote", strV(m.cote))
  t.set("score", numV(round(m.presence * 1000) / 1000))
  t.set("droite", numV(round(m.droite * 1000) / 1000))
  var pts: seq[Value]
  for p in m.points:
    pts.add listV(@[numV(round(p.x * 10000) / 10000), numV(round(p.y * 10000) / 10000), numV(round(p.z * 10000) / 10000)])
  t.set("points", listV(pts))
  tableV(t)

proc vueV(v: Vue): Value =
  let t = newLTable()
  t.set("n", intV(v.n))
  t.set("t", numV(round(v.t * 10000) / 10000))
  t.set("l", intV(v.l))
  t.set("h", intV(v.h))
  t.set("fps", numV(round(v.fps * 10) / 10))
  t.set("image", if v.image.len > 0: strV(v.image) else: nilV)
  t.set("source", strV("natif"))
  t.set("miroir", boolV(v.miroir))
  var ms: seq[Value]
  for m in v.mains: ms.add mainV(m)
  t.set("mains", listV(ms))
  tableV(t)

proc lireElements(L: Interp, v: Value): seq[Element] =
  ## calque : {{genre=, points=, couleur=, epaisseur=, …}, …}
  for e in listItems(v):
    if e.kind != vkTable: continue
    let t = e.t
    var el = Element(epaisseur: 2, rayon: 8, taille: 20, opacite: 1)
    case t.optField("genre", "polyligne").toLowerAscii
    of "cercle": el.genre = geCercle
    of "rectangle": el.genre = geRectangle
    of "texte": el.genre = geTexte
    of "polygone": el.genre = gePolygone
    else: el.genre = gePolyligne
    el.couleur = couleurDe(t.optField("couleur", "#FFFFFF"))
    let f = t.optField("fond", "")
    el.avecFond = f.len > 0
    el.fond = couleurDe(f, (30, 30, 30))
    el.plein = t.optField("plein", false)
    el.fermee = t.optField("fermee", false)
    el.epaisseur = t.optField("epaisseur", 2.0)
    el.rayon = t.optField("rayon", 8.0)
    el.taille = t.optField("taille", 20.0)
    el.opacite = t.optField("opacite", if el.genre == geRectangle and el.plein: 0.35 else: 1.0)
    el.texte = t.optField("texte", "")
    for p in listItems(t.field("points")):
      if p.kind == vkTable:
        var ok: bool
        el.points.add (toFloat(p.t.rawGet(intV(1)), ok), toFloat(p.t.rawGet(intV(2)), ok))
    result.add el

proc annoter(img: Image, mains: seq[MainVue], elements: seq[Element], squelette: bool) =
  if squelette:
    for m in mains:
      var pts: array[21, (float, float)]
      for i in 0 ..< 21: pts[i] = (m.points[i].x * img.width.float, m.points[i].y * img.height.float)
      img.squelette(pts)
  for e in elements: img.dessiner(e)

#
# Fil de capture
#

proc boucle(p: pointer) {.thread.} =
  let s = cast[Suivi](p)
  {.cast(gcsafe).}:
    var cam: Camera
    try:
      if not ort.charger(s.cheminOnnx, [s.dossierProg]): raise newException(IOError, ort.erreurChargement)
      let d = nouveauDetecteur(s.paume, s.main, s.fils)
      d.maxMains = s.maxMains
      d.seuilPaume = s.seuilPaume
      d.seuilPresence = s.seuilPresence
      d.relance = s.relance
      d.suivi = s.suiviMains
      if s.source == "camera":
        cam = camera.ouvrir(s.numeroCamera, s.largeur, s.hauteur)
        withLock s.verrou:
          s.nomCamera = cam.nom
          s.l = cam.largeur
          s.h = cam.hauteur
      elif s.fichiers.len == 0:
        raise newException(IOError, "aucune image à lire")
      if s.ecrireImages: createDir(s.dossierImages)
      withLock s.verrou: s.pret = true
      let debut = maintenant()
      var n = 0
      var k = 0                             # rang de l'image dans la liste de fichiers
      var tPrec = -1.0
      var fpsM = 0.0
      while true:
        var arret, pause: bool
        withLock s.verrou:
          arret = s.arret
          pause = s.enPause
        if arret:
          s.raison = "arrêt demandé"
          break
        if pause:
          sleep(20)
          continue
        if s.limite > 0 and n >= s.limite:
          s.raison = "limite"
          break
        var img: Image
        var t: float
        if cam != nil:
          let perm = cam.permise
          if perm < 0: raise newException(IOError, "accès à la caméra refusé")
          var ts: uint64
          img = if perm > 0: cam.lire(ts) else: nil
          if img == nil:
            sleep(2)
            continue
          t = maintenant() - debut
        else:
          if k >= s.fichiers.len:
            if s.boucle and s.fichiers.len > 0: k = 0
            else:
              s.raison = "fin de la source"
              break
          t = n.float / max(s.fps, 0.001)
          if not s.rapide:
            let attente = debut + t - maintenant()
            if attente > 0: sleep(int(attente * 1000))
          img = lireFichierImage(s.fichiers[k])
          inc k
          if s.fichiers.len == 1 and not s.boucle: d.oublier()
        if s.duree > 0 and t > s.duree:
          s.raison = "durée"
          break
        let w = img.width
        let h = img.height
        # détection sur l'image d'origine : le modèle reconnaît mieux la main droite et la main
        # gauche telles qu'elles apparaissent ; l'effet miroir est appliqué ensuite à l'image et
        # aux points (convention de MediaPipe : image en miroir, côté réel de la main)
        let trouvees = d.detecter(img)
        var vue = Vue(n: n, t: t, l: w, h: h, miroir: s.miroir)
        for m in trouvees:
          var mv = mainVue(m, w, h, s.inverserCotes)
          if s.miroir:
            for i in 0 ..< 21: mv.points[i].x = 1.0 - mv.points[i].x
          vue.mains.add mv
        if s.miroir: img.miroir()
        let ici = maintenant()
        if tPrec >= 0 and ici > tPrec:
          let inst = 1 / (ici - tPrec)
          fpsM = if fpsM > 0: 0.9 * fpsM + 0.1 * inst else: inst
        tPrec = ici
        vue.fps = fpsM
        var elements: seq[Element]
        var squelette: bool
        var captures: seq[string]
        withLock s.verrou:
          elements = s.elements
          squelette = s.squeletteVisible
          captures = s.captures
          s.captures = @[]
        if s.ecrireImages or captures.len > 0:
          let lw = min(s.largeurImage, w)
          let sortie = img.redimensionner(lw, max(1, int(round(h.float * lw.float / w.float))))
          annoter(sortie, vue.mains, elements, squelette)
          if s.ecrireImages:
            let chemin = s.dossierImages / ("image_" & $(n mod 3) & ".bmp")
            let provisoire = s.dossierImages / "image_tmp.bmp"
            sortie.writeBmp(provisoire)
            moveFile(provisoire, chemin)
            vue.image = chemin
          for c in captures:
            try: enregistrerImage(sortie, c)
            except CatchableError: discard
        withLock s.verrou:
          s.l = w
          s.h = h
          s.images += 1
          s.msPaume = d.msPaume
          s.msMain = d.msMain
          s.fpsMesure = fpsM
          s.file.add vue
          if s.file.len > s.maxFile:
            s.file.delete(0)
            s.perdues += 1
        inc n
    except CatchableError as e:
      withLock s.verrou:
        s.erreur = e.msg
        if s.raison == "": s.raison = "erreur"
    if cam != nil: cam.fermer()
    withLock s.verrou: s.fini = true
  GC_unref(s)

#
# Objet suivi
#

proc creerClasseSuivi(): Classe =
  let c = newClasse("suivi")
  let m = c.methodes
  template moiS(fname: string): Suivi = checkUser[LSuivi](L, a, 1, fname, "suivi").s
  m.fn "lire", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## vue suivante (ordre d'arrivée) ; nul à la fin de la source ou après le délai
    let s = moiS("lire")
    let delai = L.optNum(a, 2, "lire", -1)
    let t0 = maintenant()
    while true:
      var v: Vue
      var trouve, fini: bool
      withLock s.verrou:
        if s.file.len > 0:
          v = s.file[0]
          s.file.delete(0)
          trouve = true
        fini = s.fini
      if trouve: return @[vueV(v)]
      if fini: return @[nilV]
      if delai >= 0 and maintenant() - t0 >= delai: return @[nilV]
      L.relache: sleep(2)
  m.fn "suivante", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## vue la plus récente non lue (les plus anciennes sont abandonnées), ou nul
    let s = moiS("suivante")
    var v: Vue
    var trouve: bool
    withLock s.verrou:
      if s.file.len > 0:
        v = s.file[^1]
        s.perdues += s.file.len - 1
        s.file.setLen(0)
        trouve = true
    if trouve: @[vueV(v)] else: @[nilV]
  m.fn "attente", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## nombre de vues en attente de lecture
    let s = moiS("attente")
    var n: int
    withLock s.verrou: n = s.file.len
    @[intV(n)]
  m.fn "dessiner", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = moiS("dessiner")
    let el = lireElements(L, arg(a, 2))
    withLock s.verrou: s.elements = el
    @[]
  m.fn "squelette", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = moiS("squelette")
    let b = optBool(a, 2, true)
    withLock s.verrou: s.squeletteVisible = b
    @[]
  m.fn "pause", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = moiS("pause")
    let b = optBool(a, 2, true)
    withLock s.verrou: s.enPause = b
    @[]
  m.fn "capture", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = moiS("capture")
    let p = L.checkStr(a, 2, "capture")
    withLock s.verrou: s.captures.add p
    @[]
  m.fn "actif", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = moiS("actif")
    var r: bool
    withLock s.verrou: r = not s.fini
    @[boolV(r)]
  m.fn "erreur", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = moiS("erreur")
    var e: string
    withLock s.verrou: e = s.erreur
    @[if e.len > 0: strV(e) else: nilV]
  m.fn "arreter", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = moiS("arreter")
    var fini: bool
    withLock s.verrou:
      s.arret = true
      fini = s.fini
    let t0 = maintenant()
    while not fini and maintenant() - t0 < 5:
      L.relache: sleep(5)
      withLock s.verrou: fini = s.fini
    @[]
  m.fn "infos", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = moiS("infos")
    let t = newLTable()
    withLock s.verrou:
      t.set("source", strV(s.source))
      t.set("mode", strV("natif"))
      t.set("camera", strV(s.nomCamera))
      t.set("l", intV(s.l))
      t.set("h", intV(s.h))
      t.set("images", intV(s.images))
      t.set("perdues", intV(s.perdues))
      t.set("fps", numV(round(s.fpsMesure * 10) / 10))
      t.set("ms_paume", numV(round(s.msPaume * 10) / 10))
      t.set("ms_main", numV(round(s.msMain * 10) / 10))
      t.set("pret", boolV(s.pret))
      t.set("fini", boolV(s.fini))
      t.set("raison", if s.raison.len > 0: strV(s.raison) else: nilV)
      t.set("erreur", if s.erreur.len > 0: strV(s.erreur) else: nilV)
      t.set("paume", strV(s.paume))
      t.set("main", strV(s.main))
      t.set("onnxruntime", strV(ort.version()))
      t.set("dossier_images", strV(s.dossierImages))
      t.set("miroir", boolV(s.miroir))
    @[tableV(t)]
  c

proc suivre(L: Interp, a: seq[Value]): seq[Value] =
  let o = if arg(a, 1).kind == vkTable: arg(a, 1).t else: newLTable()
  let (paume, main, onnx) = lireOptionsModeles(L, o, "suivre")
  let s = Suivi(paume: paume, main: main, cheminOnnx: onnx, maxFile: 1000, squeletteVisible: true)
  initLock(s.verrou)
  s.source = o.optField("source", "camera").toLowerAscii
  s.numeroCamera = o.optField("camera", 0)
  s.largeur = o.optField("largeur", 640)
  s.hauteur = o.optField("hauteur", 480)
  s.largeurImage = o.optField("largeur_image", 640)
  s.maxMains = o.optField("mains", 2)
  s.fils = o.optField("fils", 2)
  s.limite = o.optField("limite", 0)
  s.relance = o.optField("relance", 10)
  s.seuilPaume = o.optField("seuil", 0.5)
  s.seuilPresence = o.optField("presence", 0.8)
  s.fps = o.optField("fps", 30.0)
  s.duree = o.optField("duree", 0.0)
  s.miroir = o.optField("miroir", s.source == "camera")
  s.ecrireImages = o.optField("images", true)
  s.squeletteVisible = o.optField("squelette", true)
  s.rapide = o.optField("rapide", false)
  s.boucle = o.optField("boucle", false)
  s.suiviMains = o.optField("suivi", true)
  s.inverserCotes = o.optField("inverser_cotes", false)
  s.dossierProg = o.optField("dossier_programme", "")
  s.dossierImages = o.optField("dossier_images", getTempDir() / ("vision_" & $getCurrentProcessId() & "_" & $int(maintenant() * 1000)))
  case s.source
  of "camera": discard
  of "image":
    let f = expandTilde(o.optField("fichier", ""))
    if not fileExists(f): rtError("suivre : image introuvable : " & f)
    s.fichiers = @[f]
    if not o.has("limite"): s.limite = 1
  of "dossier":
    let dd = expandTilde(o.optField("dossier", o.optField("fichier", "")))
    if not dirExists(dd): rtError("suivre : dossier introuvable : " & dd)
    for k, p in walkDir(dd):
      if p.splitFile.ext.toLowerAscii in [".png", ".jpg", ".jpeg", ".bmp", ".ppm"]: s.fichiers.add p
    s.fichiers.sort()
    if s.fichiers.len == 0: rtError("suivre : aucune image dans " & dd)
  else:
    rtError("suivre : source inconnue : " & s.source & " (camera, image, dossier)")
  if classeSuivi.isNil: classeSuivi = creerClasseSuivi()
  GC_ref(s)
  createThread(s.fil, boucle, cast[pointer](s))
  # attend que le fil soit prêt (modèles chargés, caméra ouverte) ou en erreur
  let t0 = maintenant()
  let attente = o.optField("attente", 20.0)
  while true:
    var pret, fini: bool
    var err: string
    withLock s.verrou:
      pret = s.pret
      fini = s.fini
      err = s.erreur
    if err.len > 0: rtError("vision : " & err)
    if pret or fini: break
    if maintenant() - t0 > attente: rtError("vision : la source ne démarre pas")
    L.relache: sleep(5)
  @[classeSuivi.enveloppe(LSuivi(s: s))]

#
# Détecteur synchrone
#

proc creerClasseDetecteur(): Classe =
  let c = newClasse("detecteur")
  let m = c.methodes
  m.fn "detecter", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## mains d'une image (dessin.lire, dessin.image…) : liste de {cote, score, droite, points}
    let ld = checkUser[LDetecteur](L, a, 1, "detecter", "detecteur")
    let img = checkImage(L, a, 2, "detecter")
    var trouvees: seq[MainDetectee]
    protege "detecter":
      L.relache: trouvees = ld.d.detecter(img)
    var res: seq[Value]
    for t in trouvees: res.add mainV(mainVue(t, img.width, img.height, ld.inverserCotes))
    @[listV(res)]
  m.fn "paumes", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## paumes trouvées par le premier réseau : {score, boite = {x0, y0, x1, y1}} en pixels
    let ld = checkUser[LDetecteur](L, a, 1, "paumes", "detecteur")
    let img = checkImage(L, a, 2, "paumes")
    var ps: seq[Paume]
    protege "paumes":
      L.relache: ps = ld.d.paumes(img)
    var res: seq[Value]
    for p in ps:
      res.add record({"score": numV(p.score), "boite": listV(@[numV(p.boite[0]), numV(p.boite[1]), numV(p.boite[2]), numV(p.boite[3])])})
    @[listV(res)]
  m.fn "oublier", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## oublie les mains suivies (nouvelle séquence d'images)
    checkUser[LDetecteur](L, a, 1, "oublier", "detecteur").d.oublier()
    @[]
  m.fn "infos", proc (L: Interp, a: seq[Value]): seq[Value] =
    let d = checkUser[LDetecteur](L, a, 1, "infos", "detecteur").d
    @[record({"paume": strV(d.paume.chemin), "main": strV(d.main.chemin),
              "entree_paume": intsV(d.paume.formeEntree), "entree_main": intsV(d.main.formeEntree),
              "normalisation_paume": strV(if d.normPaume == 1: "-11" else: "01"),
              "normalisation_main": strV(if d.normMain == 1: "-11" else: "01"),
              "ms_paume": numV(d.msPaume), "ms_main": numV(d.msMain), "onnxruntime": strV(ort.version())})]
  c

proc detecteurV(L: Interp, a: seq[Value]): seq[Value] =
  let o = if arg(a, 1).kind == vkTable: arg(a, 1).t else: newLTable()
  let (paume, main, onnx) = lireOptionsModeles(L, o, "detecteur")
  if not ort.charger(onnx, [o.optField("dossier_programme", "")]): rtError("vision : " & ort.erreurChargement)
  var d: Detecteur
  protege "detecteur": d = nouveauDetecteur(paume, main, o.optField("fils", 2))
  d.configurer(o)
  d.suivi = o.optField("suivi", false)
  if classeDetecteur.isNil: classeDetecteur = creerClasseDetecteur()
  @[classeDetecteur.enveloppe(LDetecteur(d: d, inverserCotes: o.optField("inverser_cotes", false)))]

#
# Paquet
#

proc openVision(L: Interp): Value =
  let m = newLib()
  m.fn "suivre", suivre
  m.fn "detecteur", detecteurV
  m.fn "onnxruntime", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## {ok, version, chemin, message} : charge ONNX Runtime (chemin facultatif)
    let ok = ort.charger(L.optStr(a, 1, "onnxruntime", ""))
    @[record({"ok": boolV(ok), "version": strV(ort.version()), "chemin": strV(ort.cheminBib),
              "message": strV(if ok: "ONNX Runtime " & ort.version() else: ort.erreurChargement)})]
  m.fn "cameras", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## caméras : {numero, nom, position} ; liste vide (et vision.erreurcamera()) si aucune
    var res: seq[Value]
    for c in camera.cameras():
      res.add record({"numero": intV(c.numero), "nom": strV(c.nom), "position": strV(c.position)})
    @[listV(res)]
  m.fn "erreurcamera", proc (L: Interp, a: seq[Value]): seq[Value] =
    @[if camera.erreurCamera.len > 0: strV(camera.erreurCamera) else: nilV]
  m.fn "annoter", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## copie annotée d'une image : vision.annoter(img, éléments[, mains])
    let img = checkImage(L, a, 1, "annoter")
    let el = lireElements(L, arg(a, 2))
    var mains: seq[MainVue]
    for mv in listItems(arg(a, 3)):
      if mv.kind != vkTable: continue
      var x: MainVue
      var i = 0
      for p in listItems(mv.t.field("points")):
        if i < 21 and p.kind == vkTable:
          var ok: bool
          x.points[i] = (toFloat(p.t.rawGet(intV(1)), ok), toFloat(p.t.rawGet(intV(2)), ok), 0.0)
        inc i
      if i >= 21: mains.add x
    let r = img.copie()
    annoter(r, mains, el, mains.len > 0)
    @[imageV(r)]
  m.fn "miroir", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## copie retournée horizontalement
    let r = checkImage(L, a, 1, "miroir").copie()
    r.miroir()
    @[imageV(r)]
  m.fn "redimensionner", proc (L: Interp, a: seq[Value]): seq[Value] =
    let img = checkImage(L, a, 1, "redimensionner")
    let w = int(L.checkInt(a, 2, "redimensionner"))
    let h = int(L.optInt(a, 3, "redimensionner", int64(round(img.height.float * w.float / img.width.float))))
    @[imageV(img.redimensionner(max(1, w), max(1, h)))]
  m.fn "enregistrer", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## enregistre une image en PNG, BMP ou PPM selon l'extension
    let img = checkImage(L, a, 1, "enregistrer")
    let p = L.checkStr(a, 2, "enregistrer")
    protege "enregistrer": enregistrerImage(img, p)
    @[strV(p)]
  tableV(m)

registerPackage PackageDef(name: "vision", open: openVision,
  description: "Caméra (SDL3) et détection des mains (ONNX Runtime), sans Python",
  docs: docs("vision", [
    "vision.suivre{source=\"camera\", camera=0, fichier=, dossier=, modeles=, paume=, main=, mains=2, seuil=0.5, presence=0.8, miroir=, images=vrai, squelette=vrai, largeur=640, hauteur=480, largeur_image=640, fps=30, rapide=faux, boucle=faux, limite=0, duree=0, onnxruntime=}", "Lance un fil qui lit la source (camera, image, dossier d'images), détecte les mains et écrit l'image annotée ; renvoie un suivi.",
    "vision.detecteur{modeles=, paume=, main=, mains=2, seuil=0.5, presence=0.8, suivi=faux, onnxruntime=}", "Détecteur synchrone : d:detecter(img) renvoie les mains d'une image.",
    "vision.onnxruntime([chemin])", "Charge ONNX Runtime : {ok, version, chemin, message}.",
    "vision.cameras()", "Caméras disponibles : {numero, nom, position}.",
    "vision.erreurcamera()", "Raison de l'absence de caméra (SDL3), ou nul.",
    "vision.annoter(img, éléments[, mains])", "Copie annotée d'une image (calque, squelettes).",
    "vision.miroir(img)", "Copie retournée horizontalement.",
    "vision.redimensionner(img, largeur[, hauteur])", "Copie redimensionnée (bilinéaire).",
    "vision.enregistrer(img, chemin)", "Enregistre une image en PNG, BMP ou PPM.",
    "s:lire([délai])", "Vue suivante {n, t, l, h, fps, image, mains} ; nul à la fin de la source.",
    "s:suivante()", "Vue la plus récente non lue, sans attendre.",
    "s:attente()", "Nombre de vues en attente.",
    "s:dessiner(éléments)", "Calque dessiné sur les images suivantes : {genre=polyligne|cercle|rectangle|texte|polygone, points={{x, y}…} (0..1), couleur=\"#RRGGBB\", epaisseur, rayon, plein, fermee, texte, taille, fond, opacite}.",
    "s:squelette(b)", "Squelette des mains dessiné ou non.",
    "s:pause(b)", "Suspend ou reprend la lecture.",
    "s:capture(chemin)", "Enregistre la prochaine image annotée (PNG, BMP).",
    "s:infos()", "État : source, caméra, taille, images, perdues, fps, durées d'inférence, erreur.",
    "s:actif()", "Vrai tant que le fil lit la source.",
    "s:erreur()", "Message d'erreur du fil, ou nul.",
    "s:arreter()", "Arrête le fil.",
    "d:detecter(img)", "Mains d'une image : {cote, score, droite, points = {{x, y, z}…}} (coordonnées 0..1).",
    "d:paumes(img)", "Paumes trouvées par le premier réseau : {score, boite} (pixels).",
    "d:oublier()", "Oublie les mains suivies.",
    "d:infos()", "Modèles, formats d'entrée, normalisations, durées."]))
