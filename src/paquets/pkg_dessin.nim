# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet dessin : images, rendu SVG et dessin (sans bibliothèque)
#
#   img = dessin.svg("<svg viewBox='0 0 100 100'><circle cx='50' cy='50' r='40' fill='gold'/></svg>", 200)
#   img:enregistrer("soleil.bmp")
#   t = dessin.toile(300, 200, "white")
#   t:rectangle(0, 150, 300, 50, "#50a03c")
#   t:cercle(240, 50, 30, {255, 200, 0})
#   t:terminer():enregistrer("dessin.bmp")
#
# Couleurs : "#rrggbb", noms SVG ("skyblue"), "rgb(r,g,b)", ou table {r, g, b[, a]}
# (composantes 0..255, opacité a de 0 à 1).

import std/[strutils, os, math]
import ../lexis/api
import llm_objets
from ../ide/imagedecode import nil

proc depuisRgba(r: imagedecode.RgbaImage): Image =
  ## Image RVB (transparence composée sur blanc).
  if r.w <= 0 or r.h <= 0: return nil
  result = Image(width: r.w, height: r.h, pixels: newSeq[uint8](r.w * r.h * 3))
  for i in 0 ..< r.w * r.h:
    let al = int(r.px[4*i+3])
    for c in 0 .. 2:
      result.pixels[3*i+c] = uint8((int(r.px[4*i+c]) * al + 255 * (255 - al)) div 255)

const Bayer8 = [
  [0, 32, 8, 40, 2, 34, 10, 42], [48, 16, 56, 24, 50, 18, 58, 26],
  [12, 44, 4, 36, 14, 46, 6, 38], [60, 28, 52, 20, 62, 30, 54, 22],
  [3, 35, 11, 43, 1, 33, 9, 41], [51, 19, 59, 27, 49, 17, 57, 25],
  [15, 47, 7, 39, 13, 45, 5, 37], [63, 31, 55, 23, 61, 29, 53, 21]]

