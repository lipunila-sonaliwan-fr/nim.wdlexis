# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet vision : dessin sur une image RVB (squelette des mains, calque de
#   l'application) : traits et cercles lissés, rectangles et polygones, texte accentué.

import std/[math, base64, unicode, algorithm, strutils]
import police
from ../../nimllm/image import Image

type
  Couleur* = tuple[r, g, b: int]
  GenreElement* = enum gePolyligne, geCercle, geRectangle, geTexte, gePolygone
  Element* = object
    ## élément du calque ; coordonnées normalisées (0..1)
    genre*: GenreElement
    points*: seq[(float, float)]
    couleur*, fond*: Couleur
    avecFond*, plein*, fermee*: bool
    epaisseur*, rayon*, taille*, opacite*: float
    texte*: string

const
  Liaisons* = [(0, 1), (1, 2), (2, 3), (3, 4), (0, 5), (5, 6), (6, 7), (7, 8), (5, 9), (9, 10), (10, 11),
               (11, 12), (9, 13), (13, 14), (14, 15), (15, 16), (13, 17), (17, 18), (18, 19), (19, 20), (0, 17)]
  CouleursDoigts: array[5, Couleur] = [(255, 200, 80), (120, 230, 90), (80, 200, 255), (200, 120, 255), (255, 140, 200)]

var alphaPolice {.threadvar.}: string

proc couleurDe*(s: string, def: Couleur = (255, 255, 255)): Couleur =
  ## "#RRGGBB"
  if s.len == 7 and s[0] == '#':
    try:
      return (int(fromHex[uint8](s[1 .. 2])), int(fromHex[uint8](s[3 .. 4])), int(fromHex[uint8](s[5 .. 6])))
    except ValueError: discard
  def

proc fondre(img: Image, x, y: int, c: Couleur, a: float) {.inline.} =
  if a <= 0 or x < 0 or y < 0 or x >= img.width or y >= img.height: return
  let k = 3 * (y * img.width + x)
  let al = min(1.0, a)
  img.pixels[k] = uint8(img.pixels[k].float * (1 - al) + c.r.float * al)
  img.pixels[k + 1] = uint8(img.pixels[k + 1].float * (1 - al) + c.g.float * al)
  img.pixels[k + 2] = uint8(img.pixels[k + 2].float * (1 - al) + c.b.float * al)

proc trait*(img: Image, x0, y0, x1, y1, ep: float, c: Couleur, opacite = 1.0) =
  ## segment épais à bouts ronds, lissé (distance au segment)
  let r = max(0.5, ep / 2)
  let xa = int(floor(min(x0, x1) - r - 1))
  let xb = int(ceil(max(x0, x1) + r + 1))
  let ya = int(floor(min(y0, y1) - r - 1))
  let yb = int(ceil(max(y0, y1) + r + 1))
  let dx = x1 - x0
  let dy = y1 - y0
  let l2 = dx * dx + dy * dy
  for y in max(0, ya) .. min(img.height - 1, yb):
    for x in max(0, xa) .. min(img.width - 1, xb):
      let px = x.float + 0.5
      let py = y.float + 0.5
      var t = if l2 > 0: ((px - x0) * dx + (py - y0) * dy) / l2 else: 0.0
      t = clamp(t, 0.0, 1.0)
      let ex = px - (x0 + t * dx)
      let ey = py - (y0 + t * dy)
      let d = sqrt(ex * ex + ey * ey)
      let a = clamp(r + 0.5 - d, 0.0, 1.0)
      if a > 0: img.fondre(x, y, c, a * opacite)

proc disque*(img: Image, cx, cy, r: float, c: Couleur, plein = true, ep = 2.0) =
  let xa = int(floor(cx - r - ep - 1))
  let xb = int(ceil(cx + r + ep + 1))
  let ya = int(floor(cy - r - ep - 1))
  let yb = int(ceil(cy + r + ep + 1))
  for y in max(0, ya) .. min(img.height - 1, yb):
    for x in max(0, xa) .. min(img.width - 1, xb):
      let d = sqrt((x.float + 0.5 - cx) ^ 2 + (y.float + 0.5 - cy) ^ 2)
      let a = if plein: clamp(r + 0.5 - d, 0.0, 1.0)
              else: clamp(ep / 2 + 0.5 - abs(d - r), 0.0, 1.0)
      if a > 0: img.fondre(x, y, c, a)

