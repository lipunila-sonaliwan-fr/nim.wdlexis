# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdgui - scène vectorielle : modèle de formes, lecture et écriture SVG, mise en page
#   du texte et rendu anticrénelé (RGBA).
#
# * Formes : rectangle (coins arrondis), ellipse, ligne (flèches), chemin (sous-chemins,
#   segments droits ou de Bézier cubiques, règle pair-impair), texte (boîte, retour à la
#   ligne, alignement, interligne), image (PNG, JPEG, BMP ou SVG imbriqué). Remplissage
#   uni ou dégradé linéaire, contour (épaisseur, pointillés), opacité, rotation, calque,
#   groupe, nom, données libres (data-*), verrou, visibilité.
# * SVG : lecture d'un sous-ensemble large (g, transform, style, rect, circle, ellipse,
#   line, polyline, polygon, path M/L/H/V/C/S/Q/T/A/Z, text/tspan, image, linearGradient)
#   et écriture d'un SVG standard, propre et compact (calques en <g>, groupes, dégradés et
#   marqueurs en <defs>, nombres arrondis).
# * Rendu : couverture analytique par lignes de balayage (4 sous-lignes, couverture
#   horizontale exacte), composition « over » prémultipliée, texte par SDL3_ttf (Poppins,
#   Lora, DejaVu Sans Mono, Go Noto), images rééchantillonnées (bilinéaire).
#
# Le module ne dépend d'aucun contrôle : la toile (vcanvas), la vue Markdown, le paquet
# dessin (vignettes, vectorisation) et le paquet publication (PDF) l'utilisent.

import std/[strutils, math, tables, algorithm, os, locks, sets, base64, sequtils, times, unicode, typedthreads, cpuinfo]
import ../sdl3, ../wdgpath
import ../ide/[imagedecode, imagepure]

type
  VColor* = object
    r*, g*, b*, a*: float          # 0..1, alpha non prémultiplié

  VPt* = object
    x*, y*: float                  # nœud (coordonnées de la scène)
    ix*, iy*: float                # poignée d'entrée, relative au nœud
    ox*, oy*: float                # poignée de sortie, relative au nœud
    smooth*: bool                  # poignées liées (nœud lissé)

  VSub* = object
    pts*: seq[VPt]
    closed*: bool

  VKind* = enum
    vkRect = "rectangle", vkEllipse = "ellipse", vkLine = "ligne", vkPath = "chemin",
    vkText = "texte", vkImage = "image"

  VShape* = ref object
    id*, name*: string
    kind*: VKind
    x*, y*, w*, h*: float          # boîte (rectangle, ellipse, texte, image)
    rx*: float                     # rayon des coins (rectangle)
    subs*: seq[VSub]               # ligne (2 nœuds) et chemin
    evenOdd*: bool
    fill*, stroke*: string         # couleur CSS, "none", ou « linear(angle,#c1,#c2) »
    strokeWidth*, opacity*: float
    dash*: string                  # « 6,4 » ; "" : trait continu
    arrowStart*, arrowEnd*: bool
    text*, font*: string
    fontSize*, lineHeight*: float  # lineHeight : facteur (1,25)
    bold*, italic*: bool
    align*: string                 # gauche | centre | droite
    href*: string                  # image : chemin (absolu, ou relatif à scene.base)
    rotation*: float               # degrés, autour du centre de la boîte
    layer*, group*, data*: string
    locked*, hidden*: bool
    shadow*: bool                  # ombre portée douce

  VLayer* = object
    name*: string
    visible*, locked*: bool

  VScene* = ref object
    width*, height*: float
    background*: string            # "" : transparent
    shapes*: seq[VShape]
    layers*: seq[VLayer]
    base*: string                  # dossier des images relatives
    version*: int

  Affine* = array[6, float]        # a b c d e f (x' = a x + c y + e ; y' = b x + d y + f)

  FPoint* = tuple[x, y: float]

  Raster* = object
    w*, h*: int
    px*: seq[float32]              # RVBA prémultiplié

  PaintKind = enum pkSolid, pkLinear
  Paint = object
    kind: PaintKind
    c1, c2: VColor
    x1, y1, x2, y2: float          # extrémités du dégradé (pixels de la sortie)
    opacity: float

type SurfView = object      # début de la structure SDL_Surface de SDL3
  flags, format: uint32
  w, h, pitch: cint
  pixels: pointer

const Identity*: Affine = [1.0, 0, 0, 1, 0, 0]

#
# couleurs
#

const NamedColors = {
  "black": 0x000000, "white": 0xffffff, "red": 0xff0000, "green": 0x008000, "lime": 0x00ff00,
  "blue": 0x0000ff, "yellow": 0xffff00, "cyan": 0x00ffff, "aqua": 0x00ffff, "magenta": 0xff00ff,
  "fuchsia": 0xff00ff, "gray": 0x808080, "grey": 0x808080, "silver": 0xc0c0c0, "maroon": 0x800000,
  "olive": 0x808000, "purple": 0x800080, "teal": 0x008080, "navy": 0x000080, "orange": 0xffa500,
  "pink": 0xffc0cb, "brown": 0xa52a2a, "gold": 0xffd700, "skyblue": 0x87ceeb, "lightblue": 0xadd8e6,
  "darkblue": 0x00008b, "darkgreen": 0x006400, "lightgreen": 0x90ee90, "lightgray": 0xd3d3d3,
  "lightgrey": 0xd3d3d3, "darkgray": 0xa9a9a9, "darkgrey": 0xa9a9a9, "beige": 0xf5f5dc,
  "violet": 0xee82ee, "indigo": 0x4b0082, "coral": 0xff7f50, "salmon": 0xfa8072, "crimson": 0xdc143c,
  "khaki": 0xf0e68c, "turquoise": 0x40e0d0, "tomato": 0xff6347, "orangered": 0xff4500,
  "steelblue": 0x4682b4, "royalblue": 0x4169e1, "midnightblue": 0x191970, "seagreen": 0x2e8b57,
  "darkred": 0x8b0000, "lavender": 0xe6e6fa, "ivory": 0xfffff0, "dodgerblue": 0x1e90ff,
  "hotpink": 0xff69b4, "slategray": 0x708090, "whitesmoke": 0xf5f5f5, "darkorange": 0xff8c00,
  "deepskyblue": 0x00bfff, "firebrick": 0xb22222, "goldenrod": 0xdaa520, "dimgray": 0x696969,
  "chocolate": 0xd2691e, "tan": 0xd2b48c, "plum": 0xdda0dd, "orchid": 0xda70d6, "wheat": 0xf5deb3}.toTable

proc parseColor*(s: string, ok: var bool): VColor =
  ## Couleur CSS : #rgb, #rrggbb, #rrggbbaa, rgb(), rgba(), nom ; ok = faux si "none"
  ## ou illisible.
  ok = false
  var t = s.strip.toLowerAscii
  if t.len == 0 or t in ["none", "transparent"]: return
  if t == "currentcolor": t = "black"
  if t[0] == '#':
    var h = t[1 .. ^1]
    if h.len in [3, 4]:
      var e = ""
      for ch in h: e.add ch; e.add ch
      h = e
    if h.len notin [6, 8]: return
    try:
      let v = parseHexInt(h[0 .. 5])
      result = VColor(r: float((v shr 16) and 255) / 255, g: float((v shr 8) and 255) / 255,
                      b: float(v and 255) / 255, a: 1)
      if h.len == 8: result.a = float(parseHexInt(h[6 .. 7])) / 255
      ok = true
    except ValueError: discard
    return
  if t.startsWith("rgb"):
    let a = t.find('(')
    let b = t.rfind(')')
    if a < 0 or b < a: return
    let parts = t[a + 1 ..< b].replace("/", ",").replace(" ", ",").split(',')
    var nums: seq[float]
    for p in parts:
      let q = p.strip
      if q.len == 0: continue
      try:
        if q.endsWith("%"): nums.add parseFloat(q[0 .. ^2]) * 2.55
        else: nums.add parseFloat(q)
      except ValueError: return
    if nums.len < 3: return
    result = VColor(r: clamp(nums[0] / 255, 0, 1), g: clamp(nums[1] / 255, 0, 1), b: clamp(nums[2] / 255, 0, 1), a: 1)
    if nums.len >= 4: result.a = clamp((if nums[3] > 1: nums[3] / 255 else: nums[3]), 0, 1)
    ok = true
    return
  if NamedColors.hasKey(t):
    let v = NamedColors[t]
    result = VColor(r: float((v shr 16) and 255) / 255, g: float((v shr 8) and 255) / 255,
                    b: float(v and 255) / 255, a: 1)
    ok = true

proc parseColor*(s: string): VColor =
  var ok: bool
  result = parseColor(s, ok)

proc hexColor*(c: VColor): string =
  proc h2(v: float): string = toHex(int(round(clamp(v, 0, 1) * 255)), 2).toLowerAscii
  result = "#" & h2(c.r) & h2(c.g) & h2(c.b)
  if c.a < 0.999: result &= h2(c.a)

type Gradient* = object
  angle*: float
  c1*, c2*: VColor

proc parseGradient*(s: string, g: var Gradient): bool =
  ## « linear(angle,#c1,#c2) » (angle en degrés : 0 = de gauche à droite, 90 = de haut en bas).
  let t = s.strip.toLowerAscii
  if not t.startsWith("linear(") or not t.endsWith(")"): return false
  let parts = t[7 .. ^2].split(',')
  if parts.len < 3: return false
  try: g.angle = parseFloat(parts[0].strip)
  except ValueError: return false
  var ok1, ok2: bool
  g.c1 = parseColor(parts[1], ok1)
  g.c2 = parseColor(parts[2 .. ^1].join(","), ok2)
  ok1 and ok2

proc paintVisible(s: string): bool =
  var g: Gradient
  if parseGradient(s, g): return true
  var ok: bool
  discard parseColor(s, ok)
  ok

#
# affinités
#

proc mul*(m, n: Affine): Affine =
  ## m ∘ n : applique n puis m.
  [m[0]*n[0] + m[2]*n[1], m[1]*n[0] + m[3]*n[1],
   m[0]*n[2] + m[2]*n[3], m[1]*n[2] + m[3]*n[3],
   m[0]*n[4] + m[2]*n[5] + m[4], m[1]*n[4] + m[3]*n[5] + m[5]]

proc apply*(m: Affine, x, y: float): FPoint {.inline.} =
  (m[0]*x + m[2]*y + m[4], m[1]*x + m[3]*y + m[5])

proc applyVec(m: Affine, x, y: float): FPoint {.inline.} = (m[0]*x + m[2]*y, m[1]*x + m[3]*y)

proc translateM*(x, y: float): Affine = [1.0, 0, 0, 1, x, y]
proc scaleM*(sx, sy: float): Affine = [sx, 0, 0, sy, 0, 0]
proc rotateM*(deg: float, cx = 0.0, cy = 0.0): Affine =
  let a = degToRad(deg)
  let r: Affine = [cos(a), sin(a), -sin(a), cos(a), 0, 0]
  mul(translateM(cx, cy), mul(r, translateM(-cx, -cy)))

proc invert*(m: Affine): Affine =
  let det = m[0]*m[3] - m[1]*m[2]
  if abs(det) < 1e-12: return Identity
  let a = m[3] / det
  let b = -m[1] / det
  let c = -m[2] / det
  let d = m[0] / det
  [a, b, c, d, -(a*m[4] + c*m[5]), -(b*m[4] + d*m[5])]

proc scaleOf*(m: Affine): float = sqrt(abs(m[0]*m[3] - m[1]*m[2]))

#
# formes : création
#

var idCounter {.global.}: int
var idLock: Lock
initLock(idLock)

proc newId*(prefix = "f"): string =
  {.cast(gcsafe).}:
    withLock idLock:
      inc idCounter
      result = prefix & $idCounter & "_" & toHex(int(epochTime() * 1000) and 0xFFFFFF, 6).toLowerAscii

proc newShape*(kind: VKind, id = ""): VShape =
  VShape(id: (if id.len > 0: id else: newId()), kind: kind, fill: "#4f7cff", stroke: "none",
         strokeWidth: 2, opacity: 1, font: "Poppins", fontSize: 24, lineHeight: 1.25,
         align: "gauche", layer: "")

proc newScene*(w = 800.0, h = 600.0): VScene =
  VScene(width: w, height: h, layers: @[VLayer(name: "Calque 1", visible: true)])

proc clone*(s: VShape): VShape =
  new(result)
  result[] = s[]

proc cloneScene*(sc: VScene): VScene =
  result = VScene(width: sc.width, height: sc.height, background: sc.background, layers: sc.layers,
                  base: sc.base, version: sc.version)
  for s in sc.shapes: result.shapes.add s.clone

proc findShape*(sc: VScene, id: string): VShape =
  for s in sc.shapes:
    if s.id == id: return s

proc layerOf*(sc: VScene, name: string): int =
  for i, l in sc.layers:
    if l.name == name: return i
  -1

proc ensureLayer*(sc: VScene, name: string) =
  if name.len > 0 and sc.layerOf(name) < 0: sc.layers.add VLayer(name: name, visible: true)

proc layerVisible*(sc: VScene, s: VShape): bool =
  if s.hidden: return false
  let i = sc.layerOf(s.layer)
  i < 0 or sc.layers[i].visible

proc layerLocked*(sc: VScene, s: VShape): bool =
  if s.locked: return true
  let i = sc.layerOf(s.layer)
  i >= 0 and sc.layers[i].locked

#
# géométrie des chemins
#

proc cubicPt(p0, p1, p2, p3: FPoint, t: float): FPoint {.inline.} =
  let u = 1 - t
  (u*u*u*p0.x + 3*u*u*t*p1.x + 3*u*t*t*p2.x + t*t*t*p3.x,
   u*u*u*p0.y + 3*u*u*t*p1.y + 3*u*t*t*p2.y + t*t*t*p3.y)

proc hasHandles(a, b: VPt): bool {.inline.} =
  a.ox != 0 or a.oy != 0 or b.ix != 0 or b.iy != 0

proc flattenSub*(sub: VSub, m: Affine, tol = 0.25): seq[FPoint] =
  ## Points du sous-chemin transformés par m (courbes subdivisées selon leur taille à l'écran).
  let n = sub.pts.len
  if n == 0: return
  result.add m.apply(sub.pts[0].x, sub.pts[0].y)
  let segs = if sub.closed: n else: n - 1
  for i in 0 ..< segs:
    let a = sub.pts[i]
    let b = sub.pts[(i + 1) mod n]
    let p3 = m.apply(b.x, b.y)
    if hasHandles(a, b):
      let p0 = m.apply(a.x, a.y)
      let p1 = m.apply(a.x + a.ox, a.y + a.oy)
      let p2 = m.apply(b.x + b.ix, b.y + b.iy)
      let L = hypot(p1.x - p0.x, p1.y - p0.y) + hypot(p2.x - p1.x, p2.y - p1.y) + hypot(p3.x - p2.x, p3.y - p2.y)
      let steps = clamp(int(sqrt(L / max(tol, 0.05)) * 1.2), 2, 200)
      for k in 1 .. steps: result.add cubicPt(p0, p1, p2, p3, k.float / steps.float)
    else:
      result.add p3
  if sub.closed and result.len > 1 and result[^1] == result[0]: result.setLen(result.len - 1)

proc ellipsePts(cx, cy, rx, ry: float, m: Affine): seq[FPoint] =
  let s = scaleOf(m)
  let k = clamp(int(2 * PI * max(rx, ry) * s / 3), 24, 720)
  for i in 0 ..< k:
    let t = 2 * PI * i.float / k.float
    result.add m.apply(cx + rx * cos(t), cy + ry * sin(t))

proc roundRectPts(x, y, w, h, r0: float, m: Affine): seq[FPoint] =
  let r = clamp(r0, 0, min(w, h) / 2)
  if r <= 0.01:
    return @[m.apply(x, y), m.apply(x + w, y), m.apply(x + w, y + h), m.apply(x, y + h)]
  let s = scaleOf(m)
  let k = clamp(int(r * s / 2), 4, 64)
  proc arc(cx, cy, a0: float, res: var seq[FPoint]) =
    for i in 0 .. k:
      let t = degToRad(a0 + 90.0 * i.float / k.float)
      res.add m.apply(cx + r * cos(t), cy + r * sin(t))
  arc(x + w - r, y + r, -90, result)
  arc(x + w - r, y + h - r, 0, result)
  arc(x + r, y + h - r, 90, result)
  arc(x + r, y + r, 180, result)

proc shapeMatrix*(s: VShape): Affine =
  ## Rotation de la forme autour du centre de sa boîte.
  if s.rotation == 0 or s.kind in {vkLine, vkPath}: return Identity
  rotateM(s.rotation, s.x + s.w / 2, s.y + s.h / 2)

proc rawBounds*(s: VShape): tuple[x, y, w, h: float] =
  ## Boîte non tournée (chemins : boîte des points, courbes comprises).
  case s.kind
  of vkLine, vkPath:
    var x0 = Inf
    var y0 = Inf
    var x1 = -Inf
    var y1 = -Inf
    for sub in s.subs:
      for p in flattenSub(sub, Identity, 1.0):
        x0 = min(x0, p.x); y0 = min(y0, p.y); x1 = max(x1, p.x); y1 = max(y1, p.y)
    if x0 == Inf: return (0.0, 0.0, 0.0, 0.0)
    (x0, y0, x1 - x0, y1 - y0)
  of vkText: (s.x, s.y, abs(s.w), s.h)
  else: (s.x, s.y, s.w, s.h)

