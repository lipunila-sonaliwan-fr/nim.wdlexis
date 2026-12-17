# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet vision : détection des mains (modèles MediaPipe au format ONNX).
#
# Deux réseaux, comme MediaPipe Hands :
#   1. détecteur de paume (BlazePalm) sur l'image entière, mise au carré (bandes noires) :
#      boîtes et 7 points de la paume par ancre, score ; ancres SSD de pas 8, 16, 16, 16 ;
#   2. modèle de la main sur un recadrage tourné (main verticale) autour de chaque paume :
#      21 points (x, y, z), présence, main droite ou gauche.
# Suivi : d'une image à l'autre, la main est recadrée d'après ses points précédents, sans
# repasser par le détecteur de paume (qui ne tourne que s'il manque des mains, ou toutes les
# `relance` images).
# Formats reconnus d'après les formes des tenseurs : entrées NCHW ou NHWC, détecteur de 128
# (896 ancres) ou 192 pixels (2016 ancres), modèle de main à 3 ou 4 sorties.
# Le pré- et post-traitement suit opencv_zoo (palm_detection_mediapipe, handpose_estimation_mediapipe).

import std/[math, algorithm, monotimes, times]
import ort
from ../../nimllm/image import Image

type
  PointM* = tuple[x, y, z: float]
  Paume* = object
    score*: float
    boite*: array[4, float]          # x0, y0, x1, y1 (pixels de l'image)
    points*: array[7, (float, float)]
  MainDetectee* = object
    presence*: float
    droite*: float                   # probabilité « main droite », telle que la main apparaît
    droiteLisse*: float              # la même, lissée d'une image à l'autre (main suivie)
    vues*: int                       # nombre d'images où la main a été suivie
    points*: array[21, PointM]       # pixels de l'image ; z à l'échelle de x
  Detecteur* = ref object
    paume*, main*: Modele
    ps, ms: int                      # tailles d'entrée
    pnchw, mnchw: bool
    normPaume*, normMain*: int       # 0 : [0, 1] ; 1 : [-1, 1]
    ancres: seq[(float32, float32)]
    iReg, iCls: int
    i63, i1: seq[int]
    seuilPaume*, seuilPresence*: float
    maxMains*: int
    relance*: int                    # détection des paumes au moins toutes les n images
    suivi*: bool
    precedentes: seq[MainDetectee]
    compteur: int
    msPaume*, msMain*: float         # durées des dernières inférences

const IdsPaume = [0, 5, 9, 13, 17, 1, 2]   # points de la main qui correspondent aux 7 points de la paume

proc ancres(taille: int): seq[(float32, float32)] =
  let pas = [8, 16, 16, 16]
  var i = 0
  while i < pas.len:
    let s = pas[i]
    var n = 0
    var j = i
    while j < pas.len and pas[j] == s:
      n += 2
      inc j
    let fm = taille div s
    for y in 0 ..< fm:
      for x in 0 ..< fm:
        for k in 0 ..< n:
          result.add (float32((x.float + 0.5) / fm.float), float32((y.float + 0.5) / fm.float))
    i = j

proc taille(forme: seq[int], nchw: bool): int =
  if nchw: forme[2] else: forme[1]