proc pave*(img: Image, x0, y0, x1, y1: float, c: Couleur, opacite = 1.0) =
  for y in max(0, int(min(y0, y1))) .. min(img.height - 1, int(max(y0, y1))):
    for x in max(0, int(min(x0, x1))) .. min(img.width - 1, int(max(x0, x1))):
      img.fondre(x, y, c, opacite)

proc polygone*(img: Image, pts: seq[(float, float)], c: Couleur, opacite = 1.0) =
  ## remplissage pair-impair, 4 sous-lignes par pixel (bords adoucis verticalement)
  if pts.len < 3: return
  var ya = Inf
  var yb = -Inf
  for p in pts:
    ya = min(ya, p[1])
    yb = max(yb, p[1])
  let largeur = img.width
  var couv = newSeq[float](largeur)
  for y in max(0, int(floor(ya))) .. min(img.height - 1, int(ceil(yb))):
    for i in 0 ..< largeur: couv[i] = 0
    for s in 0 .. 3:
      let fy = y.float + (s.float + 0.5) / 4
      var xs: seq[float]
      for i in 0 ..< pts.len:
        let (ax, ay) = pts[i]
        let (bx, by) = pts[(i + 1) mod pts.len]
        if (ay <= fy and by > fy) or (by <= fy and ay > fy):
          xs.add ax + (fy - ay) * (bx - ax) / (by - ay)
      xs.sort()
      var k = 0
      while k + 1 < xs.len:
        let xa = max(0.0, xs[k])
        let xb = min(largeur.float, xs[k + 1])
        var x = int(floor(xa))
        while x.float < xb and x < largeur:
          let couvre = min(xb, x.float + 1) - max(xa, x.float)
          if couvre > 0: couv[x] += couvre / 4
          inc x
        k += 2
    for x in 0 ..< largeur:
      if couv[x] > 0: img.fondre(x, y, c, couv[x] * opacite)

proc glyphe(cp: int): int =
  var a = 0
  var b = Glyphes.high
  while a <= b:
    let m = (a + b) div 2
    if Glyphes[m][0] == cp: return m
    if Glyphes[m][0] < cp: a = m + 1 else: b = m - 1
  -1

proc largeurTexte*(s: string, taille: float): float =
  let k = taille / 15.0
  for r in s.runes:
    var g = glyphe(int(r))
    if g < 0: g = glyphe(int('?'))
    result += Glyphes[g][6].float * k

proc texte*(img: Image, s: string, x, ybas: float, taille: float, c: Couleur, fond: Couleur, avecFond: bool) =
  ## texte dont le coin bas gauche est en (x, ybas), mis à l'échelle de la police intégrée
  if alphaPolice.len == 0: alphaPolice = decode(AlphaPolice)
  let k = taille / 15.0
  let h = HauteurPolice.float * k
  let w = largeurTexte(s, taille)
  var x0 = clamp(x, 0.0, max(0.0, img.width.float - w - 8))
  var y0 = clamp(ybas - h - 6, 0.0, max(0.0, img.height.float - h - 6))
  if avecFond: img.pave(x0, y0, x0 + w + 8, y0 + h + 6, fond, 0.7)
  var cx = x0 + 4
  let cy = y0 + 3
  for r in s.runes:
    var g = glyphe(int(r))
    if g < 0: g = glyphe(int('?'))
    let e = Glyphes[g]
    let gw = e[2].int
    let gh = e[3].int
    if gw > 0 and gh > 0:
      # échantillonnage bilinéaire du glyphe mis à l'échelle
      let ox = cx + e[4].float * k
      let oy = cy + e[5].float * k
      for yy in 0 ..< int(ceil(gh.float * k)):
        for xx in 0 ..< int(ceil(gw.float * k)):
          let u = (xx.float + 0.5) / k - 0.5
          let v = (yy.float + 0.5) / k - 0.5
          let u0 = int(floor(u))
          let v0 = int(floor(v))
          var a = 0.0
          for (du, dv) in [(0, 0), (1, 0), (0, 1), (1, 1)]:
            let uu = u0 + du
            let vv = v0 + dv
            if uu >= 0 and vv >= 0 and uu < gw and vv < gh:
              let wgt = (if du == 0: 1 - (u - u0.float) else: u - u0.float) * (if dv == 0: 1 - (v - v0.float) else: v - v0.float)
              a += wgt * ord(alphaPolice[e[1].int + vv * gw + uu]).float / 255
          if a > 0: img.fondre(int(ox) + xx, int(oy) + yy, c, a)
    cx += e[6].float * k