proc bounds*(s: VShape): tuple[x, y, w, h: float] =
  ## Boîte englobante dans la scène (rotation comprise).
  let b = s.rawBounds
  if s.rotation == 0 or s.kind in {vkLine, vkPath}: return b
  let m = s.shapeMatrix
  var x0 = Inf
  var y0 = Inf
  var x1 = -Inf
  var y1 = -Inf
  for (px, py) in [(b.x, b.y), (b.x + b.w, b.y), (b.x + b.w, b.y + b.h), (b.x, b.y + b.h)]:
    let p = m.apply(px, py)
    x0 = min(x0, p.x); y0 = min(y0, p.y); x1 = max(x1, p.x); y1 = max(y1, p.y)
  (x0, y0, x1 - x0, y1 - y0)

proc syncPathBox*(s: VShape) =
  if s.kind in {vkLine, vkPath}:
    let b = s.rawBounds
    s.x = b.x; s.y = b.y; s.w = b.w; s.h = b.h

proc moveShape*(s: VShape, dx, dy: float) =
  s.x += dx
  s.y += dy
  for sub in s.subs.mitems:
    for p in sub.pts.mitems:
      p.x += dx
      p.y += dy

proc scaleShape*(s: VShape, src, dst: tuple[x, y, w, h: float]) =
  ## Fait passer la forme de la boîte src à la boîte dst (redimensionnement).
  let sx = if src.w > 1e-9: dst.w / src.w else: 1.0
  let sy = if src.h > 1e-9: dst.h / src.h else: 1.0
  proc fx(x: float): float = dst.x + (x - src.x) * sx
  proc fy(y: float): float = dst.y + (y - src.y) * sy
  case s.kind
  of vkLine, vkPath:
    for sub in s.subs.mitems:
      for p in sub.pts.mitems:
        p.x = fx(p.x); p.y = fy(p.y)
        p.ix *= sx; p.iy *= sy; p.ox *= sx; p.oy *= sy
    s.syncPathBox
  else:
    let nx = fx(s.x)
    let ny = fy(s.y)
    s.w = max(1.0, (fx(s.x + s.w) - nx))
    s.h = max(1.0, (fy(s.y + s.h) - ny))
    s.x = nx
    s.y = ny

#
# polices et texte
#

type FontKey = tuple[path: string, px: int, style: int]

var fontLock: Lock
initLock(fontLock)
var fontCache {.global.}: Table[FontKey, TTF_Font]
var ttfReady {.global.}: bool
var fontDirs* {.global.}: seq[string]      # dossiers supplémentaires (polices d'un programme)

proc fontDirList(): seq[string] =
  {.cast(gcsafe).}:
    result = fontDirs
  result.add ttfDir()                       # dossier ttf ou archive ttf.7z
  result.add getAppDir() / "ttf"

proc findFont(file: string): string =
  for d in fontDirList():
    if fileExists(d / file): return d / file
  ""

var fontFileLock: Lock
initLock(fontFileLock)
var fontFileCache {.global.}: Table[string, tuple[path: string, synthBold, synthItalic: bool]]

proc fontFileUncached(family: string, bold, italic: bool): tuple[path: string, synthBold, synthItalic: bool]

proc fontFile*(family: string, bold, italic: bool): tuple[path: string, synthBold, synthItalic: bool] =
  ## Fichier de police d'une famille (Poppins, Lora, Mono, Sans) ; gras et italique
  ## simulés quand la variante manque. Résultat mis en cache (la recherche sur disque
  ## coûtait plusieurs accès au système de fichiers par texte mesuré ou dessiné).
  var nd = 0
  {.cast(gcsafe).}:
    nd = fontDirs.len
  let key = family & "|" & $bold & "|" & $italic & "|" & $nd
  {.cast(gcsafe).}:
    withLock fontFileLock:
      if fontFileCache.hasKey(key): return fontFileCache[key]
  result = fontFileUncached(family, bold, italic)
  {.cast(gcsafe).}:
    withLock fontFileLock:
      if fontFileCache.len > 256: fontFileCache.clear()
      fontFileCache[key] = result

#
# inventaire des polices : chaque fichier .ttf / .otf des dossiers de polices est décrit par
# sa table « name » (famille, style), OS/2 (graisse, gras, italique, empattements) et post
# (chasse fixe). Une famille demandée est d'abord cherchée là ; à défaut, rapprochement par nom.
#

type
  FontFace* = object
    path*: string
    family*: string        # famille (nom 1 : « Poppins Light »)
    typoFamily*: string    # famille typographique (nom 16, sinon 1 : « Poppins »)
    style*: string         # style (nom 17, sinon 2 : « Light », « Bold Italic »)
    weight*: int           # 100 .. 900
    bold*, italic*: bool
    mono*: bool            # chasse fixe
    serif*: bool           # empattements (classe PANOSE / IBM), indicatif

var faceLock: Lock
initLock(faceLock)
var faceCache {.global.}: seq[FontFace]
var faceKey {.global.}: string

proc normFamily*(s: string): string =
  for ch in s.toLowerAscii:
    if ch in {'a' .. 'z', '0' .. '9'} or ord(ch) >= 128: result.add ch

proc readFace(path: string, face: var FontFace): bool =
  ## Lit les tables utiles sans charger tout le fichier (certaines polices dépassent 10 Mo).
  var fh: File
  if not open(fh, path, fmRead): return false
  defer: close(fh)
  proc rd(fh: File, off, n: int): string =
    result = newString(n)
    if n <= 0: return ""
    fh.setFilePos(off)
    let got = fh.readBuffer(addr result[0], n)
    result.setLen(max(0, got))
  proc b16(s: string, i: int): int = (if i + 1 < s.len: (ord(s[i]) shl 8) or ord(s[i + 1]) else: 0)
  proc b32(s: string, i: int): int = (b16(s, i) shl 16) or b16(s, i + 2)
  try:
    let hd = rd(fh, 0, 12)
    if hd.len < 12: return false
    let tag = hd[0 ..< 4]
    if tag != "\x00\x01\x00\x00" and tag != "OTTO" and tag != "true": return false
    let n = b16(hd, 4)
    if n <= 0 or n > 200: return false
    let dir = rd(fh, 12, 16 * n)
    var tables: Table[string, tuple[off, len: int]]
    for k in 0 ..< n:
      let r = 16 * k
      if r + 16 > dir.len: break
      tables[dir[r ..< r + 4]] = (b32(dir, r + 8), b32(dir, r + 12))
    if not tables.hasKey("name") or not tables.hasKey("cmap"): return false
    # contours TrueType seulement : les polices CFF (.otf PostScript) s'affichent, mais le PDF
    # (FontFile2, sous-ensemble glyf / loca) ne saurait pas les incorporer
    if not tables.hasKey("glyf") or not tables.hasKey("loca"): return false
    # noms
    let nmT = tables["name"]
    let nm = rd(fh, nmT.off, min(nmT.len, 1_000_000))
    var names: array[18, string]
    var score: array[18, int]
    let cnt = b16(nm, 2)
    let strOff = b16(nm, 4)
    for k in 0 ..< cnt:
      let r = 6 + 12 * k
      if r + 12 > nm.len: break
      let plat = b16(nm, r)
      let enc = b16(nm, r + 2)
      let lang = b16(nm, r + 4)
      let id = b16(nm, r + 6)
      let ln = b16(nm, r + 8)
      let off = strOff + b16(nm, r + 10)
      if id notin [1, 2, 16, 17] or off + ln > nm.len: continue
      var s = ""
      var sc = 0
      if plat == 3 and enc in [0, 1, 10]:
        sc = (if lang == 0x409: 3 else: 2)
        var i = 0
        while i + 1 < ln:
          var cp = b16(nm, off + i)
          i += 2
          if cp >= 0xD800 and cp < 0xDC00 and i + 1 < ln:
            cp = 0x10000 + ((cp - 0xD800) shl 10) + (b16(nm, off + i) - 0xDC00)
            i += 2
          s.add Rune(cp).toUTF8
      elif plat == 0:
        sc = 2
        var i = 0
        while i + 1 < ln:
          s.add Rune(b16(nm, off + i)).toUTF8
          i += 2
      elif plat == 1 and enc == 0:
        sc = 1
        for ch in nm[off ..< off + ln]:
          if ord(ch) < 128: s.add ch
      if s.len > 0 and sc > score[id]:
        names[id] = s.strip
        score[id] = sc
    face.path = path
    face.family = (if names[1].len > 0: names[1] else: path.splitFile.name)
    face.typoFamily = (if names[16].len > 0: names[16] else: face.family)
    face.style = (if names[17].len > 0: names[17] elif names[2].len > 0: names[2] else: "Regular")
    face.weight = 400
    let st = face.style.toLowerAscii
    face.bold = "bold" in st and "semibold" notin st and "demibold" notin st
    face.italic = "italic" in st or "oblique" in st
    if tables.hasKey("OS/2"):
      let o = rd(fh, tables["OS/2"].off, 64)
      if o.len >= 64:
        face.weight = b16(o, 4)
        let fs = b16(o, 62)
        face.bold = (fs and 0x20) != 0
        face.italic = (fs and 0x01) != 0
        let ibm = ord(o[30])               # sFamilyClass (classe IBM)
        let panFam = ord(o[32])
        let panSerif = ord(o[33])
        face.serif = (ibm in 1 .. 7) or (panFam == 2 and panSerif in 2 .. 10)
        if panFam == 2 and ord(o[35]) == 9: face.mono = true
    if tables.hasKey("post"):
      let p = rd(fh, tables["post"].off, 16)
      if p.len >= 16 and b32(p, 12) != 0: face.mono = true
    if not face.serif:
      # classe absente de la police (fréquent) : d'après le nom
      let fl = face.typoFamily.toLowerAscii
      if ("serif" in fl and "sans" notin fl) or "slab" in fl:
        face.serif = true
      else:
        for nm in ["lora", "merriweather", "garamond", "times", "georgia", "baskerville", "caslon", "crimson",
                   "literata", "charter", "spectral", "playfair", "cormorant", "gelasio", "tinos", "liberation serif",
                   "cardo", "vollkorn", "alegreya", "domine", "bitter", "newsreader", "fraunces", "besley"]:
          if nm in fl and "sans" notin fl:
            face.serif = true
            break
    result = true
  except CatchableError:
    result = false

proc fontFaces*(): seq[FontFace] =
  ## Polices des dossiers de polices (dossiers du programme, puis ttf de wdlexis+) ; un nom de
  ## fichier présent dans plusieurs dossiers n'est retenu qu'une fois (le premier dossier l'emporte).
  let dirs = fontDirList()
  let key = dirs.join("|")
  {.cast(gcsafe).}:
    withLock faceLock:
      if key == faceKey: return faceCache
  var seen: HashSet[string]
  var faces: seq[FontFace]
  for d in dirs:
    if not dirExists(d): continue
    var files: seq[string]
    try:
      for kind, p in walkDir(d):
        if kind in {pcFile, pcLinkToFile} and p.splitFile.ext.toLowerAscii in [".ttf", ".otf"]: files.add p
    except OSError: discard
    files.sort()
    for p in files:
      let base = p.extractFilename.toLowerAscii
      if base in seen: continue
      var fc: FontFace
      if readFace(p, fc):
        seen.incl base
        faces.add fc
  {.cast(gcsafe).}:
    withLock faceLock:
      faceCache = faces
      faceKey = key
  faces

proc faceLookup(family: string, bold, italic: bool, found: var tuple[path: string, synthBold, synthItalic: bool]): bool =
  ## Famille demandée (« Poppins Light », « Lora », « Source Serif 4 »...) parmi les polices installées.
  let req = normFamily(family)
  if req.len == 0: return false
  let faces = fontFaces()
  var group: seq[FontFace]
  for fc in faces:
    if normFamily(fc.family) == req: group.add fc
  if group.len == 0:
    # famille typographique (« Poppins ») et éventuellement style (« Poppins SemiBold »)
    for fc in faces:
      let t = normFamily(fc.typoFamily)
      if t == req or t & normFamily(fc.style) == req or (t & normFamily(fc.style.replace("Italic", "").replace("Bold", ""))) == req:
        group.add fc
  if group.len == 0: return false
  let typo = normFamily(group[0].typoFamily)
  var fam: seq[FontFace]
  for fc in faces:
    if normFamily(fc.typoFamily) == typo: fam.add fc
  proc pick(list: seq[FontFace], b, i: bool): int =
    result = -1
    var best = 10_000
    for k, fc in list:
      if fc.bold == b and fc.italic == i:
        # à défaut du style exact : graisse la plus proche (400 normal, 700 gras)
        let d = abs(fc.weight - (if b: 700 else: group[0].weight))
        if d < best:
          best = d
          result = k
  # 1. variante exacte dans la famille demandée
  var k = pick(group, bold, italic)
  if k >= 0:
    found = (group[k].path, false, false)
    return true
  # 2. variante de la famille typographique (Poppins Light + gras -> Poppins Bold)
  if bold or italic:
    k = pick(fam, bold, italic)
    if k >= 0:
      found = (fam[k].path, false, false)
      return true
  # 3. variante partielle, le reste simulé
  if italic:
    k = pick(group, false, true)
    if k >= 0:
      found = (group[k].path, bold, false)
      return true
    k = pick(fam, false, true)
    if k >= 0:
      found = (fam[k].path, bold, false)
      return true
  if bold:
    k = pick(fam, true, false)
    if k >= 0:
      found = (fam[k].path, false, italic)
      return true
  k = pick(group, false, false)
  if k < 0: k = 0
  found = (group[k].path, bold and not group[k].bold, italic and not group[k].italic)
  true

proc fontFileUncached(family: string, bold, italic: bool): tuple[path: string, synthBold, synthItalic: bool] =
  if faceLookup(family, bold, italic, result): return
  let f = family.toLowerAscii
  var cands: seq[(string, bool, bool)]
  if "lora" in f or "serif" == f or "serif" in f and "sans" notin f or "georgia" in f or "times" in f:
    if bold and italic: cands.add ("Lora-BoldItalic.ttf", false, false)
    if bold: cands.add ("Lora-Bold.ttf", false, italic)
    if italic: cands.add ("Lora-Italic.ttf", bold, false)
    cands.add ("Lora-Regular.ttf", bold, italic)
  elif "mono" in f or "courier" in f or "code" in f:
    cands.add ("DejaVuSansMono.ttf", bold, italic)
  else:
    if bold and italic: cands.add ("Poppins-BoldItalic.ttf", false, false)
    if bold: cands.add ("Poppins-Bold.ttf", false, italic)
    if italic: cands.add ("Poppins-Italic.ttf", bold, false)
    if "light" in f: cands.add ("Poppins-Light.ttf", bold, italic)
    if "medium" in f: cands.add ("Poppins-Medium.ttf", bold, italic)
    cands.add ("Poppins-Regular.ttf", bold, italic)
  cands.add ("JuliaMono-Regular.ttf", bold, italic)
  for (file, sb, si) in cands:
    let p = findFont(file)
    if p.len > 0: return (p, sb, si)
  ("", bold, italic)

proc fontAt(family: string, bold, italic: bool, px: int): TTF_Font =
  ## Police ouverte à la taille px (cache partagé, sous verrou fontLock).
  when defined(sdlttf):
    if not ttfReady:
      discard TTF_Init()
      ttfReady = true
    let ff = fontFile(family, bold, italic)
    if ff.path.len == 0: return nil
    let style = (if ff.synthBold: 1 else: 0) or (if ff.synthItalic: 2 else: 0)
    let key: FontKey = (ff.path, max(1, px), style)
    if fontCache.hasKey(key): return fontCache[key]
    if fontCache.len > 160:
      for f in fontCache.values:
        if f != nil: TTF_CloseFont(f)
      fontCache.clear()
    result = TTF_OpenFont(ff.path.cstring, cfloat(max(1, px)))
    if result != nil and style != 0: TTF_SetFontStyle(result, uint32(style))
    # chasses exactes (sous-pixel) : le texte dessiné a la largeur mesurée par measureText,
    # quelle que soit la taille d'affichage (sinon chaque caractère est arrondi au pixel et
    # l'écart s'accumule : en chasse fixe, les mots se décalent de leurs positions calculées)
    if result != nil: TTF_SetFontHinting(result, TTF_HINTING_LIGHT_SUBPIXEL)
    fontCache[key] = result
  else:
    nil

proc runeLenSafe(s: string): int =
  for ch in s:
    if (ord(ch) and 0xC0) != 0x80: inc result

proc measureText*(family: string, size: float, bold, italic: bool, s: string): float =
  ## Largeur d'un texte (unités de la scène) à la taille size.
  if s.len == 0: return 0
  {.cast(gcsafe).}:
    withLock fontLock:
      # mesure à 64 px au moins : chasses non arrondies au pixel (pas d'erreur cumulée)
      let px = max(64, int(round(size)))
      let f = fontAt(family, bold, italic, px)
      when defined(sdlttf):
        if f != nil:
          var w, h: cint
          if TTF_GetStringSize(f, s.cstring, csize_t(s.len), addr w, addr h):
            return float(w) * size / px.float
  float(s.runeLenSafe) * size * 0.55

var metricCache {.global.}: Table[string, tuple[ascent, height: float]]

proc fontMetrics*(family: string, size: float, bold, italic: bool): tuple[ascent, height: float] =
  ## Jambage supérieur et hauteur de ligne de la police (unités de la scène) : ceux du rendu
  ## (SDL_ttf), mesurés à 200 px puis mis à l'échelle ; sert à aligner les lignes de base.
  let ff = fontFile(family, bold, italic)
  var m0 = (ascent: 0.93, height: 1.2)
  {.cast(gcsafe).}:
    withLock fontLock:
      if not metricCache.hasKey(ff.path):
        var m = (ascent: 0.93, height: 1.2)
        when defined(sdlttf):
          let f = fontAt(family, bold, italic, 200)
          if f != nil:
            m = (ascent: TTF_GetFontAscent(f).float / 200, height: TTF_GetFontHeight(f).float / 200)
        metricCache[ff.path] = m
      m0 = metricCache[ff.path]
  (m0.ascent * size, m0.height * size)