proc nouveauDetecteur*(cheminPaume, cheminMain: string, fils = 2): Detecteur =
  result = Detecteur(seuilPaume: 0.5, seuilPresence: 0.5, maxMains: 2, relance: 10, suivi: true)
  result.paume = ouvrir(cheminPaume, fils)
  result.main = ouvrir(cheminMain, fils)
  let fp = result.paume.formeEntree
  let fmn = result.main.formeEntree
  if fp.len != 4 or fmn.len != 4:
    raise newException(IOError, "modèles inattendus : entrées " & $fp & " et " & $fmn)
  result.pnchw = fp[1] == 3
  result.mnchw = fmn[1] == 3
  result.ps = taille(fp, result.pnchw)
  result.ms = taille(fmn, result.mnchw)
  result.ancres = ancres(result.ps)
  result.iReg = -1
  result.iCls = -1
  for i, f in result.paume.formesSorties:
    if f.len == 3 and f[^1] == 18: result.iReg = i
    elif f.len == 3 and f[^1] == 1: result.iCls = i
  if result.iReg < 0 or result.iCls < 0:
    raise newException(IOError, "détecteur de paume inattendu : sorties " & $result.paume.formesSorties)
  if result.paume.formesSorties[result.iReg][1] != result.ancres.len:
    raise newException(IOError, "détecteur de paume : " & $result.paume.formesSorties[result.iReg][1] &
      " ancres, " & $result.ancres.len & " attendues pour une entrée de " & $result.ps & " pixels")
  for i, f in result.main.formesSorties:
    var n = 1
    for d in f: n *= max(d, 1)
    if n == 63: result.i63.add i
    elif n == 1: result.i1.add i
  if result.i63.len == 0 or result.i1.len == 0:
    raise newException(IOError, "modèle de main inattendu : sorties " & $result.main.formesSorties)
  # normalisation : BlazePalm « lite » de 128 pixels (TensorFlow.js) en [-1, 1], les autres en [0, 1]
  result.normPaume = if result.ps == 128: 1 else: 0
  result.normMain = 0

proc epochTimeMs(): float = getMonoTime().ticks.float / 1e6

proc sigmoide(x: float): float = 1.0 / (1.0 + exp(-clamp(x, -80.0, 80.0)))

proc normaliser(v: uint8, mode: int): float32 {.inline.} =
  if mode == 1: float32(v) / 127.5'f32 - 1'f32 else: float32(v) / 255'f32

proc echantillon(img: Image, x, y: float, c: int): float {.inline.} =
  ## bilinéaire, hors de l'image : 0 (comme cv2, bord constant noir)
  let x0 = int(floor(x))
  let y0 = int(floor(y))
  let fx = x - x0.float
  let fy = y - y0.float
  var acc = 0.0
  for (dx, dy, w) in [(0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)]:
    let xx = x0 + dx
    let yy = y0 + dy
    if w > 0 and xx >= 0 and yy >= 0 and xx < img.width and yy < img.height:
      acc += w * img.pixels[3 * (yy * img.width + xx) + c].float
  acc

proc poser(t: var seq[float32], nchw: bool, s, x, y, c: int, v: float32) {.inline.} =
  if nchw: t[c * s * s + y * s + x] = v
  else: t[(y * s + x) * 3 + c] = v

proc iou(a, b: array[4, float]): float =
  let ix = max(0.0, min(a[2], b[2]) - max(a[0], b[0]))
  let iy = max(0.0, min(a[3], b[3]) - max(a[1], b[1]))
  let i = ix * iy
  let u = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - i
  if u > 0: i / u else: 0.0