proc preparer(src: Image, w, h: int, lum, contraste, gamma: float, inverser: bool,
              nettete: float, methode: string, seuil: int, serpentin: bool): seq[uint8] =
  ## Niveaux de « brûlure » 0 (rien) .. 255 (puissance maximale), w × h, après
  ## redimensionnement (moyenne de zone), réglages et tramage éventuel.
  var g = newSeq[float](w * h)
  let sx = src.width.float / w.float
  let sy = src.height.float / h.float
  for y in 0 ..< h:
    let y0 = y.float * sy
    let y1 = max(y0 + 1e-6, (y + 1).float * sy)
    for x in 0 ..< w:
      let x0 = x.float * sx
      let x1 = max(x0 + 1e-6, (x + 1).float * sx)
      var acc, wt = 0.0
      var yy = int(floor(y0))
      while yy.float < y1 and yy < src.height:
        let fy = min(y1, (yy + 1).float) - max(y0, yy.float)
        var xx = int(floor(x0))
        while xx.float < x1 and xx < src.width:
          let fx = min(x1, (xx + 1).float) - max(x0, xx.float)
          let k = 3 * (yy * src.width + xx)
          let lumi = 0.299 * src.pixels[k].float + 0.587 * src.pixels[k+1].float + 0.114 * src.pixels[k+2].float
          acc += lumi * fx * fy
          wt += fx * fy
          inc xx
        inc yy
      g[y * w + x] = if wt > 0: acc / wt else: 255.0
  if nettete > 0:
    let o = g
    for y in 1 ..< h - 1:
      for x in 1 ..< w - 1:
        let i = y * w + x
        let lap = 4 * o[i] - o[i-1] - o[i+1] - o[i-w] - o[i+w]
        g[i] = o[i] + nettete * lap / 4
  # luminosité (-100..100), contraste (-100..100), gamma : sur la clarté 0..255
  let cf = (100 + contraste) / 100
  for i in 0 ..< g.len:
    var v = g[i] / 255
    v = (v - 0.5) * cf * cf + 0.5 + lum / 100
    v = clamp(v, 0, 1)
    if gamma > 0 and abs(gamma - 1) > 1e-6: v = pow(v, 1 / gamma)
    if inverser: v = 1 - v
    g[i] = (1 - v) * 255          # brûlure : sombre = fort
  result = newSeq[uint8](w * h)
  case methode
  of "niveaux", "gris", "":
    for i in 0 ..< g.len: result[i] = uint8(clamp(round(g[i]), 0, 255))
  of "seuil":
    for i in 0 ..< g.len: result[i] = (if g[i] >= (255 - seuil).float: 255'u8 else: 0'u8)
  of "ordonne", "bayer":
    for y in 0 ..< h:
      for x in 0 ..< w:
        let t = (Bayer8[y and 7][x and 7].float + 0.5) * 4
        result[y * w + x] = (if g[y * w + x] > t: 255'u8 else: 0'u8)
  of "demiton", "halftone":
    # trame de points en 45° (6 px)
    for y in 0 ..< h:
      for x in 0 ..< w:
        let u = (x + y).float * 0.5236
        let v = (x - y).float * 0.5236
        let t = (cos(u) * cos(v) + 1) * 127.5
        result[y * w + x] = (if g[y * w + x] > t: 255'u8 else: 0'u8)
  else:
    # diffusion d'erreur
    var noyau: seq[(int, int, float)]
    var div0 = 1.0
    case methode
    of "atkinson":
      noyau = @[(1, 0, 1.0), (2, 0, 1.0), (-1, 1, 1.0), (0, 1, 1.0), (1, 1, 1.0), (0, 2, 1.0)]; div0 = 8
    of "jarvis":
      noyau = @[(1, 0, 7.0), (2, 0, 5.0), (-2, 1, 3.0), (-1, 1, 5.0), (0, 1, 7.0), (1, 1, 5.0), (2, 1, 3.0),
                (-2, 2, 1.0), (-1, 2, 3.0), (0, 2, 5.0), (1, 2, 3.0), (2, 2, 1.0)]; div0 = 48
    of "stucki":
      noyau = @[(1, 0, 8.0), (2, 0, 4.0), (-2, 1, 2.0), (-1, 1, 4.0), (0, 1, 8.0), (1, 1, 4.0), (2, 1, 2.0),
                (-2, 2, 1.0), (-1, 2, 2.0), (0, 2, 4.0), (1, 2, 2.0), (2, 2, 1.0)]; div0 = 42
    of "sierra":
      noyau = @[(1, 0, 5.0), (2, 0, 3.0), (-2, 1, 2.0), (-1, 1, 4.0), (0, 1, 5.0), (1, 1, 4.0), (2, 1, 2.0),
                (-1, 2, 2.0), (0, 2, 3.0), (1, 2, 2.0)]; div0 = 32
    else:   # floyd
      noyau = @[(1, 0, 7.0), (-1, 1, 3.0), (0, 1, 5.0), (1, 1, 1.0)]; div0 = 16
    for y in 0 ..< h:
      let rev = serpentin and (y and 1) == 1
      for k in 0 ..< w:
        let x = if rev: w - 1 - k else: k
        let i = y * w + x
        let old = g[i]
        let nv = if old >= 128: 255.0 else: 0.0
        result[i] = uint8(nv)
        let err = old - nv
        for (dx0, dy, f) in noyau:
          let dx = if rev: -dx0 else: dx0
          let xx = x + dx
          let yy = y + dy
          if xx >= 0 and xx < w and yy < h:
            g[yy * w + xx] += err * f / div0

type
  LToile = ref object of LUser
    c: Canvas
    fini: bool

var classeToile {.threadvar.}: Classe