proc wrapLines*(s: VShape): seq[string] =
  ## Lignes du texte d'une forme (retour à la ligne dans la largeur de la boîte, si w > 0).
  let paras = s.text.replace("\r\n", "\n").split('\n')
  for para in paras:
    if s.w <= 0 or para.len == 0:
      result.add para
      continue
    let words = para.split(' ')
    var cur = ""
    for w in words:
      let attempt = if cur.len == 0: w else: cur & " " & w
      if cur.len > 0 and measureText(s.font, s.fontSize, s.bold, s.italic, attempt) > s.w:
        result.add cur
        cur = w
      else: cur = attempt
    result.add cur

proc lineStep*(s: VShape): float = s.fontSize * (if s.lineHeight > 0: s.lineHeight else: 1.25)

proc fitTextHeight*(s: VShape) =
  ## Hauteur de la boîte d'un texte d'après ses lignes ; largeur automatique si w = 0.
  if s.kind != vkText: return
  let lines = s.wrapLines
  s.h = max(s.fontSize, lines.len.float * s.lineStep)
  if s.w <= 0:
    var mw = 0.0
    for l in lines: mw = max(mw, measureText(s.font, s.fontSize, s.bold, s.italic, l))
    s.w = -mw          # largeur automatique (négative : pas de retour à la ligne)

proc textBoxWidth*(s: VShape): float =
  if s.w < 0: -s.w else: s.w

#
# raster RVBA
#

proc newRaster*(w, h: int, bg = VColor()): Raster =
  result = Raster(w: max(1, w), h: max(1, h))
  result.px = newSeq[float32](result.w * result.h * 4)
  if bg.a > 0:
    for i in 0 ..< result.w * result.h:
      result.px[4*i] = float32(bg.r * bg.a)
      result.px[4*i+1] = float32(bg.g * bg.a)
      result.px[4*i+2] = float32(bg.b * bg.a)
      result.px[4*i+3] = float32(bg.a)

proc paintAt(p: Paint, x, y: float): VColor {.inline.} =
  case p.kind
  of pkSolid: p.c1
  of pkLinear:
    let dx = p.x2 - p.x1
    let dy = p.y2 - p.y1
    let L2 = dx*dx + dy*dy
    let t = if L2 < 1e-9: 0.0 else: clamp(((x - p.x1)*dx + (y - p.y1)*dy) / L2, 0, 1)
    VColor(r: p.c1.r + (p.c2.r - p.c1.r)*t, g: p.c1.g + (p.c2.g - p.c1.g)*t,
           b: p.c1.b + (p.c2.b - p.c1.b)*t, a: p.c1.a + (p.c2.a - p.c1.a)*t)

proc blendPx(r: var Raster, x, y: int, c: VColor, cov: float) {.inline.} =
  let a = clamp(c.a * cov, 0, 1)
  if a <= 0.0005: return
  let o = (y * r.w + x) * 4
  let ia = float32(1 - a)
  r.px[o] = float32(c.r * a) + r.px[o] * ia
  r.px[o+1] = float32(c.g * a) + r.px[o+1] * ia
  r.px[o+2] = float32(c.b * a) + r.px[o+2] * ia
  r.px[o+3] = float32(a) + r.px[o+3] * ia

const SubLines = 4