proc paumes*(d: Detecteur, img: Image): seq[Paume] =
  ## détecteur de paume sur l'image entière (mise au carré par des bandes noires)
  let s = d.ps
  let w = img.width
  let h = img.height
  let r = s.float / max(w, h).float
  let nw = int(round(w.float * r))
  let nh = int(round(h.float * r))
  let gauche = (s - nw) div 2
  let haut = (s - nh) div 2
  var t = newSeq[float32](s * s * 3)
  let zero = normaliser(0, d.normPaume)
  for i in 0 ..< t.len: t[i] = zero
  let sx = w.float / nw.float
  let sy = h.float / nh.float
  for y in 0 ..< nh:
    let fy = (y.float + 0.5) * sy - 0.5
    for x in 0 ..< nw:
      let fx = (x.float + 0.5) * sx - 0.5
      for c in 0 .. 2:
        let v = echantillon(img, clamp(fx, 0.0, w.float - 1), clamp(fy, 0.0, h.float - 1), c)
        t.poser(d.pnchw, s, x + gauche, y + haut, c, normaliser(uint8(clamp(round(v), 0.0, 255.0)), d.normPaume))
  let forme = if d.pnchw: @[1, 3, s, s] else: @[1, s, s, 3]
  let t0 = epochTimeMs()
  let o = d.paume.executer(t, forme)
  d.msPaume = epochTimeMs() - t0
  let reg = o[d.iReg].valeurs
  let cls = o[d.iCls].valeurs
  var cand: seq[Paume]
  proc ver(px, py: float): (float, float) = ((px * s.float - gauche.float) / r, (py * s.float - haut.float) / r)
  for i in 0 ..< d.ancres.len:
    let sc = sigmoide(cls[i].float)
    if sc <= d.seuilPaume: continue
    let (ax, ay) = d.ancres[i]
    let b = i * 18
    let cx = ax.float + reg[b].float / s.float
    let cy = ay.float + reg[b + 1].float / s.float
    let bw = reg[b + 2].float / s.float
    let bh = reg[b + 3].float / s.float
    var p = Paume(score: sc)
    let (x0, y0) = ver(cx - bw / 2, cy - bh / 2)
    let (x1, y1) = ver(cx + bw / 2, cy + bh / 2)
    p.boite = [x0, y0, x1, y1]
    for k in 0 ..< 7:
      p.points[k] = ver(ax.float + reg[b + 4 + 2 * k].float / s.float, ay.float + reg[b + 5 + 2 * k].float / s.float)
    cand.add p
  cand.sort(proc (a, b: Paume): int = cmp(b.score, a.score))
  for c in cand:
    var garde = true
    for g in result:
      if iou(c.boite, g.boite) >= 0.3:
        garde = false
        break
    if garde: result.add c

proc mainDepuisPaume*(d: Detecteur, img: Image, p: Paume): MainDetectee =
  ## recadrage tourné autour de la paume, puis modèle de la main
  let p0 = p.points[0]
  let p2 = p.points[2]
  var ang = PI / 2 - arctan2(-(p2[1] - p0[1]), p2[0] - p0[0])
  ang = ang - 2 * PI * floor((ang + PI) / (2 * PI))
  let c = cos(ang)
  let sn = sin(ang)
  let cx = (p.boite[0] + p.boite[2]) / 2
  let cy = (p.boite[1] + p.boite[3]) / 2
  var bx0 = Inf
  var bx1 = -Inf
  var by0 = Inf
  var by1 = -Inf
  for (x, y) in p.points:
    let rx = c * (x - cx) + sn * (y - cy)
    let ry = -sn * (x - cx) + c * (y - cy)
    bx0 = min(bx0, rx)
    bx1 = max(bx1, rx)
    by0 = min(by0, ry)
    by1 = max(by1, ry)
  let bw = bx1 - bx0
  let bh = by1 - by0
  by0 -= 0.4 * bh
  by1 -= 0.4 * bh
  let mx = (bx0 + bx1) / 2
  let my = (by0 + by1) / 2
  let cote = max(bw, bh) * 3
  let icx = cx + c * mx - sn * my
  let icy = cy + sn * mx + c * my
  let m = d.ms
  let k = cote / m.float
  # (u, v) du recadrage -> (x, y) de l'image
  let a00 = c * k
  let a01 = -sn * k
  let a02 = icx - c * k * m.float / 2 + sn * k * m.float / 2
  let a10 = sn * k
  let a11 = c * k
  let a12 = icy - sn * k * m.float / 2 - c * k * m.float / 2
  var t = newSeq[float32](m * m * 3)
  for v in 0 ..< m:
    for u in 0 ..< m:
      let x = a00 * u.float + a01 * v.float + a02
      let y = a10 * u.float + a11 * v.float + a12
      for ch in 0 .. 2:
        t.poser(d.mnchw, m, u, v, ch, normaliser(uint8(clamp(round(echantillon(img, x, y, ch)), 0.0, 255.0)), d.normMain))
  let forme = if d.mnchw: @[1, 3, m, m] else: @[1, m, m, 3]
  let t0 = epochTimeMs()
  let o = d.main.executer(t, forme)
  d.msMain = epochTimeMs() - t0
  let lm = o[d.i63[0]].valeurs
  var pres = o[d.i1[0]].valeurs[0].float
  if pres < 0 or pres > 1: pres = sigmoide(pres)
  var dr = 0.5
  if d.i1.len > 1:
    dr = o[d.i1[1]].valeurs[0].float
    if dr < 0 or dr > 1: dr = sigmoide(dr)
  result.presence = pres
  result.droite = dr
  for i in 0 ..< 21:
    let u = lm[3 * i].float
    let v = lm[3 * i + 1].float
    result.points[i] = (a00 * u + a01 * v + a02, a10 * u + a11 * v + a12, lm[3 * i + 2].float * k)