proc points(L: Interp, v: Value, fname: string): seq[Point] =
  ## {{x, y}, {x, y}...}, {{x=, y=}...} ou {x1, y1, x2, y2...}.
  let items = listItems(v)
  if items.len > 0 and items[0].kind == vkTable:
    for p in items:
      if p.kind != vkTable: rtError(fname & " : points attendus")
      var ok: bool
      if p.t.rawLen >= 2:
        result.add (toFloat(p.t.rawGet(intV(1)), ok), toFloat(p.t.rawGet(intV(2)), ok))
      else:
        result.add (p.t.optField("x", 0.0), p.t.optField("y", 0.0))
  else:
    let f = L.toFloats(v, fname)
    if f.len mod 2 != 0: rtError(fname & " : nombre pair de coordonnées attendu")
    var i = 0
    while i + 1 < f.len:
      result.add (float(f[i]), float(f[i + 1]))
      i += 2

proc checkToile(L: Interp, a: seq[Value], fname: string): Canvas =
  let t = checkUser[LToile](L, a, 1, fname, "toile")
  if t.fini: rtError("toile déjà terminée")
  t.c

proc toileV(c: Canvas): Value =
  if classeToile.isNil:
    let cl = newClasse("toile")
    classeToile = cl
    let m = cl.methodes
    m.fn "rectangle", proc (L: Interp, a: seq[Value]): seq[Value] =
      let c = L.checkToile(a, "rectangle")
      c.fillRect(L.checkNum(a, 2, "rectangle"), L.checkNum(a, 3, "rectangle"),
                 L.checkNum(a, 4, "rectangle"), L.checkNum(a, 5, "rectangle"), L.couleurDe(arg(a, 6)))
      @[a[0]]
    m.fn "cercle", proc (L: Interp, a: seq[Value]): seq[Value] =
      let c = L.checkToile(a, "cercle")
      c.fillCircle(L.checkNum(a, 2, "cercle"), L.checkNum(a, 3, "cercle"),
                   L.checkNum(a, 4, "cercle"), L.couleurDe(arg(a, 5)))
      @[a[0]]
    m.fn "ellipse", proc (L: Interp, a: seq[Value]): seq[Value] =
      let c = L.checkToile(a, "ellipse")
      c.fillPolygon(ellipsePoints(L.checkNum(a, 2, "ellipse"), L.checkNum(a, 3, "ellipse"),
                                  L.checkNum(a, 4, "ellipse"), L.checkNum(a, 5, "ellipse")),
                    L.couleurDe(arg(a, 6)))
      @[a[0]]
    m.fn "polygone", proc (L: Interp, a: seq[Value]): seq[Value] =
      let c = L.checkToile(a, "polygone")
      let pts = L.points(arg(a, 2), "polygone")
      if pts.len >= 3: c.fillPolygon(pts, L.couleurDe(arg(a, 3)))
      @[a[0]]
    m.fn "ligne", proc (L: Interp, a: seq[Value]): seq[Value] =
      let c = L.checkToile(a, "ligne")
      c.drawLine(L.checkNum(a, 2, "ligne"), L.checkNum(a, 3, "ligne"), L.checkNum(a, 4, "ligne"),
                 L.checkNum(a, 5, "ligne"), L.optNum(a, 6, "ligne", 1.0), L.couleurDe(arg(a, 7)))
      @[a[0]]
    m.fn "polyligne", proc (L: Interp, a: seq[Value]): seq[Value] =
      let c = L.checkToile(a, "polyligne")
      let pts = L.points(arg(a, 2), "polyligne")
      if pts.len >= 2:
        c.strokePolyline(pts, L.optNum(a, 3, "polyligne", 1.0), L.couleurDe(arg(a, 4)), optBool(a, 5, false))
      @[a[0]]
    m.fn "terminer", proc (L: Interp, a: seq[Value]): seq[Value] =
      let t = checkUser[LToile](L, a, 1, "terminer", "toile")
      if t.fini: rtError("toile déjà terminée")
      t.fini = true
      @[imageV(t.c.finish())]
    cl.getter "largeur", proc (L: Interp, u: LUser): Value = intV(LToile(u).c.img.width)
    cl.getter "hauteur", proc (L: Interp, u: LUser): Value = intV(LToile(u).c.img.height)
  classeToile.enveloppe(LToile(c: c))