proc fillPolys*(r: var Raster, polys: seq[seq[FPoint]], paint: Paint, evenOdd = false) =
  ## Remplissage anticrénelé (règle non nulle ou pair-impair).
  type Edge = tuple[x0, y0, x1, y1, slope: float, dir: int]
  var edges: seq[Edge]
  var minY = Inf
  var maxY = -Inf
  var minX = Inf
  var maxX = -Inf
  for poly in polys:
    let n = poly.len
    if n < 2: continue
    for i in 0 ..< n:
      let a = poly[i]
      let b = poly[(i + 1) mod n]
      minX = min(minX, a.x); maxX = max(maxX, a.x)
      if abs(a.y - b.y) < 1e-12: continue
      if a.y < b.y: edges.add (a.x, a.y, b.x, b.y, (b.x - a.x) / (b.y - a.y), 1)
      else: edges.add (b.x, b.y, a.x, a.y, (a.x - b.x) / (a.y - b.y), -1)
      minY = min(minY, min(a.y, b.y)); maxY = max(maxY, max(a.y, b.y))
  if edges.len == 0: return
  let y0 = max(0, int(floor(minY)))
  let y1 = min(r.h - 1, int(ceil(maxY)))
  if y1 < y0: return
  let xa = max(0, int(floor(minX)))
  let xb = min(r.w - 1, int(ceil(maxX)))
  if xb < xa: return
  edges.sort(proc (a, b: Edge): int = cmp(a.y0, b.y0))
  # couverture : les pixels de bord reçoivent leur part exacte (cov), l'intérieur d'un
  # segment est noté par différences (acc : +inv au début, -inv à la fin) puis cumulé
  # une seule fois par ligne ; un grand aplat ne coûte plus qu'un passage par ligne
  var cov = newSeq[float32](xb - xa + 3)
  var acc = newSeq[float32](xb - xa + 3)
  var active: seq[int]
  var next = 0
  var xs: seq[(float, int)]
  let inv = float32(1.0 / SubLines.float)
  let uni = paint.kind == pkSolid
  let uc = paint.c1
  let ua = float32(clamp(uc.a * paint.opacity, 0, 1))
  let ur = float32(uc.r)
  let ug = float32(uc.g)
  let ub = float32(uc.b)
  # dégradé linéaire : t avance d'un pas constant le long de la ligne
  let lin = paint.kind == pkLinear
  let gdx = paint.x2 - paint.x1
  let gdy = paint.y2 - paint.y1
  let gL2 = max(1e-9, gdx*gdx + gdy*gdy)
  let c1r = float32(paint.c1.r)
  let c1g = float32(paint.c1.g)
  let c1b = float32(paint.c1.b)
  let c1a = float32(paint.c1.a)
  let dcr = float32(paint.c2.r - paint.c1.r)
  let dcg = float32(paint.c2.g - paint.c1.g)
  let dcb = float32(paint.c2.b - paint.c1.b)
  let dca = float32(paint.c2.a - paint.c1.a)
  let gop = float32(paint.opacity)
  for y in y0 .. y1:
    var rowMin = high(int)
    var rowMax = -1
    for s in 0 ..< SubLines:
      let sy = y.float + (s.float + 0.5) / SubLines.float
      while next < edges.len and edges[next].y0 <= sy:
        active.add next
        inc next
      var k = 0
      xs.setLen(0)
      while k < active.len:
        let e = edges[active[k]]
        if e.y1 <= sy:
          active.del(k)
          continue
        if sy >= e.y0: xs.add (e.x0 + (sy - e.y0) * e.slope, e.dir)
        inc k
      if xs.len < 2: continue
      if xs.len == 2:
        if xs[1][0] < xs[0][0]: swap(xs[0], xs[1])
      else:
        xs.sort(proc (a, b: (float, int)): int = cmp(a[0], b[0]))
      var wind = 0
      for i in 0 ..< xs.len - 1:
        wind += (if evenOdd: 1 else: xs[i][1])
        let inside = if evenOdd: (wind and 1) != 0 else: wind != 0
        if not inside: continue
        let l = clamp(xs[i][0], xa.float, xb.float + 1)
        let rr = clamp(xs[i + 1][0], xa.float, xb.float + 1)
        if rr <= l: continue
        let il = int(floor(l))
        let ir = int(floor(rr))
        rowMin = min(rowMin, il)
        rowMax = max(rowMax, min(ir, xb))
        if il == ir:
          cov[il - xa] += float32(rr - l) * inv
        else:
          cov[il - xa] += float32(il.float + 1 - l) * inv
          if ir > il + 1:
            acc[il + 1 - xa] += inv
            acc[ir - xa] -= inv
          if ir <= xb: cov[ir - xa] += float32(rr - ir.float) * inv
    if rowMax >= rowMin:
      var run = 0'f32
      let base = y * r.w * 4
      for x in rowMin .. rowMax:
        run += acc[x - xa]
        let c = cov[x - xa] + run
        cov[x - xa] = 0
        acc[x - xa] = 0
        if c > 0.0001:
          if uni:
            let a = min(1'f32, c) * ua
            if a <= 0.0005: continue
            let o = base + x * 4
            if a >= 0.9995:
              r.px[o] = ur
              r.px[o+1] = ug
              r.px[o+2] = ub
              r.px[o+3] = 1
            else:
              let ia = 1 - a
              r.px[o] = ur * a + r.px[o] * ia
              r.px[o+1] = ug * a + r.px[o+1] * ia
              r.px[o+2] = ub * a + r.px[o+2] * ia
              r.px[o+3] = a + r.px[o+3] * ia
          elif lin:
            var t = float32(((x.float + 0.5 - paint.x1) * gdx + (y.float + 0.5 - paint.y1) * gdy) / gL2)
            if t < 0: t = 0
            elif t > 1: t = 1
            let a = min(1'f32, c) * (c1a + dca * t) * gop
            if a <= 0.0005: continue
            let o = base + x * 4
            let ia = 1 - a
            r.px[o] = (c1r + dcr * t) * a + r.px[o] * ia
            r.px[o+1] = (c1g + dcg * t) * a + r.px[o+1] * ia
            r.px[o+2] = (c1b + dcb * t) * a + r.px[o+2] * ia
            r.px[o+3] = a + r.px[o+3] * ia
          else:
            r.blendPx(x, y, paint.paintAt(x.float + 0.5, y.float + 0.5), min(1.0, c.float) * paint.opacity)
      # fin de segment au-delà du dernier pixel de la ligne
      if rowMax + 1 - xa < acc.len: acc[rowMax + 1 - xa] = 0

proc solid*(c: VColor, opacity = 1.0): Paint = Paint(kind: pkSolid, c1: c, opacity: opacity)

proc orientCcw(p: var seq[FPoint]) =
  var area = 0.0
  for i in 0 ..< p.len:
    let q = p[(i + 1) mod p.len]
    area += p[i].x * q.y - q.x * p[i].y
  if area < 0: p.reverse()

proc strokePolys*(pts: seq[FPoint], width: float, closed: bool): seq[seq[FPoint]] =
  ## Contour d'un trait (segments, jointures et extrémités arrondies), à remplir en
  ## règle non nulle.
  if pts.len == 0 or width <= 0: return
  let hw = width / 2
  let n = if closed: pts.len else: pts.len - 1
  for i in 0 ..< n:
    let a = pts[i]
    let b = pts[(i + 1) mod pts.len]
    let dx = b.x - a.x
    let dy = b.y - a.y
    let L = sqrt(dx*dx + dy*dy)
    if L < 1e-9: continue
    let nx = -dy / L * hw
    let ny = dx / L * hw
    var q = @[(a.x + nx, a.y + ny), (b.x + nx, b.y + ny), (b.x - nx, b.y - ny), (a.x - nx, a.y - ny)]
    q.orientCcw
    result.add q
  if hw >= 0.6:
    let k = clamp(int(hw * 2.5), 8, 48)
    for p in pts:
      var c: seq[FPoint]
      for i in 0 ..< k:
        let t = 2 * PI * i.float / k.float
        c.add (p.x + hw * cos(t), p.y + hw * sin(t))
      c.orientCcw
      result.add c

proc dashed*(pts: seq[FPoint], closed: bool, pattern: seq[float]): seq[seq[FPoint]] =
  ## Découpe une polyligne en tirets (motif en unités de sortie).
  var pat: seq[float]
  for v in pattern:
    if v > 0: pat.add v
  if pat.len == 0 or pts.len < 2: return @[pts]
  var all = pts
  if closed: all.add pts[0]
  var idx = 0
  var left = pat[0]
  var on = true
  var cur: seq[FPoint] = @[all[0]]
  for i in 0 ..< all.len - 1:
    var a = all[i]
    let b = all[i + 1]
    var segL = hypot(b.x - a.x, b.y - a.y)
    while segL > 1e-9:
      if left >= segL:
        left -= segL
        if on: cur.add b
        segL = 0
      else:
        let t = left / segL
        let p = (a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
        if on:
          cur.add p
          result.add cur
        cur = @[p]
        segL -= left
        a = p
        idx = (idx + 1) mod pat.len
        left = pat[idx]
        on = not on
  if on and cur.len > 1: result.add cur

proc arrowPoly*(tip, frm: FPoint, size: float): seq[FPoint] =
  let dx = tip.x - frm.x
  let dy = tip.y - frm.y
  let L = max(1e-9, hypot(dx, dy))
  let ux = dx / L
  let uy = dy / L
  let bx = tip.x - ux * size
  let by = tip.y - uy * size
  result = @[tip, (bx - uy * size * 0.45, by + ux * size * 0.45), (bx + uy * size * 0.45, by - ux * size * 0.45)]
  result.orientCcw

proc blendMask*(r: var Raster, mask: seq[uint8], mw, mh: int, m: Affine, c: VColor, opacity: float) =
  ## Masque alpha (mw×mh) placé par m (coordonnées du masque -> sortie) ; échantillonnage
  ## bilinéaire par transformation inverse.
  if mw <= 0 or mh <= 0: return
  let inv = invert(m)
  var x0 = Inf
  var y0 = Inf
  var x1 = -Inf
  var y1 = -Inf
  for (px, py) in [(0.0, 0.0), (mw.float, 0.0), (mw.float, mh.float), (0.0, mh.float)]:
    let p = m.apply(px, py)
    x0 = min(x0, p.x); y0 = min(y0, p.y); x1 = max(x1, p.x); y1 = max(y1, p.y)
  let ya = max(0, int(floor(y0)))
  let yb = min(r.h - 1, int(ceil(y1)))
  let xa = max(0, int(floor(x0)))
  let xb = min(r.w - 1, int(ceil(x1)))
  let axisAligned = abs(m[1]) < 1e-9 and abs(m[2]) < 1e-9 and abs(m[0] - 1) < 1e-9 and abs(m[3] - 1) < 1e-9
  for y in ya .. yb:
    for x in xa .. xb:
      let p = inv.apply(x.float + 0.5, y.float + 0.5)
      var a: float
      if axisAligned:
        let ix = int(floor(p.x))
        let iy = int(floor(p.y))
        if ix < 0 or iy < 0 or ix >= mw or iy >= mh: continue
        a = mask[iy * mw + ix].float / 255
      else:
        let fx = p.x - 0.5
        let fy = p.y - 0.5
        let ix = int(floor(fx))
        let iy = int(floor(fy))
        if ix < -1 or iy < -1 or ix >= mw or iy >= mh: continue
        let tx = fx - ix.float
        let ty = fy - iy.float
        proc g(xx, yy: int): float =
          if xx < 0 or yy < 0 or xx >= mw or yy >= mh: 0.0 else: mask[yy * mw + xx].float / 255
        a = g(ix, iy) * (1 - tx) * (1 - ty) + g(ix + 1, iy) * tx * (1 - ty) +
            g(ix, iy + 1) * (1 - tx) * ty + g(ix + 1, iy + 1) * tx * ty
      if a > 0: r.blendPx(x, y, c, a * opacity)

proc blendImage*(r: var Raster, img: RgbaImage, m: Affine, opacity: float) =
  ## Image RVBA placée par m (pixels de l'image -> sortie), bilinéaire.
  if img.w <= 0 or img.h <= 0: return
  let inv = invert(m)
  var x0 = Inf
  var y0 = Inf
  var x1 = -Inf
  var y1 = -Inf
  for (px, py) in [(0.0, 0.0), (img.w.float, 0.0), (img.w.float, img.h.float), (0.0, img.h.float)]:
    let p = m.apply(px, py)
    x0 = min(x0, p.x); y0 = min(y0, p.y); x1 = max(x1, p.x); y1 = max(y1, p.y)
  let ya = max(0, int(floor(y0)))
  let yb = min(r.h - 1, int(ceil(y1)) - 1)
  let xa = max(0, int(floor(x0)))
  let xb = min(r.w - 1, int(ceil(x1)) - 1)
  let sc = scaleOf(m)
  for y in ya .. yb:
    for x in xa .. xb:
      let p = inv.apply(x.float + 0.5, y.float + 0.5)
      if p.x < 0 or p.y < 0 or p.x >= img.w.float or p.y >= img.h.float: continue
      var cr, cg, cb, ca: float
      if sc >= 1.0:
        let fx = clamp(p.x - 0.5, 0, img.w.float - 1)
        let fy = clamp(p.y - 0.5, 0, img.h.float - 1)
        let ix = int(fx)
        let iy = int(fy)
        let ix2 = min(ix + 1, img.w - 1)
        let iy2 = min(iy + 1, img.h - 1)
        let tx = fx - ix.float
        let ty = fy - iy.float
        for (xx, yy, wgt) in [(ix, iy, (1 - tx) * (1 - ty)), (ix2, iy, tx * (1 - ty)),
                              (ix, iy2, (1 - tx) * ty), (ix2, iy2, tx * ty)]:
          let o = (yy * img.w + xx) * 4
          let al = img.px[o + 3].float / 255
          cr += img.px[o].float / 255 * al * wgt
          cg += img.px[o + 1].float / 255 * al * wgt
          cb += img.px[o + 2].float / 255 * al * wgt
          ca += al * wgt
      else:
        # réduction : moyenne d'une petite zone de l'image source
        let k = clamp(int(1 / sc), 1, 8)
        let ix = int(p.x)
        let iy = int(p.y)
        var n = 0.0
        for yy in max(0, iy - k div 2) .. min(img.h - 1, iy + k div 2):
          for xx in max(0, ix - k div 2) .. min(img.w - 1, ix + k div 2):
            let o = (yy * img.w + xx) * 4
            let al = img.px[o + 3].float / 255
            cr += img.px[o].float / 255 * al
            cg += img.px[o + 1].float / 255 * al
            cb += img.px[o + 2].float / 255 * al
            ca += al
            n += 1
        if n > 0:
          cr /= n; cg /= n; cb /= n; ca /= n
      if ca <= 0.001: continue
      r.blendPx(x, y, VColor(r: cr / ca, g: cg / ca, b: cb / ca, a: ca), opacity)

proc toRgba8Into*(r: Raster, dest: ptr UncheckedArray[uint8], off: int) =
  ## Octets R, V, B, A (non prémultipliés) écrits dans dest à partir de off ; les pixels
  ## transparents ne sont pas écrits (tampon supposé à zéro).
  for i in 0 ..< r.w * r.h:
    let a = r.px[4*i+3]
    if a <= 0.0001: continue
    let o = off + 4*i
    if a >= 0.9999:
      dest[o] = uint8(clamp(r.px[4*i] * 255 + 0.5, 0, 255))
      dest[o+1] = uint8(clamp(r.px[4*i+1] * 255 + 0.5, 0, 255))
      dest[o+2] = uint8(clamp(r.px[4*i+2] * 255 + 0.5, 0, 255))
      dest[o+3] = 255
    else:
      let k = 255'f32 / a
      dest[o] = uint8(clamp(r.px[4*i] * k + 0.5, 0, 255))
      dest[o+1] = uint8(clamp(r.px[4*i+1] * k + 0.5, 0, 255))
      dest[o+2] = uint8(clamp(r.px[4*i+2] * k + 0.5, 0, 255))
      dest[o+3] = uint8(clamp(a * 255 + 0.5, 0, 255))

proc toRgba8*(r: Raster): seq[uint8] =
  ## Octets R, V, B, A (non prémultipliés).
  result = newSeq[uint8](r.w * r.h * 4)
  if result.len > 0:
    r.toRgba8Into(cast[ptr UncheckedArray[uint8]](addr result[0]), 0)

#
# images (cache)
#

var imgLock: Lock
initLock(imgLock)
var imgCache {.global.}: Table[string, tuple[stamp: int64, img: RgbaImage]]
var svgCache {.global.}: Table[string, tuple[stamp: int64, scene: VScene]]

proc resolveHref*(sc: VScene, href: string): string =
  if href.len == 0 or href.startsWith("data:"): return href
  if isAbsolute(href) or sc == nil or sc.base.len == 0: href else: sc.base / href

proc stampOf(path: string): int64 =
  try: getLastModificationTime(path).toUnix * 1000 + int64(getFileSize(path) mod 1000)
  except CatchableError: -1

var sizeCache {.global.}: Table[string, tuple[stamp: int64, w, h: int]]

proc imageSize*(path: string): tuple[w, h: int] =
  ## Dimensions d'une image PNG, JPEG, GIF ou BMP lues dans l'en-tête, sans décoder les
  ## pixels (mise en page de documents illustrés) ; (0, 0) si le format n'est pas reconnu.
  let st = stampOf(path)
  if st < 0: return (0, 0)
  {.cast(gcsafe).}:
    withLock imgLock:
      if sizeCache.hasKey(path) and sizeCache[path].stamp == st:
        return (sizeCache[path].w, sizeCache[path].h)
  var f: File
  if not open(f, path, fmRead): return (0, 0)
  defer: close(f)
  proc rd(f: File, pos, n: int): string =
    result = newString(n)
    f.setFilePos(pos)
    let got = f.readBuffer(addr result[0], n)
    result.setLen(max(0, got))
  let h = rd(f, 0, 32)
  proc be16(s: string, i: int): int = (ord(s[i]) shl 8) or ord(s[i+1])
  proc be32(s: string, i: int): int = (ord(s[i]) shl 24) or (ord(s[i+1]) shl 16) or (ord(s[i+2]) shl 8) or ord(s[i+3])
  proc le16(s: string, i: int): int = ord(s[i]) or (ord(s[i+1]) shl 8)
  proc le32(s: string, i: int): int = ord(s[i]) or (ord(s[i+1]) shl 8) or (ord(s[i+2]) shl 16) or (ord(s[i+3]) shl 24)
  if h.len >= 24 and h[0 .. 7] == "\x89PNG\r\n\x1a\n":
    result = (be32(h, 16), be32(h, 20))
  elif h.len >= 10 and (h[0 .. 5] == "GIF87a" or h[0 .. 5] == "GIF89a"):
    result = (le16(h, 6), le16(h, 8))
  elif h.len >= 26 and h[0 .. 1] == "BM":
    result = (le32(h, 18), abs(int32(le32(h, 22))).int)
  elif h.len >= 4 and ord(h[0]) == 0xFF and ord(h[1]) == 0xD8:
    # JPEG : parcours des segments jusqu'au marqueur SOFn
    var pos = 2
    let size = int(getFileSize(f))
    while pos + 9 < size:
      let m = rd(f, pos, 10)
      if m.len < 10 or ord(m[0]) != 0xFF: break
      let mk = ord(m[1])
      if mk == 0xFF:
        inc pos
        continue
      if mk in {0xD8, 0x01} or mk in 0xD0 .. 0xD7:
        pos += 2
        continue
      let segLen = be16(m, 2)
      if mk in 0xC0 .. 0xCF and mk notin {0xC4, 0xC8, 0xCC}:
        result = (be16(m, 7), be16(m, 5))
        break
      if segLen < 2: break
      pos += 2 + segLen
  if result.w > 0 and result.h > 0:
    {.cast(gcsafe).}:
      withLock imgLock:
        if sizeCache.len > 4096: sizeCache.clear()
        sizeCache[path] = (st, result.w, result.h)

proc decodeBmp*(data: string): RgbaImage =
  ## BMP 24 ou 32 bits non compressé.
  if data.len < 54 or data[0 .. 1] != "BM": raise newException(ValueError, "BMP illisible")
  proc u32(i: int): int = ord(data[i]) or (ord(data[i+1]) shl 8) or (ord(data[i+2]) shl 16) or (ord(data[i+3]) shl 24)
  proc u16(i: int): int = ord(data[i]) or (ord(data[i+1]) shl 8)
  let off = u32(10)
  let w = u32(18)
  var h = int(cast[int32](uint32(u32(22))))
  let bpp = u16(28)
  if bpp notin [24, 32]: raise newException(ValueError, "BMP : profondeur non prise en charge")
  let topDown = h < 0
  h = abs(h)
  result.w = w
  result.h = h
  result.px = newSeq[uint8](w * h * 4)
  let stride = ((w * bpp div 8) + 3) and not 3
  for y in 0 ..< h:
    let sy = if topDown: y else: h - 1 - y
    for x in 0 ..< w:
      let o = off + sy * stride + x * (bpp div 8)
      if o + 2 >= data.len: continue
      let d = (y * w + x) * 4
      result.px[d] = uint8(ord(data[o + 2]))
      result.px[d + 1] = uint8(ord(data[o + 1]))
      result.px[d + 2] = uint8(ord(data[o]))
      result.px[d + 3] = (if bpp == 32: uint8(ord(data[o + 3])) else: 255'u8)

proc loadRgba*(path: string): RgbaImage =
  ## Image décodée (PNG, JPEG, BMP ; data:image/...;base64 aussi), mise en cache.
  if path.startsWith("data:"):
    let k = path.find(",")
    if k < 0: return
    try: return decodeImageData(decode(path[k + 1 .. ^1]))
    except CatchableError: return
  let st = stampOf(path)
  if st < 0: return
  {.cast(gcsafe).}:
    withLock imgLock:
      if imgCache.hasKey(path) and imgCache[path].stamp == st: return imgCache[path].img
  try:
    if path.toLowerAscii.endsWith(".bmp"):
      result = decodeBmp(readFile(path))
    elif path.toLowerAscii.endsWith(".gif"):
      result = decodeGif(readFile(path))
    else:
      result = decodeImageFile(path)
  except CatchableError:
    return
  {.cast(gcsafe).}:
    withLock imgLock:
      # budget mémoire (photos de plusieurs mégapixels : 4 octets par pixel décodé)
      var total = result.px.len
      for v in imgCache.values: total += v.img.px.len
      if imgCache.len > 64 or total > 384 * 1024 * 1024: imgCache.clear()
      imgCache[path] = (st, result)

#
# rendu
#

proc parseSvgScene*(code: string, base = ""): VScene

proc loadSvgScene*(path: string): VScene =
  let st = stampOf(path)
  if st < 0: return nil
  {.cast(gcsafe).}:
    withLock imgLock:
      if svgCache.hasKey(path) and svgCache[path].stamp == st: return svgCache[path].scene
  try:
    result = parseSvgScene(readFile(path), path.parentDir)
  except CatchableError:
    return nil
  {.cast(gcsafe).}:
    withLock imgLock:
      if svgCache.len > 64: svgCache.clear()
      svgCache[path] = (st, result)

proc shapePaint(fillSpec: string, box: tuple[x, y, w, h: float], m: Affine, opacity: float): (bool, Paint) =
  var g: Gradient
  if parseGradient(fillSpec, g):
    let a = degToRad(g.angle)
    let cx = box.x + box.w / 2
    let cy = box.y + box.h / 2
    let half = (abs(cos(a)) * box.w + abs(sin(a)) * box.h) / 2
    let p1 = m.apply(cx - cos(a) * half, cy - sin(a) * half)
    let p2 = m.apply(cx + cos(a) * half, cy + sin(a) * half)
    return (true, Paint(kind: pkLinear, c1: g.c1, c2: g.c2, x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y, opacity: opacity))
  var ok: bool
  let c = parseColor(fillSpec, ok)
  if not ok: return (false, Paint())
  (true, solid(c, opacity))

proc outline*(s: VShape, m: Affine): seq[seq[FPoint]] =
  ## Contours de la forme (sortie), rotation comprise.
  let mm = mul(m, s.shapeMatrix)
  case s.kind
  of vkRect: @[roundRectPts(s.x, s.y, s.w, s.h, s.rx, mm)]
  of vkEllipse: @[ellipsePts(s.x + s.w / 2, s.y + s.h / 2, s.w / 2, s.h / 2, mm)]
  of vkImage: @[roundRectPts(s.x, s.y, s.w, s.h, 0, mm)]
  of vkText:
    @[roundRectPts(s.x, s.y, s.textBoxWidth, s.h, 0, mm)]
  of vkLine, vkPath:
    var res: seq[seq[FPoint]]
    for sub in s.subs: res.add flattenSub(sub, mm)
    res

proc renderScene*(sc: VScene, r: var Raster, m: Affine, skip: HashSet[string] = initHashSet[string](),
                  depth = 0)

proc renderText(s: VShape, r: var Raster, m: Affine) =
  when defined(sdlttf):
    var ok: bool
    let col = parseColor(s.fill, ok)
    if not ok: return
    let sc = scaleOf(m)
    let px = int(round(s.fontSize * sc))
    if px < 3: return
    let lines = s.wrapLines
    let boxW = s.textBoxWidth
    let mm = mul(m, s.shapeMatrix)
    {.cast(gcsafe).}:
      withLock fontLock:
        if fontAt(s.font, s.bold, s.italic, px) == nil: return
        for i, line in lines:
          if line.len == 0: continue
          # reprise à chaque ligne : l'ouverture de la police de référence (plus bas) peut vider le cache
          let f = fontAt(s.font, s.bold, s.italic, px)
          if f == nil: return
          var wp, hp: cint
          if not TTF_GetStringSize(f, line.cstring, csize_t(line.len), addr wp, addr hp): wp = 0
          let surf = TTF_RenderText_Blended(f, line.cstring, csize_t(line.len), SDL_Color(r: 255, g: 255, b: 255, a: 255))
          if surf == nil: continue
          let sv = cast[ptr SurfView](surf)
          let sw = int(sv.w)
          let sh = int(sv.h)
          var mask = newSeq[uint8](sw * sh)
          let base = cast[ptr UncheckedArray[uint8]](sv.pixels)
          for yy in 0 ..< sh:
            for xx in 0 ..< sw:
              mask[yy * sw + xx] = base[yy * int(sv.pitch) + xx * 4 + 3]
          SDL_DestroySurface(surf)
          # Le masque est dessiné à px = round(taille × échelle) pixels, entier : sans correction,
          # le texte affiché serait trop étroit ou trop large de px / (taille × échelle) (jusqu'à
          # 3 % à 14,4 px, selon le zoom et la densité de l'écran), et l'écart se cumulerait le
          # long de la ligne. De plus, selon la version de SDL_ttf / FreeType (macOS, Windows),
          # les chasses au petit corps peuvent rester arrondies au pixel. Le masque est donc remis
          # à l'échelle exacte : verticalement de e = taille × échelle / px, horizontalement à la
          # largeur de référence de measureText (>= 64 px, chasses non arrondies), c'est-à-dire
          # celle des positions calculées par les programmes (curseur, sélection, césure).
          let e = s.fontSize * sc / px.float
          var kx = e
          block reference:
            if wp <= 0: break reference
            let pxRef = max(64, px)
            var wr = wp
            if pxRef != px:
              let fr = fontAt(s.font, s.bold, s.italic, pxRef)
              if fr == nil: break reference
              var hr: cint
              if not TTF_GetStringSize(fr, line.cstring, csize_t(line.len), addr wr, addr hr): break reference
              if wr <= 0: break reference
            let cible = wr.float * s.fontSize * sc / pxRef.float   # largeur exacte (pixels de rendu)
            let k = cible / wp.float
            if k > 0.8 and k < 1.25: kx = k
          let lw = sw.float * kx / sc
          let lh = sh.float * e / sc
          let lx = case s.align
                   of "centre", "center", "middle": s.x + (boxW - lw) / 2
                   of "droite", "right", "end": s.x + boxW - lw
                   else: s.x
          let ly = s.y + i.float * s.lineStep + (s.lineStep - lh) / 2
          # masque (pixels de rendu) -> scène -> sortie
          let place = mul(mm, mul(translateM(lx, ly), scaleM(kx / sc, e / sc)))
          r.blendMask(mask, sw, sh, place, col, s.opacity)

proc renderShape*(sc: VScene, s: VShape, r: var Raster, m: Affine, depth = 0) =
  let mm = mul(m, s.shapeMatrix)
  let sScale = scaleOf(m)
  let box = s.rawBounds
  if s.shadow:
    var polys = s.outline(m)
    let off = 6 * sScale
    for p in polys.mitems:
      for q in p.mitems: q = (q.x + off, q.y + off * 1.4)
    for k in 0 .. 3:
      var grown: seq[seq[FPoint]]
      for p in polys:
        var cx, cy: float
        for q in p: cx += q.x; cy += q.y
        cx /= max(1, p.len).float; cy /= max(1, p.len).float
        let f = 1 + (k.float * 3 * sScale) / max(1.0, max(box.w, box.h) * sScale)
        var g: seq[FPoint]
        for q in p: g.add (cx + (q.x - cx) * f, cy + (q.y - cy) * f)
        grown.add g
      r.fillPolys(grown, solid(VColor(r: 0, g: 0, b: 0, a: 0.07), s.opacity), s.evenOdd)
  case s.kind
  of vkImage:
    let path = resolveHref(sc, s.href)
    if path.toLowerAscii.endsWith(".svg"):
      if depth < 4:
        let sub = loadSvgScene(path)
        if sub != nil and sub.width > 0 and sub.height > 0:
          let place = mul(mm, mul(translateM(s.x, s.y), scaleM(s.w / sub.width, s.h / sub.height)))
          var tmp = newRaster(r.w, r.h)
          renderScene(sub, tmp, place, initHashSet[string](), depth + 1)
          # composition avec l'opacité de l'image
          for i in 0 ..< r.w * r.h:
            let a = tmp.px[4*i+3] * float32(s.opacity)
            if a <= 0.0001: continue
            let ia = 1 - a
            r.px[4*i] = tmp.px[4*i] * float32(s.opacity) + r.px[4*i] * ia
            r.px[4*i+1] = tmp.px[4*i+1] * float32(s.opacity) + r.px[4*i+1] * ia
            r.px[4*i+2] = tmp.px[4*i+2] * float32(s.opacity) + r.px[4*i+2] * ia
            r.px[4*i+3] = a + r.px[4*i+3] * ia
    else:
      let img = loadRgba(path)
      if img.w > 0 and img.h > 0:
        let place = mul(mm, mul(translateM(s.x, s.y), scaleM(s.w / img.w.float, s.h / img.h.float)))
        r.blendImage(img, place, s.opacity)
      else:
        r.fillPolys(s.outline(m), solid(VColor(r: 0.6, g: 0.62, b: 0.66, a: 0.35), s.opacity))
    if paintVisible(s.stroke) and s.strokeWidth > 0:
      let (_, p) = shapePaint(s.stroke, box, m, s.opacity)
      for poly in s.outline(m): r.fillPolys(strokePolys(poly, s.strokeWidth * sScale, true), p)
    return
  of vkText:
    if paintVisible(s.stroke) and s.stroke != s.fill:
      discard
    renderText(s, r, m)
    return
  else: discard
  let polys = s.outline(m)
  let closedShape = s.kind in {vkRect, vkEllipse} or (s.kind == vkPath and s.subs.len > 0 and s.subs.allIt(it.closed))
  if s.kind != vkLine and paintVisible(s.fill):
    var fillPolys: seq[seq[FPoint]]
    if s.kind == vkPath:
      for i, sub in s.subs:
        if i < polys.len and polys[i].len >= 3: fillPolys.add polys[i]
    else: fillPolys = polys
    if not closedShape and s.kind == vkPath:
      discard        # chemin ouvert : rempli quand même (comme SVG)
    let (ok, p) = shapePaint(s.fill, box, m, s.opacity)
    if ok: r.fillPolys(fillPolys, p, s.evenOdd)
  if paintVisible(s.stroke) and s.strokeWidth > 0:
    let (ok, p) = shapePaint(s.stroke, box, m, s.opacity)
    if ok:
      let w = s.strokeWidth * sScale
      var pattern: seq[float]
      for part in s.dash.replace(" ", ",").split(','):
        try:
          if part.strip.len > 0: pattern.add parseFloat(part.strip) * sScale
        except ValueError: discard
      for i, poly in polys:
        let closed = s.kind in {vkRect, vkEllipse} or (s.kind == vkPath and i < s.subs.len and s.subs[i].closed)
        if pattern.len > 0:
          for piece in dashed(poly, closed, pattern): r.fillPolys(strokePolys(piece, w, false), p)
        else:
          r.fillPolys(strokePolys(poly, w, closed), p)
      if s.kind in {vkLine, vkPath} and polys.len > 0 and polys[0].len >= 2:
        let a = polys[0]
        let sz = max(8.0 * sScale, w * 3.2)
        if s.arrowEnd: r.fillPolys(@[arrowPoly(a[^1], a[^2], sz)], p)
        if s.arrowStart: r.fillPolys(@[arrowPoly(a[0], a[1], sz)], p)

proc onRaster(s: VShape, r: Raster, m: Affine): bool =
  ## Vrai si la forme peut toucher le raster (boîte transformée, marges du trait, de
  ## l'ombre et des jambages) : les formes hors champ ne sont ni rastérisées ni décodées.
  let b = s.bounds
  var mg = max(0.0, s.strokeWidth) + 2
  if s.shadow: mg += 30
  if s.kind == vkText: mg += s.fontSize * 0.6
  if s.arrowStart or s.arrowEnd: mg += 12 + s.strokeWidth * 3
  var x0 = Inf
  var y0 = Inf
  var x1 = -Inf
  var y1 = -Inf
  for (px, py) in [(b.x - mg, b.y - mg), (b.x + b.w + mg, b.y - mg), (b.x + b.w + mg, b.y + b.h + mg), (b.x - mg, b.y + b.h + mg)]:
    let q = m.apply(px, py)
    x0 = min(x0, q.x); y0 = min(y0, q.y); x1 = max(x1, q.x); y1 = max(y1, q.y)
  not (x1 < 0 or y1 < 0 or x0 > r.w.float or y0 > r.h.float)

proc renderScene*(sc: VScene, r: var Raster, m: Affine, skip: HashSet[string] = initHashSet[string](),
                  depth = 0) =
  ## Dessine les formes visibles (ordre des calques, puis ordre des formes) ; les formes
  ## entièrement hors du raster sont ignorées (grandes scènes : galeries de pages).
  var bg: Gradient
  if sc.background.len > 0:
    let bbox = (x: 0.0, y: 0.0, w: sc.width, h: sc.height)
    let (ok, p) = shapePaint(sc.background, bbox, m, 1)
    if ok:
      r.fillPolys(@[roundRectPts(0, 0, sc.width, sc.height, 0, m)], p)
  discard bg
  var order: seq[int]
  for li in 0 ..< sc.layers.len: order.add li
  # formes sans calque connu : avec le premier calque
  for li in order:
    if not sc.layers[li].visible: continue
    for s in sc.shapes:
      if s.id in skip or s.hidden: continue
      let k = sc.layerOf(s.layer)
      let lk = if k < 0: 0 else: k
      if lk != li: continue
      if not s.onRaster(r, m): continue
      renderShape(sc, s, r, m, depth)
  if sc.layers.len == 0:
    for s in sc.shapes:
      if s.id notin skip and not s.hidden and s.onRaster(r, m): renderShape(sc, s, r, m, depth)

type BandJob = object
  sc: VScene
  m: Affine
  skip: ptr HashSet[string]
  w, y0, h: int
  bg: VColor
  dest: ptr UncheckedArray[uint8]

proc renderBand(j: ptr BandJob) {.thread.} =
  ## Une bande horizontale : la scène entière, décalée ; les formes hors bande sont
  ## écartées par onRaster, le texte passe par le verrou des polices.
  {.cast(gcsafe).}:
    var r = newRaster(j.w, j.h, j.bg)
    renderScene(j.sc, r, mul(translateM(0, -j.y0.float), j.m), j.skip[])
    r.toRgba8Into(j.dest, j.y0 * j.w * 4)

var renderThreads* {.global.} = 0   ## nombre de fils de rendu (0 : selon les cœurs, au plus 8)

proc renderRgba8*(sc: VScene, w, h: int, m: Affine, skip: HashSet[string] = initHashSet[string](),
                  bg = VColor()): seq[uint8] =
  ## Rendu en octets RVBA, réparti en bandes sur plusieurs cœurs (même résultat, au pixel
  ## près, qu'un rendu d'un seul tenant).
  result = newSeq[uint8](max(1, w) * max(1, h) * 4)
  if w <= 0 or h <= 0: return
  let dest = cast[ptr UncheckedArray[uint8]](addr result[0])
  var n = if renderThreads > 0: renderThreads else: min(8, countProcessors())
  n = clamp(min(n, h div 64), 1, 16)
  var sk = skip
  if n <= 1:
    var j = BandJob(sc: sc, m: m, skip: addr sk, w: w, y0: 0, h: h, bg: bg, dest: dest)
    renderBand(addr j)
    return
  var jobs = newSeq[BandJob](n)
  var ths = newSeq[Thread[ptr BandJob]](n - 1)
  for i in 0 ..< n:
    let y0 = h * i div n
    let y1 = h * (i + 1) div n
    jobs[i] = BandJob(sc: sc, m: m, skip: addr sk, w: w, y0: y0, h: y1 - y0, bg: bg, dest: dest)
  for i in 0 ..< n - 1:
    createThread(ths[i], renderBand, addr jobs[i + 1])
  renderBand(addr jobs[0])          # la première bande sur le fil appelant
  joinThreads(ths)

proc renderToRgba*(sc: VScene, w, h: int, bg = VColor()): seq[uint8] =
  ## Rendu de toute la scène dans w×h pixels (mise à l'échelle sans déformation, centrée).
  if sc.width > 0 and sc.height > 0:
    let k = min(w.float / sc.width, h.float / sc.height)
    let m = mul(translateM((w.float - sc.width * k) / 2, (h.float - sc.height * k) / 2), scaleM(k, k))
    return renderRgba8(sc, w, h, m, bg = bg)
  newRaster(w, h, bg).toRgba8

#
# tests de sélection
#

proc pointInPolys(polys: seq[seq[FPoint]], x, y: float, evenOdd: bool): bool =
  var wind = 0
  var cross = 0
  for poly in polys:
    let n = poly.len
    for i in 0 ..< n:
      let a = poly[i]
      let b = poly[(i + 1) mod n]
      if (a.y <= y) != (b.y <= y):
        let t = (y - a.y) / (b.y - a.y)
        if a.x + t * (b.x - a.x) > x:
          inc cross
          wind += (if b.y > a.y: 1 else: -1)
  if evenOdd: (cross and 1) == 1 else: wind != 0

proc distToPoly(poly: seq[FPoint], x, y: float, closed: bool): float =
  result = Inf
  let n = poly.len
  if n == 1: return hypot(poly[0].x - x, poly[0].y - y)
  let segs = if closed: n else: n - 1
  for i in 0 ..< segs:
    let a = poly[i]
    let b = poly[(i + 1) mod n]
    let dx = b.x - a.x
    let dy = b.y - a.y
    let L2 = dx*dx + dy*dy
    let t = if L2 < 1e-12: 0.0 else: clamp(((x - a.x)*dx + (y - a.y)*dy) / L2, 0, 1)
    result = min(result, hypot(a.x + t*dx - x, a.y + t*dy - y))

proc hitShape*(s: VShape, x, y, tol: float): bool =
  ## Vrai si le point (scène) touche la forme (tol : tolérance en unités de la scène).
  let b = s.bounds
  if x < b.x - tol - s.strokeWidth or y < b.y - tol - s.strokeWidth or
     x > b.x + b.w + tol + s.strokeWidth or y > b.y + b.h + tol + s.strokeWidth: return false
  case s.kind
  of vkText, vkImage: true
  of vkRect, vkEllipse:
    let polys = s.outline(Identity)
    if paintVisible(s.fill) and pointInPolys(polys, x, y, false): return true
    distToPoly(polys[0], x, y, true) <= tol + s.strokeWidth / 2
  of vkLine, vkPath:
    let polys = s.outline(Identity)
    if s.kind == vkPath and paintVisible(s.fill) and pointInPolys(polys, x, y, s.evenOdd): return true
    for i, p in polys:
      let closed = s.kind == vkPath and i < s.subs.len and s.subs[i].closed
      if distToPoly(p, x, y, closed) <= tol + s.strokeWidth / 2: return true
    false

#
# lecture SVG
#

type
  XNode = ref object
    tag: string
    attrs: Table[string, string]
    kids: seq[XNode]
    text: string

proc xmlUnescape(s: string): string =
  if '&' notin s: return s
  result = s.multiReplace(("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&#39;", "'"),
                          ("&nbsp;", " "))
  var i = 0
  var o = ""
  while i < result.len:
    if result[i] == '&' and i + 2 < result.len and result[i + 1] == '#':
      let e = result.find(';', i)
      if e > 0:
        let num = result[i + 2 ..< e]
        try:
          let v = if num.startsWith("x"): parseHexInt(num[1 .. ^1]) else: parseInt(num)
          o.add $Rune(v)
          i = e + 1
          continue
        except ValueError: discard
    o.add result[i]
    inc i
  result = o.replace("&amp;", "&")

proc parseXml(s: string): XNode =
  ## Analyseur XML minimal (éléments, attributs, texte ; commentaires, CDATA, <?…?> ignorés).
  result = XNode(tag: "#document")
  var stack = @[result]
  var i = 0
  let n = s.len
  while i < n:
    if s[i] == '<':
      if s.continuesWith("<!--", i):
        let e = s.find("-->", i + 4)
        i = if e < 0: n else: e + 3
        continue
      if s.continuesWith("<![CDATA[", i):
        let e = s.find("]]>", i + 9)
        let t = if e < 0: s[i + 9 .. ^1] else: s[i + 9 ..< e]
        stack[^1].text.add t
        i = if e < 0: n else: e + 3
        continue
      if s.continuesWith("<?", i) or s.continuesWith("<!", i):
        let e = s.find('>', i)
        i = if e < 0: n else: e + 1
        continue
      if s.continuesWith("</", i):
        let e = s.find('>', i)
        if stack.len > 1: stack.setLen(stack.len - 1)
        i = if e < 0: n else: e + 1
        continue
      # balise ouvrante
      var j = i + 1
      while j < n and s[j] notin {' ', '\t', '\n', '\r', '/', '>'}: inc j
      let node = XNode(tag: s[i + 1 ..< j].toLowerAscii)
      if ':' in node.tag: node.tag = node.tag.split(':')[^1]
      var selfClose = false
      while j < n:
        while j < n and s[j] in {' ', '\t', '\n', '\r'}: inc j
        if j >= n: break
        if s[j] == '/':
          selfClose = true
          inc j
          continue
        if s[j] == '>':
          inc j
          break
        var k = j
        while k < n and s[k] notin {'=', ' ', '\t', '\n', '\r', '>', '/'}: inc k
        let name = s[j ..< k].toLowerAscii
        j = k
        while j < n and s[j] in {' ', '\t', '\n', '\r'}: inc j
        var value = ""
        if j < n and s[j] == '=':
          inc j
          while j < n and s[j] in {' ', '\t', '\n', '\r'}: inc j
          if j < n and s[j] in {'"', '\''}:
            let q = s[j]
            let e = s.find(q, j + 1)
            value = if e < 0: s[j + 1 .. ^1] else: s[j + 1 ..< e]
            j = if e < 0: n else: e + 1
          else:
            var e = j
            while e < n and s[e] notin {' ', '>', '\t', '\n'}: inc e
            value = s[j ..< e]
            j = e
        if name.len > 0: node.attrs[name] = xmlUnescape(value)
      stack[^1].kids.add node
      if not selfClose: stack.add node
      i = j
    else:
      let e = s.find('<', i)
      let t = if e < 0: s[i .. ^1] else: s[i ..< e]
      stack[^1].text.add xmlUnescape(t)
      i = if e < 0: n else: e

proc numbersIn(s: string): seq[float] =
  var i = 0
  let n = s.len
  while i < n:
    while i < n and s[i] notin {'0'..'9', '-', '+', '.'}: inc i
    if i >= n: break
    var j = i
    if s[j] in {'-', '+'}: inc j
    var dot = false
    while j < n and (s[j] in {'0'..'9'} or (s[j] == '.' and not dot)):
      if s[j] == '.': dot = true
      inc j
    if j < n and s[j] in {'e', 'E'}:
      var k = j + 1
      if k < n and s[k] in {'-', '+'}: inc k
      if k < n and s[k] in {'0'..'9'}:
        j = k
        while j < n and s[j] in {'0'..'9'}: inc j
    try: result.add parseFloat(s[i ..< j])
    except ValueError: discard
    i = max(j, i + 1)

proc parseTransform*(s: string): Affine =
  result = Identity
  var i = 0
  while i < s.len:
    let a = s.find('(', i)
    if a < 0: break
    let b = s.find(')', a)
    if b < 0: break
    let name = s[i ..< a].strip(chars = {' ', ',', '\t', '\n'}).toLowerAscii
    let v = numbersIn(s[a + 1 ..< b])
    var t = Identity
    case name
    of "matrix":
      if v.len == 6: t = [v[0], v[1], v[2], v[3], v[4], v[5]]
    of "translate":
      if v.len >= 1: t = translateM(v[0], if v.len > 1: v[1] else: 0)
    of "scale":
      if v.len >= 1: t = scaleM(v[0], if v.len > 1: v[1] else: v[0])
    of "rotate":
      if v.len >= 1: t = rotateM(v[0], if v.len > 2: v[1] else: 0, if v.len > 2: v[2] else: 0)
    of "skewx":
      if v.len >= 1: t = [1.0, 0, tan(degToRad(v[0])), 1, 0, 0]
    of "skewy":
      if v.len >= 1: t = [1.0, tan(degToRad(v[0])), 0, 1, 0, 0]
    else: discard
    result = mul(result, t)
    i = b + 1

proc arcToCubics(x1, y1, rx0, ry0, phiDeg: float, large, sweep: bool, x2, y2: float): seq[array[6, float]] =
  ## Arc elliptique SVG en courbes de Bézier cubiques (c1x c1y c2x c2y x y).
  if (x1 == x2 and y1 == y2): return
  var rx = abs(rx0)
  var ry = abs(ry0)
  if rx < 1e-9 or ry < 1e-9:
    return @[[x1, y1, x2, y2, x2, y2]]
  let phi = degToRad(phiDeg)
  let cp = cos(phi)
  let sp = sin(phi)
  let dx = (x1 - x2) / 2
  let dy = (y1 - y2) / 2
  let x1p = cp * dx + sp * dy
  let y1p = -sp * dx + cp * dy
  var lam = (x1p*x1p) / (rx*rx) + (y1p*y1p) / (ry*ry)
  if lam > 1:
    rx *= sqrt(lam); ry *= sqrt(lam)
  var num = rx*rx*ry*ry - rx*rx*y1p*y1p - ry*ry*x1p*x1p
  if num < 0: num = 0
  var coef = sqrt(num / (rx*rx*y1p*y1p + ry*ry*x1p*x1p))
  if large == sweep: coef = -coef
  let cxp = coef * rx * y1p / ry
  let cyp = -coef * ry * x1p / rx
  let cx = cp * cxp - sp * cyp + (x1 + x2) / 2
  let cy = sp * cxp + cp * cyp + (y1 + y2) / 2
  proc ang(ux, uy, vx, vy: float): float =
    let d = arctan2(ux*vy - uy*vx, ux*vx + uy*vy)
    d
  let th1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
  var dth = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
  if not sweep and dth > 0: dth -= 2 * PI
  elif sweep and dth < 0: dth += 2 * PI
  let segs = max(1, int(ceil(abs(dth) / (PI / 2) - 1e-9)))
  let delta = dth / segs.float
  let t = 4.0 / 3.0 * tan(delta / 4)
  var th = th1
  for i in 0 ..< segs:
    let c1 = cos(th)
    let s1 = sin(th)
    let c2 = cos(th + delta)
    let s2 = sin(th + delta)
    proc pt(x, y: float): (float, float) = (cp * rx * x - sp * ry * y + cx, sp * rx * x + cp * ry * y + cy)
    let p1 = pt(c1 - t * s1, s1 + t * c1)
    let p2 = pt(c2 + t * s2, s2 - t * c2)
    let p3 = pt(c2, s2)
    result.add [p1[0], p1[1], p2[0], p2[1], p3[0], p3[1]]
    th += delta

proc parsePathData*(d: string): seq[VSub] =
  ## Données de chemin SVG en sous-chemins (courbes quadratiques et arcs convertis en cubiques).
  var subs: seq[VSub]
  var cur: VSub
  var x, y, sx, sy: float
  var lastCtrlX, lastCtrlY: float
  var lastCmd = ' '
  var i = 0
  let n = d.len
  proc flush() =
    if cur.pts.len > 0: subs.add cur
    cur = VSub()
  proc readNum(): (bool, float) =
    while i < n and d[i] in {' ', ',', '\t', '\n', '\r'}: inc i
    if i >= n: return (false, 0.0)
    if d[i] notin {'0'..'9', '-', '+', '.'}: return (false, 0.0)
    var j = i
    if d[j] in {'-', '+'}: inc j
    var dot = false
    while j < n and (d[j] in {'0'..'9'} or (d[j] == '.' and not dot)):
      if d[j] == '.': dot = true
      inc j
    if j < n and d[j] in {'e', 'E'}:
      var k = j + 1
      if k < n and d[k] in {'-', '+'}: inc k
      if k < n and d[k] in {'0'..'9'}:
        j = k
        while j < n and d[j] in {'0'..'9'}: inc j
    var v = 0.0
    try: v = parseFloat(d[i ..< j])
    except ValueError: discard
    i = j
    (true, v)
  proc readFlag(): (bool, bool) =
    while i < n and d[i] in {' ', ',', '\t', '\n', '\r'}: inc i
    if i < n and d[i] in {'0', '1'}:
      let f = d[i] == '1'
      inc i
      return (true, f)
    (false, false)
  proc lineTo(nx, ny: float) =
    cur.pts.add VPt(x: nx, y: ny)
    x = nx
    y = ny
  proc cubicTo(c1x, c1y, c2x, c2y, nx, ny: float) =
    if cur.pts.len == 0: cur.pts.add VPt(x: x, y: y)
    cur.pts[^1].ox = c1x - cur.pts[^1].x
    cur.pts[^1].oy = c1y - cur.pts[^1].y
    cur.pts.add VPt(x: nx, y: ny, ix: c2x - nx, iy: c2y - ny)
    lastCtrlX = c2x
    lastCtrlY = c2y
    x = nx
    y = ny
  var cmd = ' '
  while i < n:
    while i < n and d[i] in {' ', ',', '\t', '\n', '\r'}: inc i
    if i >= n: break
    if d[i] in {'a'..'z', 'A'..'Z'}:
      cmd = d[i]
      inc i
    elif cmd == ' ': break
    let rel = cmd in {'a'..'z'}
    let up = cmd.toUpperAscii
    case up
    of 'M':
      let (ok1, a) = readNum()
      let (ok2, b) = readNum()
      if not (ok1 and ok2): break
      flush()
      let nx = if rel: x + a else: a
      let ny = if rel: y + b else: b
      cur.pts.add VPt(x: nx, y: ny)
      x = nx; y = ny; sx = nx; sy = ny
      cmd = if rel: 'l' else: 'L'
      lastCmd = 'M'
      continue
    of 'L':
      let (ok1, a) = readNum()
      let (ok2, b) = readNum()
      if not (ok1 and ok2): break
      if cur.pts.len == 0: cur.pts.add VPt(x: x, y: y)
      lineTo(if rel: x + a else: a, if rel: y + b else: b)
    of 'H':
      let (ok1, a) = readNum()
      if not ok1: break
      if cur.pts.len == 0: cur.pts.add VPt(x: x, y: y)
      lineTo(if rel: x + a else: a, y)
    of 'V':
      let (ok1, a) = readNum()
      if not ok1: break
      if cur.pts.len == 0: cur.pts.add VPt(x: x, y: y)
      lineTo(x, if rel: y + a else: a)
    of 'C':
      var v: array[6, float]
      var ok = true
      for k in 0 .. 5:
        let (o, a) = readNum()
        if not o: ok = false
        v[k] = a
      if not ok: break
      if rel:
        for k in 0 .. 2:
          v[2*k] += x; v[2*k+1] += y
      cubicTo(v[0], v[1], v[2], v[3], v[4], v[5])
    of 'S':
      var v: array[4, float]
      var ok = true
      for k in 0 .. 3:
        let (o, a) = readNum()
        if not o: ok = false
        v[k] = a
      if not ok: break
      if rel:
        v[0] += x; v[1] += y; v[2] += x; v[3] += y
      var c1x = x
      var c1y = y
      if lastCmd in {'C', 'S'}:
        c1x = 2 * x - lastCtrlX
        c1y = 2 * y - lastCtrlY
      cubicTo(c1x, c1y, v[0], v[1], v[2], v[3])
    of 'Q', 'T':
      var qx, qy, nx, ny: float
      if up == 'Q':
        var v: array[4, float]
        var ok = true
        for k in 0 .. 3:
          let (o, a) = readNum()
          if not o: ok = false
          v[k] = a
        if not ok: break
        if rel:
          v[0] += x; v[1] += y; v[2] += x; v[3] += y
        qx = v[0]; qy = v[1]; nx = v[2]; ny = v[3]
      else:
        let (o1, a) = readNum()
        let (o2, b) = readNum()
        if not (o1 and o2): break
        nx = if rel: x + a else: a
        ny = if rel: y + b else: b
        if lastCmd in {'Q', 'T'}:
          qx = 2 * x - lastCtrlX
          qy = 2 * y - lastCtrlY
        else:
          qx = x; qy = y
      let c1x = x + 2 / 3 * (qx - x)
      let c1y = y + 2 / 3 * (qy - y)
      let c2x = nx + 2 / 3 * (qx - nx)
      let c2y = ny + 2 / 3 * (qy - ny)
      cubicTo(c1x, c1y, c2x, c2y, nx, ny)
      lastCtrlX = qx
      lastCtrlY = qy
    of 'A':
      let (o1, rx) = readNum()
      let (o2, ry) = readNum()
      let (o3, rot) = readNum()
      let (o4, lg) = readFlag()
      let (o5, sw) = readFlag()
      let (o6, a) = readNum()
      let (o7, b) = readNum()
      if not (o1 and o2 and o3 and o4 and o5 and o6 and o7): break
      let nx = if rel: x + a else: a
      let ny = if rel: y + b else: b
      if cur.pts.len == 0: cur.pts.add VPt(x: x, y: y)
      let cs = arcToCubics(x, y, rx, ry, rot, lg, sw, nx, ny)
      if cs.len == 0: lineTo(nx, ny)
      for c in cs: cubicTo(c[0], c[1], c[2], c[3], c[4], c[5])
    of 'Z':
      if cur.pts.len > 0:
        cur.closed = true
        # dernier nœud confondu avec le premier : fusion
        if cur.pts.len > 1 and abs(cur.pts[^1].x - cur.pts[0].x) < 1e-6 and abs(cur.pts[^1].y - cur.pts[0].y) < 1e-6:
          cur.pts[0].ix = cur.pts[^1].ix
          cur.pts[0].iy = cur.pts[^1].iy
          cur.pts.setLen(cur.pts.len - 1)
      flush()
      x = sx; y = sy
      cur.pts = @[]
      lastCmd = 'Z'
      # une commande suivante sans M repart du point de départ
      cur.pts.add VPt(x: x, y: y)
      cmd = ' '
      continue
    else:
      inc i
      continue
    lastCmd = up
  if cur.pts.len > 1 or (cur.pts.len == 1 and cur.closed): subs.add cur
  # retire les sous-chemins réduits à un point laissés par Z
  for s in subs:
    if s.pts.len > 1: result.add s

type StyleState = object
  fill, stroke: string
  color: string                  # couleur courante (« currentColor »)
  strokeWidth, opacity, fontSize: float
  font, align, layer, group, dash: string
  bold, italic, hidden: bool
  m: Affine

proc styleMap(at: Table[string, string]): Table[string, string] =
  result = at
  if at.hasKey("style"):
    for decl in at["style"].split(';'):
      let k = decl.find(':')
      if k > 0: result[decl[0 ..< k].strip.toLowerAscii] = decl[k + 1 .. ^1].strip

proc num(at: Table[string, string], k: string, d = 0.0): float =
  if not at.hasKey(k): return d
  let v = numbersIn(at[k])
  if v.len == 0: d else: v[0]

proc parseSvgScene*(code: string, base = ""): VScene =
  ## Lit un document SVG en scène modifiable (les transformations sont appliquées aux
  ## coordonnées : rotation conservée pour les boîtes, sinon conversion en chemin).
  result = newScene(0, 0)
  result.base = base
  let sc = result
  let doc = parseXml(code)
  var gradients: Table[string, string]
  # dégradés (premier et dernier arrêt)
  proc collect(nd: XNode) =
    if nd.tag == "lineargradient" and nd.attrs.hasKey("id"):
      var stops: seq[string]
      for k in nd.kids:
        if k.tag == "stop":
          let st = styleMap(k.attrs)
          var c = st.getOrDefault("stop-color", "#000000")
          if st.hasKey("stop-opacity"):
            var ok: bool
            var col = parseColor(c, ok)
            if ok:
              col.a = num(st, "stop-opacity", 1)
              c = hexColor(col)
          stops.add c
      if stops.len >= 1:
        let x1 = num(nd.attrs, "x1", 0)
        let y1 = num(nd.attrs, "y1", 0)
        var x2 = num(nd.attrs, "x2", 1)
        var y2 = num(nd.attrs, "y2", 0)
        if nd.attrs.hasKey("x2") and nd.attrs["x2"].endsWith("%"): x2 /= 100
        if nd.attrs.hasKey("y2") and nd.attrs["y2"].endsWith("%"): y2 /= 100
        let ang = radToDeg(arctan2(y2 - y1, x2 - x1))
        gradients[nd.attrs["id"]] = "linear(" & formatFloat(ang, ffDecimal, 1) & "," & stops[0] & "," & stops[^1] & ")"
    for k in nd.kids: collect(k)
  collect(doc)
  # éléments nommés (cibles de <use href="#id">)
  var ids: Table[string, XNode]
  proc index(nd: XNode) =
    if nd.attrs.hasKey("id") and not ids.hasKey(nd.attrs["id"]): ids[nd.attrs["id"]] = nd
    for k in nd.kids: index(k)
  index(doc)
  var useDepth = 0
  proc paintOf(v, inherited: string): string =
    let t = v.strip
    if t.startsWith("url("):
      let a = t.find('#')
      let b = t.find(')')
      if a > 0 and b > a:
        let id = t[a + 1 ..< b].strip(chars = {'\'', '"', ' '})
        return gradients.getOrDefault(id, "#808080")
      return "#808080"
    if t == "inherit": return inherited
    t
  var root: XNode
  proc findSvg(nd: XNode): XNode =
    if nd.tag == "svg": return nd
    for k in nd.kids:
      let r = findSvg(k)
      if r != nil: return r
  root = findSvg(doc)
  if root == nil: raise newException(ValueError, "pas d'élément <svg>")
  var m0 = Identity
  let ra = root.attrs
  var w = num(ra, "width", 0)
  var h = num(ra, "height", 0)
  if ra.hasKey("width") and ra["width"].endsWith("%"): w = 0
  if ra.hasKey("height") and ra["height"].endsWith("%"): h = 0
  if ra.hasKey("viewbox"):
    let vb = numbersIn(ra["viewbox"])
    if vb.len == 4 and vb[2] > 0 and vb[3] > 0:
      if w <= 0: w = vb[2]
      if h <= 0: h = vb[3]
      m0 = mul(scaleM(w / vb[2], h / vb[3]), translateM(-vb[0], -vb[1]))
  if w <= 0: w = 800
  if h <= 0: h = 600
  sc.width = w
  sc.height = h
  sc.layers = @[]
  var groupSeq = 0
  var usedIds = initHashSet[string]()
  proc applyAttrs(st: var StyleState, at: Table[string, string]) =
    let m = styleMap(at)
    if m.hasKey("color") and m["color"].toLowerAscii notin ["inherit", "currentcolor"]: st.color = m["color"]
    let curCol = if st.color.len > 0: st.color else: "#000000"
    proc cur(v: string): string =
      if v.strip.toLowerAscii == "currentcolor": curCol else: v
    if m.hasKey("fill"): st.fill = paintOf(cur(m["fill"]), st.fill)
    if m.hasKey("stroke"): st.stroke = paintOf(cur(m["stroke"]), st.stroke)
    if m.hasKey("stroke-width"): st.strokeWidth = num(m, "stroke-width", 1)
    if m.hasKey("opacity"): st.opacity *= num(m, "opacity", 1)
    if m.hasKey("fill-opacity") and st.fill notin ["", "none"] and not st.fill.startsWith("linear"):
      var ok: bool
      var c = parseColor(st.fill, ok)
      if ok:
        c.a *= num(m, "fill-opacity", 1)
        st.fill = hexColor(c)
    if m.hasKey("stroke-opacity") and st.stroke notin ["", "none"] and not st.stroke.startsWith("linear"):
      var ok: bool
      var c = parseColor(st.stroke, ok)
      if ok:
        c.a *= num(m, "stroke-opacity", 1)
        st.stroke = hexColor(c)
    if m.hasKey("stroke-dasharray"): st.dash = (if m["stroke-dasharray"] == "none": "" else: m["stroke-dasharray"])
    if m.hasKey("font-size"): st.fontSize = num(m, "font-size", st.fontSize)
    if m.hasKey("font-family"): st.font = m["font-family"].split(',')[0].strip(chars = {'\'', '"', ' '})
    if m.hasKey("font-weight"):
      let fw = m["font-weight"]
      st.bold = fw == "bold" or fw == "bolder" or (fw.len > 0 and fw[0] in {'6'..'9'})
    if m.hasKey("font-style"): st.italic = m["font-style"] in ["italic", "oblique"]
    if m.hasKey("text-anchor"):
      st.align = case m["text-anchor"]
                 of "middle": "centre"
                 of "end": "droite"
                 else: "gauche"
    if m.hasKey("display") and m["display"] == "none": st.hidden = true
    if m.hasKey("visibility") and m["visibility"] == "hidden": st.hidden = true
    if at.hasKey("transform"): st.m = mul(st.m, parseTransform(at["transform"]))
  proc finish(s: VShape, nd: XNode, st: StyleState) =
    s.fill = (if st.fill.len == 0: "#000000" else: st.fill)
    s.stroke = (if st.stroke.len == 0: "none" else: st.stroke)
    s.strokeWidth = st.strokeWidth * scaleOf(st.m)
    s.opacity = st.opacity
    s.dash = st.dash
    s.hidden = st.hidden
    s.layer = st.layer
    s.group = st.group
    if nd.attrs.hasKey("id"): s.id = nd.attrs["id"]
    if nd.attrs.hasKey("data-nom"): s.name = nd.attrs["data-nom"]
    if nd.attrs.hasKey("data-composant"): s.data = nd.attrs["data-composant"]
    if nd.attrs.hasKey("data-ombre"): s.shadow = true
    if nd.attrs.hasKey("data-verrou"): s.locked = true
    if nd.attrs.hasKey("marker-end") or nd.attrs.hasKey("data-fleche-fin"): s.arrowEnd = true
    if nd.attrs.hasKey("marker-start") or nd.attrs.hasKey("data-fleche-debut"): s.arrowStart = true
    # identifiants uniques : ensemble (une recherche linéaire par forme rendait la lecture quadratique)
    if s.id in usedIds: s.id = newId()
    usedIds.incl s.id
    sc.shapes.add s
  proc boxed(s: VShape, x, y, w, h: float, m: Affine): VShape =
    ## Boîte (x, y, w, h) transformée par m : translation et échelle appliquées, rotation
    ## conservée ; cisaillement : nil (l'appelant convertit en chemin).
    let det = m[0]*m[3] - m[1]*m[2]
    let sx = hypot(m[0], m[1])
    let sy = if sx > 1e-12: det / sx else: 0.0
    let ang = radToDeg(arctan2(m[1], m[0]))
    let shear = if sx > 1e-12: (m[0]*m[2] + m[1]*m[3]) / (sx * sx) else: 0.0
    if abs(shear) > 1e-6 or sy <= 0: return nil
    let c = m.apply(x + w / 2, y + h / 2)
    s.w = w * sx
    s.h = h * sy
    s.x = c.x - s.w / 2
    s.y = c.y - s.h / 2
    s.rotation = (if abs(ang) < 1e-6: 0.0 else: ang)
    s
  proc toPath(polyPts: seq[VSub], m: Affine): VShape =
    let s = newShape(vkPath)
    for sub in polyPts:
      var t = sub
      for p in t.pts.mitems:
        let q = m.apply(p.x, p.y)
        let i = m.applyVec(p.ix, p.iy)
        let o = m.applyVec(p.ox, p.oy)
        p.x = q.x; p.y = q.y; p.ix = i.x; p.iy = i.y; p.ox = o.x; p.oy = o.y
      s.subs.add t
    s.syncPathBox
    s
  proc rectSubs(x, y, w, h, r: float): seq[VSub] =
    if r <= 0:
      return @[VSub(closed: true, pts: @[VPt(x: x, y: y), VPt(x: x + w, y: y), VPt(x: x + w, y: y + h), VPt(x: x, y: y + h)])]
    let k = 0.5523 * r
    @[VSub(closed: true, pts: @[
      VPt(x: x + r, y: y, ix: -k), VPt(x: x + w - r, y: y, ox: k), VPt(x: x + w, y: y + r, iy: -k),
      VPt(x: x + w, y: y + h - r, oy: k), VPt(x: x + w - r, y: y + h, ix: k), VPt(x: x + r, y: y + h, ox: -k),
      VPt(x: x, y: y + h - r, iy: k), VPt(x: x, y: y + r, oy: -k)])]
  proc ellipseSubs(cx, cy, rx, ry: float): seq[VSub] =
    let kx = 0.5523 * rx
    let ky = 0.5523 * ry
    @[VSub(closed: true, pts: @[
      VPt(x: cx + rx, y: cy, iy: -ky, oy: ky, smooth: true), VPt(x: cx, y: cy + ry, ix: kx, ox: -kx, smooth: true),
      VPt(x: cx - rx, y: cy, iy: ky, oy: -ky, smooth: true), VPt(x: cx, y: cy - ry, ix: -kx, ox: kx, smooth: true)])]
  proc walk(nd: XNode, st0: StyleState, inDefs: bool) =
    var st = st0
    case nd.tag
    of "defs", "clippath", "mask", "pattern", "symbol", "marker", "style", "lineargradient",
       "radialgradient", "title", "desc", "metadata", "script":
      return
    else: discard
    st.applyAttrs(nd.attrs)
    case nd.tag
    of "g", "svg", "a", "switch":
      if nd != root and nd.tag == "svg": discard
      if nd.attrs.hasKey("data-calque"):
        st.layer = nd.attrs["data-calque"]
        if sc.layerOf(st.layer) < 0:
          sc.layers.add VLayer(name: st.layer, visible: not (nd.attrs.getOrDefault("display") == "none"),
                               locked: nd.attrs.hasKey("data-verrou"))
        st.hidden = false
      elif nd.attrs.hasKey("data-groupe"):
        st.group = nd.attrs["data-groupe"]
      elif nd.tag == "g" and nd.kids.len > 1 and nd != root:
        inc groupSeq
        st.group = (if nd.attrs.hasKey("id"): nd.attrs["id"] else: "g" & $groupSeq)
      for k in nd.kids: walk(k, st, inDefs)
    of "rect":
      let a = styleMap(nd.attrs)
      let x = num(a, "x")
      let y = num(a, "y")
      let w = num(a, "width")
      let h = num(a, "height")
      if w <= 0 or h <= 0: return
      var r = max(num(a, "rx", 0), num(a, "ry", 0))
      if not a.hasKey("rx") and a.hasKey("ry"): r = num(a, "ry")
      var s = newShape(vkRect)
      if boxed(s, x, y, w, h, st.m) != nil:
        s.rx = r * hypot(st.m[0], st.m[1])
      else:
        s = toPath(rectSubs(x, y, w, h, r), st.m)
      finish(s, nd, st)
    of "circle", "ellipse":
      let a = styleMap(nd.attrs)
      let cx = num(a, "cx")
      let cy = num(a, "cy")
      let rx = if nd.tag == "circle": num(a, "r") else: num(a, "rx")
      let ry = if nd.tag == "circle": num(a, "r") else: num(a, "ry")
      if rx <= 0 or ry <= 0: return
      var s = newShape(vkEllipse)
      if boxed(s, cx - rx, cy - ry, 2 * rx, 2 * ry, st.m) == nil:
        s = toPath(ellipseSubs(cx, cy, rx, ry), st.m)
      finish(s, nd, st)
    of "line":
      let a = styleMap(nd.attrs)
      let s = toPath(@[VSub(pts: @[VPt(x: num(a, "x1"), y: num(a, "y1")), VPt(x: num(a, "x2"), y: num(a, "y2"))])], st.m)
      s.kind = vkLine
      var st2 = st
      if st2.stroke.len == 0 or st2.stroke == "none": st2.stroke = "#000000"
      finish(s, nd, st2)
      s.fill = "none"
    of "polyline", "polygon":
      let v = numbersIn(nd.attrs.getOrDefault("points"))
      var sub = VSub(closed: nd.tag == "polygon")
      var k = 0
      while k + 1 < v.len:
        sub.pts.add VPt(x: v[k], y: v[k + 1])
        k += 2
      if sub.pts.len < 2: return
      let s = toPath(@[sub], st.m)
      finish(s, nd, st)
    of "path":
      let subs = parsePathData(nd.attrs.getOrDefault("d"))
      if subs.len == 0: return
      let s = toPath(subs, st.m)
      s.evenOdd = styleMap(nd.attrs).getOrDefault("fill-rule") == "evenodd"
      finish(s, nd, st)
      if subs.len == 2 and not subs[0].closed and subs[0].pts.len == 2 and st.fill in ["", "none"]:
        discard
    of "text":
      var lines: seq[string]
      var firstX = num(nd.attrs, "x")
      var firstY = num(nd.attrs, "y")
      var gotPos = nd.attrs.hasKey("x") or nd.attrs.hasKey("y")
      var size = st.fontSize
      var bold = st.bold
      if nd.text.strip.len > 0: lines.add nd.text.strip
      for k in nd.kids:
        if k.tag == "tspan":
          let ks = styleMap(k.attrs)
          if ks.hasKey("font-size"): size = num(ks, "font-size", size)
          if ks.hasKey("font-weight") and ks["font-weight"].len > 0: bold = ks["font-weight"] == "bold" or ks["font-weight"][0] in {'6'..'9'}
          if not gotPos and (k.attrs.hasKey("x") or k.attrs.hasKey("y")):
            firstX = num(k.attrs, "x", firstX)
            firstY = num(k.attrs, "y", firstY)
            gotPos = true
          lines.add k.text
      if lines.len == 0: return
      let s = newShape(vkText)
      s.text = lines.join("\n")
      s.font = (if st.font.len > 0: st.font else: "Poppins")
      s.bold = bold
      s.italic = st.italic
      s.align = (if st.align.len > 0: st.align else: "gauche")
      let k = hypot(st.m[0], st.m[1])
      s.fontSize = size * k
      if nd.attrs.hasKey("data-interligne"): s.lineHeight = num(nd.attrs, "data-interligne", 1.25)
      if nd.attrs.hasKey("data-boite"):
        let b = numbersIn(nd.attrs["data-boite"])
        if b.len >= 3:
          let p = st.m.apply(b[0], b[1])
          s.x = p.x; s.y = p.y; s.w = b[2] * k
      else:
        let p = st.m.apply(firstX, firstY)
        s.w = 0
        var mw = 0.0
        for l in lines: mw = max(mw, measureText(s.font, s.fontSize, s.bold, s.italic, l))
        s.x = case s.align
              of "centre": p.x - mw / 2
              of "droite": p.x - mw
              else: p.x
        s.y = p.y - s.fontSize * 0.95 - (s.lineStep - s.fontSize) / 2
      let ang = radToDeg(arctan2(st.m[1], st.m[0]))
      if abs(ang) > 1e-6: s.rotation = ang
      finish(s, nd, st)
      s.fill = (if st.fill.len == 0 or st.fill == "none": "#000000" else: st.fill)
      s.stroke = "none"
      s.fitTextHeight
    of "use":
      # occurrence d'un symbole ou d'un élément nommé : <use href="#id" x y width height>
      var href = nd.attrs.getOrDefault("href", nd.attrs.getOrDefault("xlink:href"))
      if not href.startsWith("#") or useDepth > 8: return
      href = href[1 .. ^1]
      if not ids.hasKey(href): return
      let target = ids[href]
      if target == nd: return
      var st2 = st
      st2.m = mul(st2.m, translateM(num(nd.attrs, "x"), num(nd.attrs, "y")))
      inc groupSeq
      st2.group = (if nd.attrs.hasKey("id"): nd.attrs["id"] else: "use" & $groupSeq)
      inc useDepth
      if target.tag == "symbol":
        let vb = numbersIn(target.attrs.getOrDefault("viewbox"))
        if vb.len == 4 and vb[2] > 0 and vb[3] > 0:
          let w = num(nd.attrs, "width", num(target.attrs, "width", vb[2]))
          let h = num(nd.attrs, "height", num(target.attrs, "height", vb[3]))
          # preserveAspectRatio par défaut : xMidYMid meet
          let k = min(w / vb[2], h / vb[3])
          st2.m = mul(st2.m, mul(translateM((w - vb[2] * k) / 2, (h - vb[3] * k) / 2),
                                 mul(scaleM(k, k), translateM(-vb[0], -vb[1]))))
        st2.applyAttrs(target.attrs)
        for k in target.kids: walk(k, st2, inDefs)
      else:
        walk(target, st2, inDefs)
      dec useDepth
    of "image":
      let a = styleMap(nd.attrs)
      let href = if nd.attrs.hasKey("href"): nd.attrs["href"] else: nd.attrs.getOrDefault("xlink:href", nd.attrs.getOrDefault("href"))
      let s = newShape(vkImage)
      s.href = href
      var w = num(a, "width")
      var h = num(a, "height")
      if w <= 0 or h <= 0:
        let img = loadRgba(resolveHref(sc, href))
        if w <= 0: w = img.w.float
        if h <= 0: h = img.h.float
      if boxed(s, num(a, "x"), num(a, "y"), w, h, st.m) == nil: return
      finish(s, nd, st)
      s.fill = "none"
      s.stroke = "none"
    else:
      for k in nd.kids: walk(k, st, inDefs)
  var st = StyleState(fill: "#000000", stroke: "none", strokeWidth: 1, opacity: 1, fontSize: 16,
                      font: "Poppins", m: m0)
  walk(root, st, false)
  if sc.layers.len == 0: sc.layers.add VLayer(name: "Calque 1", visible: true)
  for s in sc.shapes:
    if s.layer.len == 0: s.layer = sc.layers[0].name
  # fond : premier rectangle couvrant toute la scène marqué data-fond
  if sc.shapes.len > 0 and sc.shapes[0].kind == vkRect and sc.shapes[0].id == "fond":
    sc.background = sc.shapes[0].fill
    sc.shapes.delete(0)

#
# planches de symboles
#

type SvgSymbol* = tuple[id, title, svg: string; w, h: float]

proc extractSymbols*(code: string, color = "", size = 256.0): seq[SvgSymbol] =
  ## Découpe une planche de symboles (<symbol id=… viewBox=…>) en SVG autonomes : le contenu
  ## d'origine est recopié tel quel (casse, dégradés), les attributs de présentation de la racine
  ## et du symbole sont reportés sur un groupe, les dégradés et symboles référencés sont joints ;
  ## `color` (si non vide) devient la couleur courante du groupe (valeur de « currentColor »).
  proc fmtNum(v: float): string =
    let r = round(v * 1000) / 1000
    if abs(r - round(r)) < 1e-9: return $int(round(r))
    result = formatFloat(r, ffDecimal, 3).strip(leading = false, chars = {'0'})
    if result.endsWith("."): result.setLen(result.len - 1)
  let low = code.toLowerAscii
  # attributs de présentation hérités de la racine <svg>
  const pres = ["fill", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin", "stroke-miterlimit",
                "fill-rule", "opacity", "color", "style"]
  proc attrsOf(openTag: string): Table[string, string] =
    let doc = parseXml(openTag & "</x>")
    if doc.kids.len > 0: result = doc.kids[0].attrs
  proc presOf(at: Table[string, string]): string =
    for k in pres:
      if not at.hasKey(k): continue
      var v = at[k]
      if k == "style":
        # une planche se masque souvent elle-même (display:none) : ne pas le reporter
        var keep: seq[string]
        for d in v.split(';'):
          let n = d.split(':')[0].strip.toLowerAscii
          if d.strip.len > 0 and n notin ["display", "visibility", "position", "width", "height", "overflow"]: keep.add d.strip
        v = keep.join(";")
        if v.len == 0: continue
      result.add " " & k & "=\"" & v.multiReplace(("&", "&amp;"), ("\"", "&quot;")) & "\""
  var rootPres = ""
  let rs = low.find("<svg")
  if rs >= 0:
    let re = code.find('>', rs)
    if re > 0: rootPres = presOf(attrsOf(code[rs .. re]))
  # symboles : position du contenu brut
  var syms: seq[tuple[id: string, at: Table[string, string], inner: string, raw: string]]
  var i = 0
  while true:
    let a = low.find("<symbol", i)
    if a < 0: break
    let e = code.find('>', a)
    if e < 0: break
    let selfClose = code[e - 1] == '/'
    let at = attrsOf(code[a .. e])
    var inner = ""
    var stop = e + 1
    if not selfClose:
      let c = low.find("</symbol>", e)
      if c < 0: break
      inner = code[e + 1 ..< c]
      stop = c + "</symbol>".len
    syms.add (at.getOrDefault("id"), at, inner, code[a ..< stop])
    i = stop
  # définitions partagées (hors symboles) : contenu des <defs>
  var shared = ""
  i = 0
  while true:
    let a = low.find("<defs", i)
    if a < 0: break
    let e = code.find('>', a)
    let c = low.find("</defs>", e)
    if e < 0 or c < 0: break
    var blk = code[e + 1 ..< c]
    for sy in syms:
      if sy.raw.len > 0: blk = blk.replace(sy.raw, "")
    shared.add blk.strip
    i = c + 7
  var bySym: Table[string, int]
  for k, sy in syms:
    if sy.id.len > 0: bySym[sy.id] = k
  for sy in syms:
    if sy.id.len == 0 or sy.inner.strip.len == 0: continue
    var vb = numbersIn(sy.at.getOrDefault("viewbox"))
    if vb.len != 4 or vb[2] <= 0 or vb[3] <= 0:
      # pas de viewBox : boîte des formes
      let probe = parseSvgScene("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"4096\" height=\"4096\">" & sy.inner & "</svg>")
      var x0 = 1e18
      var y0 = 1e18
      var x1 = -1e18
      var y1 = -1e18
      for s in probe.shapes:
        x0 = min(x0, s.x); y0 = min(y0, s.y); x1 = max(x1, s.x + s.w); y1 = max(y1, s.y + s.h)
      if x1 <= x0 or y1 <= y0: continue
      vb = @[x0, y0, x1 - x0, y1 - y0]
    # titre : <title>, aria-label, data-nom, sinon l'identifiant
    var title = ""
    let tl = sy.inner.toLowerAscii
    let ta = tl.find("<title")
    if ta >= 0:
      let tb = sy.inner.find('>', ta)
      let tc = tl.find("</title>", tb)
      if tb > 0 and tc > tb: title = xmlUnescape(sy.inner[tb + 1 ..< tc]).strip
    if title.len == 0: title = sy.at.getOrDefault("aria-label", sy.at.getOrDefault("data-nom"))
    if title.len == 0:
      var t = sy.id
      for pre in ["icon-", "icone-", "ico-", "sym-", "symbol-", "symbole-", "i-"]:
        if t.toLowerAscii.startsWith(pre) and t.len > pre.len: t = t[pre.len .. ^1]
      t = t.replace('-', ' ').replace('_', ' ').strip
      if t.len > 0: t[0] = t[0].toUpperAscii
      title = t
    # défs nécessaires : dégradés partagés si une url(#…) est utilisée, symboles cités par <use>
    var defs = ""
    if shared.len > 0 and ("url(#" in sy.inner or "href=\"#" in sy.inner): defs.add shared
    var j = 0
    var seen: seq[string]
    var pending = @[sy.inner]
    while pending.len > 0:
      let txt = pending.pop
      j = 0
      while true:
        let h = txt.find("href=\"#", j)
        if h < 0: break
        let q = txt.find('"', h + 7)
        if q < 0: break
        let rid = txt[h + 7 ..< q]
        j = q
        if rid != sy.id and bySym.hasKey(rid) and rid notin seen:
          seen.add rid
          defs.add syms[bySym[rid]].raw
          pending.add syms[bySym[rid]].inner
    let k = if size > 0: size / max(vb[2], vb[3]) else: 1.0
    let w = vb[2] * k
    let h = vb[3] * k
    var body = "<svg xmlns=\"http://www.w3.org/2000/svg\" xmlns:xlink=\"http://www.w3.org/1999/xlink\" width=\"" & fmtNum(w) &
               "\" height=\"" & fmtNum(h) & "\" viewBox=\"" & fmtNum(vb[0]) & " " & fmtNum(vb[1]) & " " & fmtNum(vb[2]) & " " & fmtNum(vb[3]) & "\">"
    if title.len > 0: body.add "<title>" & title.multiReplace(("&", "&amp;"), ("<", "&lt;")) & "</title>"
    if defs.len > 0: body.add "<defs>" & defs & "</defs>"
    var gp = rootPres & presOf(sy.at)
    # couleur courante : héritée par « currentColor » (y compris dans les symboles cités)
    if color.len > 0 and " color=" notin gp: gp = " color=\"" & color & "\"" & gp
    body.add (if gp.len > 0: "<g" & gp & ">" else: "<g>") & sy.inner & "</g></svg>"
    result.add (sy.id, title, body, w, h)

#
# écriture SVG
#

proc fmt(v: float): string =
  let r = round(v * 100) / 100
  if abs(r - round(r)) < 1e-9: return $int(round(r))
  result = formatFloat(r, ffDecimal, 2)
  result = result.strip(leading = false, chars = {'0'})
  if result.endsWith("."): result.setLen(result.len - 1)
  if result == "-0": result = "0"

proc xmlEsc(s: string): string =
  s.multiReplace(("&", "&amp;"), ("<", "&lt;"), (">", "&gt;"), ("\"", "&quot;"))

proc pathData*(subs: seq[VSub]): string =
  for sub in subs:
    let n = sub.pts.len
    if n == 0: continue
    if result.len > 0: result.add " "
    result.add "M" & fmt(sub.pts[0].x) & " " & fmt(sub.pts[0].y)
    let segs = if sub.closed: n else: n - 1
    for i in 0 ..< segs:
      let a = sub.pts[i]
      let b = sub.pts[(i + 1) mod n]
      if hasHandles(a, b):
        result.add "C" & fmt(a.x + a.ox) & " " & fmt(a.y + a.oy) & " " & fmt(b.x + b.ix) & " " &
                   fmt(b.y + b.iy) & " " & fmt(b.x) & " " & fmt(b.y)
      elif i == segs - 1 and sub.closed:
        discard          # le Z ferme
      else:
        result.add "L" & fmt(b.x) & " " & fmt(b.y)
    if sub.closed: result.add "Z"

proc toSvg*(sc: VScene, embedImages = false, pretty = true): string =
  ## SVG standard et compact de la scène.
  var defs = ""
  var gradIds: Table[string, string]
  var markerIds: Table[string, string]
  proc paintRef(spec: string): string =
    var g: Gradient
    if parseGradient(spec, g):
      if not gradIds.hasKey(spec):
        let id = "deg" & $(gradIds.len + 1)
        gradIds[spec] = id
        let a = degToRad(g.angle)
        let x1 = 0.5 - cos(a) / 2
        let y1 = 0.5 - sin(a) / 2
        let x2 = 0.5 + cos(a) / 2
        let y2 = 0.5 + sin(a) / 2
        defs.add "<linearGradient id=\"" & id & "\" x1=\"" & fmt(x1) & "\" y1=\"" & fmt(y1) & "\" x2=\"" &
                 fmt(x2) & "\" y2=\"" & fmt(y2) & "\"><stop offset=\"0\" stop-color=\"" & hexColor(VColor(r: g.c1.r, g: g.c1.g, b: g.c1.b, a: 1)) &
                 "\"" & (if g.c1.a < 0.999: " stop-opacity=\"" & fmt(g.c1.a) & "\"" else: "") &
                 "/><stop offset=\"1\" stop-color=\"" & hexColor(VColor(r: g.c2.r, g: g.c2.g, b: g.c2.b, a: 1)) & "\"" &
                 (if g.c2.a < 0.999: " stop-opacity=\"" & fmt(g.c2.a) & "\"" else: "") & "/></linearGradient>"
      return "url(#" & gradIds[spec] & ")"
    var ok: bool
    let c = parseColor(spec, ok)
    if not ok: return "none"
    hexColor(c)
  proc marker(color: string): string =
    if not markerIds.hasKey(color):
      let id = "fleche" & $(markerIds.len + 1)
      markerIds[color] = id
      defs.add "<marker id=\"" & id & "\" viewBox=\"0 0 10 10\" refX=\"8\" refY=\"5\" markerWidth=\"5\" markerHeight=\"5\" orient=\"auto-start-reverse\"><path d=\"M0 0L10 5L0 10z\" fill=\"" & color & "\"/></marker>"
    markerIds[color]
  var body = ""
  let nl = if pretty: "\n" else: ""
  proc common(s: VShape): string =
    result = " id=\"" & xmlEsc(s.id) & "\""
    if s.name.len > 0: result.add " data-nom=\"" & xmlEsc(s.name) & "\""
    if s.data.len > 0: result.add " data-composant=\"" & xmlEsc(s.data) & "\""
    if s.locked: result.add " data-verrou=\"1\""
    if s.shadow: result.add " data-ombre=\"1\""
    if s.opacity < 0.999: result.add " opacity=\"" & fmt(s.opacity) & "\""
    if s.hidden: result.add " display=\"none\""
    if s.rotation != 0 and s.kind notin {vkLine, vkPath}:
      result.add " transform=\"rotate(" & fmt(s.rotation) & " " & fmt(s.x + s.textBoxWidth / 2) & " " & fmt(s.y + s.h / 2) & ")\""
  proc strokeAttrs(s: VShape): string =
    let st = paintRef(s.stroke)
    if st == "none" or s.strokeWidth <= 0: return ""
    result = " stroke=\"" & st & "\" stroke-width=\"" & fmt(s.strokeWidth) & "\""
    if s.dash.len > 0: result.add " stroke-dasharray=\"" & s.dash.replace(" ", ",") & "\""
    if s.kind in {vkLine, vkPath}: result.add " stroke-linecap=\"round\" stroke-linejoin=\"round\""
  proc shapeSvg(s: VShape): string =
    case s.kind
    of vkRect:
      result = "<rect x=\"" & fmt(s.x) & "\" y=\"" & fmt(s.y) & "\" width=\"" & fmt(s.w) & "\" height=\"" & fmt(s.h) & "\""
      if s.rx > 0: result.add " rx=\"" & fmt(s.rx) & "\""
      result.add " fill=\"" & paintRef(s.fill) & "\"" & strokeAttrs(s) & common(s) & "/>"
    of vkEllipse:
      result = "<ellipse cx=\"" & fmt(s.x + s.w / 2) & "\" cy=\"" & fmt(s.y + s.h / 2) & "\" rx=\"" & fmt(s.w / 2) &
               "\" ry=\"" & fmt(s.h / 2) & "\" fill=\"" & paintRef(s.fill) & "\"" & strokeAttrs(s) & common(s) & "/>"
    of vkLine, vkPath:
      var mk = ""
      let st = paintRef(s.stroke)
      if st != "none" and not st.startsWith("url"):
        if s.arrowEnd: mk.add " marker-end=\"url(#" & marker(st) & ")\""
        if s.arrowStart: mk.add " marker-start=\"url(#" & marker(st) & ")\""
      if s.kind == vkLine and s.subs.len > 0 and s.subs[0].pts.len == 2 and not hasHandles(s.subs[0].pts[0], s.subs[0].pts[1]):
        let a = s.subs[0].pts[0]
        let b = s.subs[0].pts[1]
        result = "<line x1=\"" & fmt(a.x) & "\" y1=\"" & fmt(a.y) & "\" x2=\"" & fmt(b.x) & "\" y2=\"" & fmt(b.y) & "\"" &
                 strokeAttrs(s) & mk & common(s) & "/>"
      else:
        let fill = if s.kind == vkLine: "none" else: paintRef(s.fill)
        result = "<path d=\"" & pathData(s.subs) & "\" fill=\"" & fill & "\"" &
                 (if s.evenOdd: " fill-rule=\"evenodd\"" else: "") & strokeAttrs(s) & mk & common(s) & "/>"
    of vkText:
      let lines = s.wrapLines
      let anchor = case s.align
                   of "centre", "center": "middle"
                   of "droite", "right": "end"
                   else: "start"
      let bw = s.textBoxWidth
      let ax = case anchor
               of "middle": s.x + bw / 2
               of "end": s.x + bw
               else: s.x
      result = "<text font-family=\"" & xmlEsc(s.font) & (if "lora" in s.font.toLowerAscii: ", serif" elif "mono" in s.font.toLowerAscii: ", monospace" else: ", sans-serif") &
               "\" font-size=\"" & fmt(s.fontSize) & "\""
      if s.bold: result.add " font-weight=\"bold\""
      if s.italic: result.add " font-style=\"italic\""
      result.add " fill=\"" & paintRef(s.fill) & "\""
      if anchor != "start": result.add " text-anchor=\"" & anchor & "\""
      result.add " data-boite=\"" & fmt(s.x) & " " & fmt(s.y) & " " & fmt(if s.w > 0: s.w else: 0) & "\""
      if abs(s.lineHeight - 1.25) > 0.001 and s.lineHeight > 0: result.add " data-interligne=\"" & fmt(s.lineHeight) & "\""
      result.add common(s) & ">"
      for i, l in lines:
        let base = s.y + i.float * s.lineStep + (s.lineStep - s.fontSize) / 2 + s.fontSize * 0.95
        result.add "<tspan x=\"" & fmt(ax) & "\" y=\"" & fmt(base) & "\">" & xmlEsc(if l.len == 0: " " else: l) & "</tspan>"
      result.add "</text>"
    of vkImage:
      var href = s.href
      if embedImages and not href.startsWith("data:"):
        let p = resolveHref(sc, href)
        let ext = p.splitFile.ext.toLowerAscii
        let mime = case ext
                   of ".png": "image/png"
                   of ".jpg", ".jpeg": "image/jpeg"
                   of ".svg": "image/svg+xml"
                   of ".gif": "image/gif"
                   else: "image/bmp"
        try: href = "data:" & mime & ";base64," & encode(readFile(p))
        except CatchableError: discard
      result = "<image x=\"" & fmt(s.x) & "\" y=\"" & fmt(s.y) & "\" width=\"" & fmt(s.w) & "\" height=\"" & fmt(s.h) &
               "\" href=\"" & xmlEsc(href) & "\" preserveAspectRatio=\"none\"" & common(s) & "/>"
  var layers = sc.layers
  if layers.len == 0: layers = @[VLayer(name: "Calque 1", visible: true)]
  for li, l in layers:
    var group = ""
    var inner = ""
    for s in sc.shapes:
      let k = sc.layerOf(s.layer)
      if (if k < 0: 0 else: k) != li: continue
      if s.kind == vkText: s.fitTextHeight
      if s.group != group:
        if group.len > 0: inner.add "</g>" & nl
        group = s.group
        if group.len > 0: inner.add "<g data-groupe=\"" & xmlEsc(group) & "\">" & nl
      inner.add shapeSvg(s) & nl
    if group.len > 0: inner.add "</g>" & nl
    body.add "<g id=\"" & xmlEsc("calque-" & l.name.replace(" ", "-")) & "\" data-calque=\"" & xmlEsc(l.name) & "\"" &
             (if not l.visible: " display=\"none\"" else: "") & (if l.locked: " data-verrou=\"1\"" else: "") & ">" & nl &
             inner & "</g>" & nl
  let bgRef = if sc.background.len > 0: paintRef(sc.background) else: ""
  result = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" & fmt(sc.width) & "\" height=\"" & fmt(sc.height) &
           "\" viewBox=\"0 0 " & fmt(sc.width) & " " & fmt(sc.height) & "\">" & nl
  if defs.len > 0: result.add "<defs>" & defs & "</defs>" & nl
  if sc.background.len > 0:
    result.add "<rect id=\"fond\" width=\"" & fmt(sc.width) & "\" height=\"" & fmt(sc.height) & "\" fill=\"" & bgRef & "\"/>" & nl
  result.add body
  result.add "</svg>" & nl

#
# propriétés (texte)
#

proc boolStr(b: bool): string = (if b: "vrai" else: "faux")
proc strBool(v: string): bool = v.toLowerAscii in ["vrai", "true", "1", "oui", "yes"]
proc strNum(v: string, d: float): float =
  try: parseFloat(v.strip.replace(',', '.'))
  except ValueError: d

proc shapeProps*(s: VShape): seq[(string, string)] =
  ## Propriétés d'une forme (noms français, valeurs en texte).
  let b = s.bounds
  result = @[("id", s.id), ("genre", $s.kind), ("nom", s.name),
             ("x", fmt(b.x)), ("y", fmt(b.y)), ("largeur", fmt(b.w)), ("hauteur", fmt(b.h)),
             ("rotation", fmt(s.rotation)), ("opacite", fmt(s.opacity)),
             ("remplissage", s.fill), ("contour", s.stroke), ("epaisseur", fmt(s.strokeWidth)),
             ("pointilles", s.dash), ("calque", s.layer), ("groupe", s.group), ("donnees", s.data),
             ("verrouille", boolStr(s.locked)), ("masque", boolStr(s.hidden)), ("ombre", boolStr(s.shadow))]
  case s.kind
  of vkRect: result.add ("rayon", fmt(s.rx))
  of vkLine, vkPath:
    result.add ("chemin", pathData(s.subs))
    result.add ("flechedebut", boolStr(s.arrowStart))
    result.add ("flechefin", boolStr(s.arrowEnd))
    result.add ("pairimpair", boolStr(s.evenOdd))
    if s.kind == vkLine and s.subs.len > 0 and s.subs[0].pts.len >= 2:
      result.add ("x1", fmt(s.subs[0].pts[0].x)); result.add ("y1", fmt(s.subs[0].pts[0].y))
      result.add ("x2", fmt(s.subs[0].pts[^1].x)); result.add ("y2", fmt(s.subs[0].pts[^1].y))
  of vkText:
    result.add ("texte", s.text); result.add ("police", s.font); result.add ("taille", fmt(s.fontSize))
    result.add ("gras", boolStr(s.bold)); result.add ("italique", boolStr(s.italic))
    result.add ("alignement", s.align); result.add ("interligne", fmt(s.lineHeight))
  of vkImage: result.add ("image", s.href)
  else: discard

proc setShapeProp*(s: VShape, key0, v: string): bool =
  ## Modifie une propriété (noms de shapeProps) ; faux si inconnue.
  let key = key0.toLowerAscii
  result = true
  case key
  of "nom": s.name = v
  of "x":
    let b = s.bounds
    s.moveShape(strNum(v, b.x) - b.x, 0)
  of "y":
    let b = s.bounds
    s.moveShape(0, strNum(v, b.y) - b.y)
  of "largeur":
    let b = s.rawBounds
    let nw = max(0.5, strNum(v, b.w))
    if s.kind == vkText: s.w = nw
    else: s.scaleShape(b, (b.x, b.y, nw, b.h))
  of "hauteur":
    let b = s.rawBounds
    let nh = max(0.5, strNum(v, b.h))
    if s.kind != vkText: s.scaleShape(b, (b.x, b.y, b.w, nh))
  of "rotation": s.rotation = strNum(v, s.rotation)
  of "opacite": s.opacity = clamp(strNum(v, s.opacity), 0, 1)
  of "remplissage": s.fill = v
  of "contour": s.stroke = v
  of "epaisseur": s.strokeWidth = max(0.0, strNum(v, s.strokeWidth))
  of "pointilles": s.dash = v
  of "calque": s.layer = v
  of "groupe": s.group = v
  of "donnees": s.data = v
  of "verrouille": s.locked = strBool(v)
  of "masque": s.hidden = strBool(v)
  of "ombre": s.shadow = strBool(v)
  of "rayon": s.rx = max(0.0, strNum(v, s.rx))
  of "chemin":
    let subs = parsePathData(v)
    if subs.len > 0:
      s.subs = subs
      s.syncPathBox
  of "flechedebut": s.arrowStart = strBool(v)
  of "flechefin": s.arrowEnd = strBool(v)
  of "pairimpair": s.evenOdd = strBool(v)
  of "x1", "y1", "x2", "y2":
    if s.subs.len > 0 and s.subs[0].pts.len >= 2:
      let f = strNum(v, 0)
      case key
      of "x1": s.subs[0].pts[0].x = f
      of "y1": s.subs[0].pts[0].y = f
      of "x2": s.subs[0].pts[^1].x = f
      else: s.subs[0].pts[^1].y = f
      s.syncPathBox
  of "texte":
    s.text = v
    s.fitTextHeight
  of "police":
    s.font = v
    s.fitTextHeight
  of "taille":
    s.fontSize = max(1.0, strNum(v, s.fontSize))
    s.fitTextHeight
  of "gras":
    s.bold = strBool(v)
    s.fitTextHeight
  of "italique":
    s.italic = strBool(v)
    s.fitTextHeight
  of "alignement": s.align = v
  of "interligne":
    s.lineHeight = max(0.5, strNum(v, s.lineHeight))
    s.fitTextHeight
  of "image": s.href = v
  else: result = false

proc shapeFromProps*(kind: string, props: seq[(string, string)]): VShape =
  ## Nouvelle forme d'un genre (rectangle, ellipse, ligne, fleche, chemin, texte, image)
  ## à partir de propriétés ; x, y, largeur, hauteur placent la boîte.
  var k = vkRect
  case kind.toLowerAscii
  of "ellipse", "cercle": k = vkEllipse
  of "ligne", "fleche", "flèche": k = vkLine
  of "chemin", "path": k = vkPath
  of "texte", "text": k = vkText
  of "image": k = vkImage
  else: k = vkRect
  result = newShape(k)
  var x, y = 0.0
  var w = 100.0
  var h = 60.0
  for (key, v) in props:
    case key.toLowerAscii
    of "x": x = strNum(v, x)
    of "y": y = strNum(v, y)
    of "largeur": w = strNum(v, w)
    of "hauteur": h = strNum(v, h)
    of "id": (if v.len > 0: result.id = v)
    else: discard
  case k
  of vkLine:
    result.subs = @[VSub(pts: @[VPt(x: x, y: y), VPt(x: x + w, y: y + h)])]
    result.fill = "none"
    result.stroke = "#1f2937"
    result.arrowEnd = kind.toLowerAscii in ["fleche", "flèche"]
    result.syncPathBox
  of vkPath:
    result.subs = @[VSub(closed: true, pts: @[VPt(x: x, y: y), VPt(x: x + w, y: y), VPt(x: x + w / 2, y: y + h)])]
    result.syncPathBox
  of vkText:
    result.x = x; result.y = y; result.w = w
    result.fill = "#1f2937"
    result.text = "Texte"
  of vkImage:
    result.x = x; result.y = y; result.w = w; result.h = h
    result.fill = "none"
  else:
    result.x = x; result.y = y; result.w = w; result.h = h
  for (key, v) in props:
    if key.toLowerAscii notin ["x", "y", "largeur", "hauteur", "id"]:
      discard result.setShapeProp(key, v)
  if k == vkText: result.fitTextHeight

proc cubicPtPub*(p0, p1, p2, p3: FPoint, t: float): FPoint = cubicPt(p0, p1, p2, p3, t)

proc baselineOf*(s: VShape, line = 0): float =
  ## Ligne de base de la ligne `line` d'un texte (repère de la forme).
  let fm = fontMetrics(s.font, s.fontSize, s.bold, s.italic)
  s.y + line.float * s.lineStep + (s.lineStep - fm.height) / 2 + fm.ascent