proc squelette*(img: Image, pts: openArray[(float, float)]) =
  ## squelette d'une main : 21 points en pixels de l'image
  let ep = max(2.0, img.width.float / 320)
  for (a, b) in Liaisons:
    let doigt = if b <= 4: 0 else: min(4, (b - 1) div 4)
    let c: Couleur = if (a == 0 and b == 17) or (a in [5, 9, 13] and b in [9, 13, 17]): (220, 220, 220) else: CouleursDoigts[doigt]
    img.trait(pts[a][0], pts[a][1], pts[b][0], pts[b][1], ep, c)
  for i, p in pts:
    let r = if i mod 4 == 0: ep * 1.6 else: ep * 1.2
    img.disque(p[0], p[1], r + 1, (40, 40, 40))
    img.disque(p[0], p[1], r, (255, 255, 255))

proc dessiner*(img: Image, el: Element) =
  let w = img.width.float
  let h = img.height.float
  var pts: seq[(float, float)]
  for p in el.points: pts.add (p[0] * w, p[1] * h)
  case el.genre
  of gePolyligne:
    for i in 1 ..< pts.len:
      img.trait(pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], el.epaisseur, el.couleur, el.opacite)
    if el.fermee and pts.len > 2:
      img.trait(pts[^1][0], pts[^1][1], pts[0][0], pts[0][1], el.epaisseur, el.couleur, el.opacite)
  of geCercle:
    if pts.len > 0: img.disque(pts[0][0], pts[0][1], el.rayon, el.couleur, el.plein, el.epaisseur)
  of geRectangle:
    if pts.len > 1:
      if el.plein: img.pave(pts[0][0], pts[0][1], pts[1][0], pts[1][1], el.couleur, el.opacite)
      else:
        let (x0, y0) = pts[0]
        let (x1, y1) = pts[1]
        for (a, b, c, d) in [(x0, y0, x1, y0), (x1, y0, x1, y1), (x1, y1, x0, y1), (x0, y1, x0, y0)]:
          img.trait(a, b, c, d, el.epaisseur, el.couleur)
  of gePolygone:
    img.polygone(pts, el.couleur, el.opacite)
  of geTexte:
    if pts.len > 0: img.texte(el.texte, pts[0][0], pts[0][1], el.taille, el.couleur, el.fond, el.avecFond)

proc redimensionner*(img: Image, w, h: int): Image =
  ## bilinéaire (moyenne de 2 x 2 pour les fortes réductions)
  if w == img.width and h == img.height: return img
  result = Image(width: w, height: h, pixels: newSeq[uint8](w * h * 3))
  let sx = img.width.float / w.float
  let sy = img.height.float / h.float
  for y in 0 ..< h:
    let fy = clamp((y.float + 0.5) * sy - 0.5, 0.0, img.height.float - 1)
    let y0 = int(fy)
    let y1 = min(y0 + 1, img.height - 1)
    let ty = fy - y0.float
    for x in 0 ..< w:
      let fx = clamp((x.float + 0.5) * sx - 0.5, 0.0, img.width.float - 1)
      let x0 = int(fx)
      let x1 = min(x0 + 1, img.width - 1)
      let tx = fx - x0.float
      for c in 0 .. 2:
        let a = img.pixels[3 * (y0 * img.width + x0) + c].float
        let b = img.pixels[3 * (y0 * img.width + x1) + c].float
        let cc = img.pixels[3 * (y1 * img.width + x0) + c].float
        let d = img.pixels[3 * (y1 * img.width + x1) + c].float
        result.pixels[3 * (y * w + x) + c] = uint8((a * (1 - tx) + b * tx) * (1 - ty) + (cc * (1 - tx) + d * tx) * ty)

proc miroir*(img: Image) =
  ## retourne l'image horizontalement (sur place)
  let w = img.width
  for y in 0 ..< img.height:
    var a = y * w
    var b = y * w + w - 1
    while a < b:
      for c in 0 .. 2:
        swap(img.pixels[3 * a + c], img.pixels[3 * b + c])
      inc a
      dec b

proc copie*(img: Image): Image =
  Image(width: img.width, height: img.height, pixels: img.pixels)