proc openDessin(L: Interp): Value =
  let m = newLib()
  m.fn "svg", proc (L: Interp, a: seq[Value]): seq[Value] =
    let code = L.checkStr(a, 1, "svg")
    var img: Image
    protege "svg":
      img = renderSvg(code, int(L.optInt(a, 2, "svg", 0)), int(L.optInt(a, 3, "svg", 0)),
                      L.couleurDe(arg(a, 4), rgb(255, 255, 255)))
    @[imageV(img)]
  m.fn "image", proc (L: Interp, a: seq[Value]): seq[Value] =
    let w = int(L.checkInt(a, 1, "image"))
    let h = int(L.checkInt(a, 2, "image"))
    if w <= 0 or h <= 0 or w > 20000 or h > 20000: rtError("image : dimensions invalides")
    @[imageV(newImage(w, h, L.couleurDe(arg(a, 3), rgb(255, 255, 255))))]
  m.fn "toile", proc (L: Interp, a: seq[Value]): seq[Value] =
    let w = int(L.checkInt(a, 1, "toile"))
    let h = int(L.checkInt(a, 2, "toile"))
    if w <= 0 or h <= 0 or w > 10000 or h > 10000: rtError("toile : dimensions invalides")
    @[toileV(newCanvas(w, h, L.couleurDe(arg(a, 3), rgb(255, 255, 255)),
                       int(L.optInt(a, 4, "toile", 3))))]
  m.fn "lire", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## Lit une image BMP, PPM ou PNG.
    let p = L.checkStr(a, 1, "lire")
    var img: Image
    protege "lire":
      case p.splitFile.ext.toLowerAscii
      of ".bmp": img = readBmp(p)
      of ".ppm", ".pnm": img = readPpm(p)
      of ".png": img = decodePng(readFile(p))
      of ".jpg", ".jpeg", ".gif", ".jfif":
        img = depuisRgba(imagedecode.decodeImageFile(p))
      else: raise newException(IOError, "format non pris en charge (bmp, ppm, png, jpeg, gif) : " & p)
    if img.isNil: rtError("lire : image illisible : " & p)
    @[imageV(img)]
  m.fn "preparer", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## preparer(img, {largeur, hauteur, luminosite, contraste, gamma, inverser, nettete,
    ##   methode, seuil, serpentin}) : {largeur, hauteur, valeurs (0..255 par pixel), image}
    let li = checkUser[LImage](L, a, 1, "preparer", "image")
    let o = if arg(a, 2).kind == vkTable: a[1].t else: nil
    let src = li.img
    let w = max(1, optField(o, "largeur", src.width))
    let h = max(1, optField(o, "hauteur", src.height))
    if w.int64 * h.int64 > 40_000_000: rtError("preparer : image trop grande")
    let methode = optField(o, "methode", "niveaux").toLowerAscii
    var px: seq[uint8]
    L.blocking:
      px = preparer(src, w, h, optField(o, "luminosite", 0.0), optField(o, "contraste", 0.0),
                    optField(o, "gamma", 1.0), optField(o, "inverser", false), optField(o, "nettete", 0.0),
                    methode, optField(o, "seuil", 128), optField(o, "serpentin", true))
    let vals = newLTable()
    vals.arr.setLen(px.len)
    let img = Image(width: w, height: h, pixels: newSeq[uint8](w * h * 3))
    for i, v in px:
      vals.arr[i] = intV(int(v))
      let c = 255'u8 - v
      img.pixels[3*i] = c; img.pixels[3*i+1] = c; img.pixels[3*i+2] = c
    @[record({"largeur": intV(w), "hauteur": intV(h), "valeurs": tableV(vals), "image": imageV(img)})]
  m.fn "extrairesvg", proc (L: Interp, a: seq[Value]): seq[Value] =
    let s = extractSvg(L.checkStr(a, 1, "extrairesvg"))
    @[(if s.len == 0: nilV else: strV(s))]
  m.fn "taillesvg", proc (L: Interp, a: seq[Value]): seq[Value] =
    let (w, h) = svgSize(L.checkStr(a, 1, "taillesvg"))
    @[record({"largeur": numV(w), "hauteur": numV(h)})]
  m.fn "couleur", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## Couleur {r=, g=, b=, a=} à partir d'un texte ou de composantes.
    var c: Color
    if arg(a, 1).kind in {vkInt, vkNum}:
      c = rgb(int(L.checkInt(a, 1, "couleur")), int(L.checkInt(a, 2, "couleur")),
              int(L.checkInt(a, 3, "couleur")), L.optNum(a, 4, "couleur", 1.0))
    else:
      c = L.couleurDe(arg(a, 1))
    @[record({"r": intV(int(c.r * 255 + 0.5)), "g": intV(int(c.g * 255 + 0.5)),
              "b": intV(int(c.b * 255 + 0.5)), "a": numV(float(c.a))})]
  tableV(m)