proc paumeDepuisMain(m: MainDetectee): Paume =
  ## pseudo-paume à partir des points d'une main déjà suivie
  var x0 = Inf
  var y0 = Inf
  var x1 = -Inf
  var y1 = -Inf
  for k, id in IdsPaume:
    let q = m.points[id]
    result.points[k] = (q.x, q.y)
    x0 = min(x0, q.x)
    y0 = min(y0, q.y)
    x1 = max(x1, q.x)
    y1 = max(y1, q.y)
  result.boite = [x0, y0, x1, y1]
  result.score = m.presence

proc boiteMain(m: MainDetectee): array[4, float] =
  result = [Inf, Inf, -Inf, -Inf]
  for q in m.points:
    result[0] = min(result[0], q.x)
    result[1] = min(result[1], q.y)
    result[2] = max(result[2], q.x)
    result[3] = max(result[3], q.y)

proc detecter*(d: Detecteur, img: Image): seq[MainDetectee] =
  ## mains de l'image ; avec le suivi, les mains de l'image précédente servent de point de départ
  var candidates: seq[MainDetectee]
  if d.suivi:
    for m in d.precedentes:
      let r = d.mainDepuisPaume(img, paumeDepuisMain(m))
      if r.presence >= d.seuilPresence: candidates.add r
  inc d.compteur
  if not d.suivi or candidates.len < d.maxMains or d.compteur mod max(1, d.relance) == 0:
    for p in d.paumes(img):
      # une paume déjà couverte par une main suivie n'est pas reprise
      var couverte = false
      for m in candidates:
        let b = boiteMain(m)
        let pcx = (p.boite[0] + p.boite[2]) / 2
        let pcy = (p.boite[1] + p.boite[3]) / 2
        if pcx >= b[0] and pcx <= b[2] and pcy >= b[1] and pcy <= b[3]:
          couverte = true
          break
      if couverte: continue
      let r = d.mainDepuisPaume(img, p)
      if r.presence >= d.seuilPresence: candidates.add r
      if candidates.len >= d.maxMains + 2: break
  # doublons (deux paumes pour la même main) : on garde la plus sûre
  candidates.sort(proc (a, b: MainDetectee): int = cmp(b.presence, a.presence))
  for c in candidates:
    var garde = true
    for g in result:
      if iou(boiteMain(c), boiteMain(g)) > 0.5:
        garde = false
        break
    if garde: result.add c
    if result.len >= d.maxMains: break
  # le côté d'une main suivie ne change pas : chaque main est rapprochée de la main précédente
  # qui la recouvre, et sa probabilité « droite » est moyennée (moyenne cumulée sur les 20
  # premières images, puis glissante) ; une main inclinée trouble parfois le modèle
  for r in result.mitems:
    r.droiteLisse = r.droite
    r.vues = 1
    var meilleur = 0.3
    if not d.suivi: continue
    for m in d.precedentes:
      let o = iou(boiteMain(r), boiteMain(m))
      if o > meilleur:
        meilleur = o
        let n = m.vues + 1
        let w = max(1.0 / n.float, 0.05)
        r.droiteLisse = (1 - w) * m.droiteLisse + w * r.droite
        r.vues = n
  d.precedentes = result

proc oublier*(d: Detecteur) =
  ## oublie les mains suivies (changement de source, image fixe)
  d.precedentes = @[]
  d.compteur = 0