registerPackage PackageDef(name: "dessin", open: openDessin,
  description: "Images BMP/PPM/PNG, rendu SVG et dessin vectoriel",
  docs: docs("dessin", [
    "dessin.svg(code[, largeur, hauteur, fond])", "Rastérise un dessin SVG ; renvoie une image.",
    "dessin.image(largeur, hauteur[, fond])", "Image unie.",
    "dessin.toile(largeur, hauteur[, fond, lissage=3])", "Surface de dessin anticrénelée.",
    "dessin.lire(chemin)", "Lit une image BMP, PPM, PNG, JPEG ou GIF.",
    "dessin.préparer(img, {largeur, hauteur, luminosité=0, contraste=0, gamma=1, inverser=faux, netteté=0, méthode=\"niveaux\", seuil=128, serpentin=vrai})", "Prépare une image pour la gravure laser : redimensionne (moyenne de zone), règle luminosité et contraste (-100..100), gamma, netteté, puis trame. Méthodes : niveaux (gris), seuil, floyd, atkinson, jarvis, stucki, sierra, ordonné (Bayer 8×8), demiton. Renvoie {largeur, hauteur, valeurs (liste ligne par ligne : 0 rien, 255 puissance maximale), image (aperçu)}.",
    "dessin.extrairesvg(texte)", "Code SVG contenu dans un texte (réponse d'un modèle) ou nul.",
    "dessin.taillesvg(code)", "Dimensions déclarées d'un SVG : {largeur=, hauteur=}.",
    "dessin.couleur(texte | r, g, b[, a])", "Couleur sous forme de table {r=, g=, b=, a=}.",
    "t:rectangle(x, y, largeur, hauteur, couleur)", "Rectangle plein.",
    "t:cercle(cx, cy, rayon, couleur)", "Disque.",
    "t:ellipse(cx, cy, rx, ry, couleur)", "Ellipse pleine.",
    "t:polygone(points, couleur)", "Polygone plein ; points : {{x, y}, ...}.",
    "t:ligne(x0, y0, x1, y1, épaisseur, couleur)", "Segment.",
    "t:polyligne(points, épaisseur, couleur[, fermée])", "Ligne brisée.",
    "t:terminer()", "Termine le dessin et renvoie l'image.",
    "img:enregistrer(chemin)", "Enregistre selon l'extension (.bmp ou .ppm).",
    "img:enregistrerbmp(chemin)", "Enregistre en BMP.",
    "img:enregistrerppm(chemin)", "Enregistre en PPM.",
    "img:pixel(x, y)", "Couleur d'un pixel : {r=, g=, b=}.",
    "img:fixerpixel(x, y, couleur)", "Colore un pixel.",
    "img:décrire([largeur])", "Description textuelle (couleurs, aperçu en caractères) ; propriétés largeur, hauteur."]))
