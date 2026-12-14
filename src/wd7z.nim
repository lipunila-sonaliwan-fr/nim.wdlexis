# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# Lecture d'archives 7z (.7z) sans bibliothèque externe : en-tête simple ou compressé,
# dossiers (« folders ») compressés en LZMA, LZMA2 ou stockés (Copy), archives solides,
# contrôle CRC32 de chaque fichier. Les filtres (BCJ, ARM64, Delta...), le chiffrement
# et les autres méthodes (PPMd, BZip2, Deflate) sont signalés par une erreur claire.
#
#   let a = open7z("ttf.7z")          # inventaire
#   for e in a.entries: echo e.name, " ", e.size
#   extract7z("ttf.7z", "/tmp/ttf")    # extraction complète
#
# Les noms sont contrôlés (pas de chemin absolu ni de « .. »).

import std/[os, strutils, unicode, sequtils]

type
  SevenZipError* = object of CatchableError

  Entry7z* = object
    name*: string           ## chemin relatif, séparateur « / »
    isDir*: bool
    size*: int64
    crc*: uint32
    hasCrc*: bool
    folder: int             ## dossier compressé (-1 : fichier vide ou répertoire)
    offset: int64           ## position dans le dossier décompressé

  Coder = object
    id: seq[byte]
    numIn, numOut: int
    props: seq[byte]

  Folder = object
    coders: seq[Coder]
    bindIn, bindOut: seq[int]
    packed: seq[int]
    unpackSizes: seq[int64]
    crc: uint32
    hasCrc: bool
    firstPack: int          ## premier flux compressé du dossier

  Archive7z* = object
    path*: string
    entries*: seq[Entry7z]
    data: string            ## contenu du fichier
    packPos: int64
    packSizes: seq[int64]
    folders: seq[Folder]

proc fail(msg: string) {.noreturn.} =
  raise newException(SevenZipError, "7z : " & msg)

#
# CRC32
#

var crcTable: array[256, uint32]
block:
  for i in 0 .. 255:
    var c = uint32(i)
    for _ in 0 .. 7:
      c = if (c and 1) != 0: 0xEDB88320'u32 xor (c shr 1) else: c shr 1
    crcTable[i] = c

proc crc32(p: ptr UncheckedArray[byte], n: int): uint32 =
  var c = 0xFFFFFFFF'u32
  for i in 0 ..< n:
    c = crcTable[int((c xor uint32(p[i])) and 0xFF)] xor (c shr 8)
  c xor 0xFFFFFFFF'u32

proc crc32(s: openArray[byte]): uint32 =
  if s.len == 0: return 0
  crc32(cast[ptr UncheckedArray[byte]](unsafeAddr s[0]), s.len)

#
# LZMA / LZMA2 (décodage dans un tampon de sortie de taille connue : le tampon sert
# de dictionnaire)
#

const
  kNumStates = 12
  kMatchMinLen = 2
  kEndPosModelIndex = 14
  kNumFullDistances = 128
  kNumAlignBits = 4
  kNumLenToPosStates = 4
  ProbInit = 1024'u16

type
  LenDec = object
    choice, choice2: uint16
    low: array[16 * 8, uint16]       # 16 posStates × 8
    mid: array[16 * 8, uint16]
    high: array[256, uint16]

  Lzma = object
    src: ptr UncheckedArray[byte]
    srcPos, srcEnd: int
    rng, code: uint32
    lc, lp, pb: int
    literal: seq[uint16]
    isMatch: array[kNumStates shl 4, uint16]
    isRep, isRepG0, isRepG1, isRepG2: array[kNumStates, uint16]
    isRep0Long: array[kNumStates shl 4, uint16]
    posSlot: array[kNumLenToPosStates * 64, uint16]
    posDec: array[1 + kNumFullDistances - kEndPosModelIndex, uint16]
    align: array[1 shl kNumAlignBits, uint16]
    lenDec, repLenDec: LenDec
    state: int
    rep0, rep1, rep2, rep3: uint32
    # sortie
    outp: ptr UncheckedArray[byte]
    outPos, outEnd: int
    dictStart: int            # début du dictionnaire courant (LZMA2 : remis à zéro)
    pendingLen: int           # reste d'une correspondance coupée en fin de bloc
    finished: bool

{.push checks: off, overflowChecks: off, boundChecks: off.}

proc initLen(d: var LenDec) =
  d.choice = ProbInit
  d.choice2 = ProbInit
  for x in d.low.mitems: x = ProbInit
  for x in d.mid.mitems: x = ProbInit
  for x in d.high.mitems: x = ProbInit

proc resetState(z: var Lzma) =
  let n = 0x300 shl (z.lc + z.lp)
  if z.literal.len != n: z.literal.setLen(n)
  for x in z.literal.mitems: x = ProbInit
  for x in z.isMatch.mitems: x = ProbInit
  for x in z.isRep.mitems: x = ProbInit
  for x in z.isRepG0.mitems: x = ProbInit
  for x in z.isRepG1.mitems: x = ProbInit
  for x in z.isRepG2.mitems: x = ProbInit
  for x in z.isRep0Long.mitems: x = ProbInit
  for x in z.posSlot.mitems: x = ProbInit
  for x in z.posDec.mitems: x = ProbInit
  for x in z.align.mitems: x = ProbInit
  initLen(z.lenDec)
  initLen(z.repLenDec)
  z.state = 0
  z.rep0 = 0; z.rep1 = 0; z.rep2 = 0; z.rep3 = 0
  z.pendingLen = 0

proc setProps(z: var Lzma, d: byte) =
  var b = int(d)
  if b >= 9 * 5 * 5: fail("propriétés LZMA invalides")
  z.lc = b mod 9
  b = b div 9
  z.lp = b mod 5
  z.pb = b div 5

template nextByte(z: var Lzma): uint32 =
  (if z.srcPos < z.srcEnd: (inc z.srcPos; uint32(z.src[z.srcPos - 1])) else: fail("données compressées tronquées"))

proc initRange(z: var Lzma) =
  if nextByte(z) != 0: fail("flux LZMA invalide")
  z.rng = 0xFFFFFFFF'u32
  z.code = 0
  for _ in 0 .. 3: z.code = (z.code shl 8) or nextByte(z)
  if z.code == z.rng: fail("flux LZMA invalide")

template normalize(z: var Lzma) =
  if z.rng < (1'u32 shl 24):
    z.rng = z.rng shl 8
    z.code = (z.code shl 8) or nextByte(z)

proc bit(z: var Lzma, p: var uint16): int {.inline.} =
  let bound = (z.rng shr 11) * uint32(p)
  if z.code < bound:
    z.rng = bound
    p = p + ((2048'u16 - p) shr 5)
    result = 0
  else:
    z.rng -= bound
    z.code -= bound
    p = p - (p shr 5)
    result = 1
  normalize(z)

proc direct(z: var Lzma, n: int): uint32 =
  for _ in 0 ..< n:
    z.rng = z.rng shr 1
    z.code -= z.rng
    let t = 0'u32 - (z.code shr 31)
    z.code += z.rng and t
    if z.code == z.rng: fail("flux LZMA invalide")
    normalize(z)
    result = (result shl 1) + (t + 1)

proc bitTree(z: var Lzma, probs: ptr UncheckedArray[uint16], numBits: int): int =
  var m = 1
  for _ in 0 ..< numBits: m = (m shl 1) + z.bit(probs[m])
  m - (1 shl numBits)

proc bitTreeRev(z: var Lzma, probs: ptr UncheckedArray[uint16], numBits: int): int =
  var m = 1
  for i in 0 ..< numBits:
    let b = z.bit(probs[m])
    m = (m shl 1) + b
    result = result or (b shl i)

template arr(a: untyped): ptr UncheckedArray[uint16] = cast[ptr UncheckedArray[uint16]](addr a[0])

proc decodeLen(z: var Lzma, d: var LenDec, posState: int): int =
  if z.bit(d.choice) == 0:
    return z.bitTree(cast[ptr UncheckedArray[uint16]](addr d.low[posState shl 3]), 3)
  if z.bit(d.choice2) == 0:
    return 8 + z.bitTree(cast[ptr UncheckedArray[uint16]](addr d.mid[posState shl 3]), 3)
  16 + z.bitTree(arr(d.high), 8)

proc copyMatch(z: var Lzma, dist: int, len: int) =
  ## Copie len octets à la distance dist+1 ; s'arrête en fin de bloc (le reste est gardé).
  var n = len
  let room = z.outEnd - z.outPos
  if n > room:
    z.pendingLen = n - room
    n = room
  var s = z.outPos - dist - 1
  for _ in 0 ..< n:
    z.outp[z.outPos] = z.outp[s]
    inc z.outPos
    inc s

proc decodeLzma(z: var Lzma, allowEndMarker: bool) =
  ## Décode jusqu'à z.outEnd (ou au marqueur de fin).
  let pbMask = (1 shl z.pb) - 1
  let lpMask = (1 shl z.lp) - 1
  if z.pendingLen > 0:
    let l = z.pendingLen
    z.pendingLen = 0
    z.copyMatch(int(z.rep0), l)
  while z.outPos < z.outEnd:
    let posState = z.outPos and pbMask
    let st = z.state
    if z.bit(z.isMatch[(st shl 4) + posState]) == 0:
      # littéral
      let prev = if z.outPos > z.dictStart: int(z.outp[z.outPos - 1]) else: 0
      let litState = ((z.outPos and lpMask) shl z.lc) + (prev shr (8 - z.lc))
      let probs = cast[ptr UncheckedArray[uint16]](addr z.literal[0x300 * litState])
      var sym = 1
      if st >= 7:
        var matchByte = int(z.outp[z.outPos - int(z.rep0) - 1])
        while sym < 0x100:
          let mb = (matchByte shr 7) and 1
          matchByte = matchByte shl 1
          let b = z.bit(probs[((1 + mb) shl 8) + sym])
          sym = (sym shl 1) or b
          if mb != b: break
      while sym < 0x100:
        sym = (sym shl 1) or z.bit(probs[sym])
      z.outp[z.outPos] = byte(sym - 0x100)
      inc z.outPos
      z.state = if st < 4: 0 elif st < 10: st - 3 else: st - 6
      continue
    var len: int
    if z.bit(z.isRep[st]) != 0:
      if z.outPos == z.dictStart: fail("flux LZMA invalide")
      if z.bit(z.isRepG0[st]) == 0:
        if z.bit(z.isRep0Long[(st shl 4) + posState]) == 0:
          z.state = if st < 7: 9 else: 11
          z.outp[z.outPos] = z.outp[z.outPos - int(z.rep0) - 1]
          inc z.outPos
          continue
      else:
        var dist: uint32
        if z.bit(z.isRepG1[st]) == 0:
          dist = z.rep1
        else:
          if z.bit(z.isRepG2[st]) == 0:
            dist = z.rep2
          else:
            dist = z.rep3
            z.rep3 = z.rep2
          z.rep2 = z.rep1
        z.rep1 = z.rep0
        z.rep0 = dist
      len = z.decodeLen(z.repLenDec, posState)
      z.state = if st < 7: 8 else: 11
    else:
      z.rep3 = z.rep2
      z.rep2 = z.rep1
      z.rep1 = z.rep0
      len = z.decodeLen(z.lenDec, posState)
      z.state = if st < 7: 7 else: 10
      # distance
      let lenState = min(len, kNumLenToPosStates - 1)
      let slot = z.bitTree(cast[ptr UncheckedArray[uint16]](addr z.posSlot[lenState shl 6]), 6)
      var dist: uint32
      if slot < 4:
        dist = uint32(slot)
      else:
        let numDirect = (slot shr 1) - 1
        dist = (2'u32 or uint32(slot and 1)) shl numDirect
        if slot < kEndPosModelIndex:
          dist += uint32(z.bitTreeRev(cast[ptr UncheckedArray[uint16]](addr z.posDec[int(dist) - slot]), numDirect))
        else:
          dist += z.direct(numDirect - kNumAlignBits) shl kNumAlignBits
          dist += uint32(z.bitTreeRev(arr(z.align), kNumAlignBits))
          if dist == 0xFFFFFFFF'u32:
            if allowEndMarker:
              z.finished = true
              return
            fail("marqueur de fin inattendu")
      z.rep0 = dist
    if int(z.rep0) >= z.outPos - z.dictStart: fail("distance LZMA hors du dictionnaire")
    z.copyMatch(int(z.rep0), len + kMatchMinLen)

{.pop.}

proc lzmaDecode(src: openArray[byte], props: openArray[byte], outSize: int): seq[byte] =
  if props.len < 5: fail("propriétés LZMA manquantes")
  result = newSeq[byte](outSize)
  if outSize == 0: return
  var z: Lzma
  z.src = cast[ptr UncheckedArray[byte]](unsafeAddr src[0])
  z.srcEnd = src.len
  z.setProps(props[0])
  z.resetState()
  z.outp = cast[ptr UncheckedArray[byte]](addr result[0])
  z.outEnd = outSize
  z.initRange()
  z.decodeLzma(true)
  if z.outPos != outSize: fail("flux LZMA trop court")

proc lzma2Decode(src: openArray[byte], outSize: int): seq[byte] =
  result = newSeq[byte](outSize)
  var z: Lzma
  if src.len == 0: fail("flux LZMA2 vide")
  z.src = cast[ptr UncheckedArray[byte]](unsafeAddr src[0])
  z.srcEnd = src.len
  if outSize > 0: z.outp = cast[ptr UncheckedArray[byte]](addr result[0])
  var needProps = true
  while true:
    let c = int(nextByte(z))
    if c == 0: break
    if c == 1 or c == 2:
      # bloc non compressé (1 : remise à zéro du dictionnaire)
      let n = ((int(nextByte(z)) shl 8) or int(nextByte(z))) + 1
      if c == 1: z.dictStart = z.outPos
      if z.outPos + n > outSize or z.srcPos + n > z.srcEnd: fail("bloc LZMA2 invalide")
      copyMem(addr result[z.outPos], unsafeAddr src[z.srcPos], n)
      z.outPos += n
      z.srcPos += n
      continue
    if c < 0x80: fail("bloc LZMA2 invalide")
    let unpacked = ((c and 0x1F) shl 16) + (int(nextByte(z)) shl 8) + int(nextByte(z)) + 1
    let packed = (int(nextByte(z)) shl 8) + int(nextByte(z)) + 1
    let mode = (c shr 5) and 3
    if mode == 3: z.dictStart = z.outPos
    if mode >= 2:
      z.setProps(byte(nextByte(z)))
      if z.lc + z.lp > 4: fail("propriétés LZMA2 invalides")
      needProps = false
    elif needProps:
      fail("bloc LZMA2 sans propriétés")
    if mode >= 1: z.resetState()
    let chunkEnd = z.srcPos + packed
    if chunkEnd > src.len or z.outPos + unpacked > outSize: fail("bloc LZMA2 invalide")
    z.srcEnd = chunkEnd
    z.outEnd = z.outPos + unpacked
    z.initRange()
    z.decodeLzma(false)
    if z.outPos != z.outEnd: fail("bloc LZMA2 incomplet")
    z.srcPos = chunkEnd
    z.srcEnd = src.len
  if z.outPos != outSize: fail("flux LZMA2 trop court")

#
# lecture de l'en-tête
#

type Reader = object
  s: seq[byte]
  p: int

proc rb(r: var Reader): int =
  if r.p >= r.s.len: fail("en-tête tronqué")
  result = int(r.s[r.p])
  inc r.p

proc rnum(r: var Reader): int64 =
  let first = r.rb()
  var mask = 0x80
  var v = 0'u64
  for i in 0 .. 7:
    if (first and mask) == 0:
      let high = uint64(first and (mask - 1))
      v = v + (high shl (8 * i))
      return int64(v)
    v = v or (uint64(r.rb()) shl (8 * i))
    mask = mask shr 1
  int64(v)

proc rint(r: var Reader): int =
  let v = r.rnum()
  if v < 0 or v > int64(high(int32)): fail("nombre invalide dans l'en-tête")
  int(v)

proc ru32(r: var Reader): uint32 =
  for i in 0 .. 3: result = result or (uint32(r.rb()) shl (8 * i))

proc skip(r: var Reader, n: int64) =
  if n < 0 or r.p + n > r.s.len: fail("en-tête tronqué")
  r.p += int(n)

proc bits(r: var Reader, n: int): seq[bool] =
  result = newSeq[bool](n)
  var b = 0
  var mask = 0
  for i in 0 ..< n:
    if mask == 0:
      b = r.rb()
      mask = 0x80
    result[i] = (b and mask) != 0
    mask = mask shr 1

proc bitsOrAll(r: var Reader, n: int): seq[bool] =
  if r.rb() != 0:
    result = newSeq[bool](n)
    for x in result.mitems: x = true
  else:
    result = r.bits(n)

proc digests(r: var Reader, n: int): seq[(bool, uint32)] =
  let defined = r.bitsOrAll(n)
  for i in 0 ..< n:
    result.add (defined[i], if defined[i]: r.ru32() else: 0'u32)

const
  kEnd = 0
  kHeader = 1
  kArchiveProperties = 2
  kAdditionalStreamsInfo = 3
  kMainStreamsInfo = 4
  kFilesInfo = 5
  kPackInfo = 6
  kUnPackInfo = 7
  kSubStreamsInfo = 8
  kSize = 9
  kCRC = 10
  kFolder = 11
  kCodersUnPackSize = 12
  kNumUnPackStream = 13
  kEmptyStream = 14
  kEmptyFile = 15
  kName = 17
  kWinAttributes = 21
  kEncodedHeader = 23

type Streams = object
  packPos: int64
  packSizes: seq[int64]
  folders: seq[Folder]
  numUnpack: seq[int]          # fichiers par dossier
  sizes: seq[int64]            # taille de chaque fichier (flux)
  crcs: seq[(bool, uint32)]

proc unpackSize(f: Folder): int64 =
  ## Taille du flux de sortie final (celui qui n'alimente aucun autre codeur).
  for i in 0 ..< f.unpackSizes.len:
    if i notin f.bindOut: return f.unpackSizes[i]
  0

proc readStreams(r: var Reader): Streams =
  var id = r.rb()
  if id == kPackInfo:
    result.packPos = r.rnum()
    let n = r.rint()
    while true:
      id = r.rb()
      if id == kEnd: break
      if id == kSize:
        for _ in 0 ..< n: result.packSizes.add r.rnum()
      elif id == kCRC:
        discard r.digests(n)
      else: fail("en-tête : propriété inattendue " & $id)
    id = r.rb()
  if id == kUnPackInfo:
    if r.rb() != kFolder: fail("en-tête : dossiers attendus")
    let nf = r.rint()
    if r.rb() != 0: fail("en-tête externe non géré")
    var packIndex = 0
    for _ in 0 ..< nf:
      var f: Folder
      let nc = r.rint()
      var totIn, totOut = 0
      for _ in 0 ..< nc:
        let flag = r.rb()
        var c: Coder
        for _ in 0 ..< (flag and 0x0F): c.id.add byte(r.rb())
        if (flag and 0x10) != 0:
          c.numIn = r.rint(); c.numOut = r.rint()
        else:
          c.numIn = 1; c.numOut = 1
        if (flag and 0x20) != 0:
          let ps = r.rint()
          for _ in 0 ..< ps: c.props.add byte(r.rb())
        if (flag and 0x80) != 0: fail("méthode alternative non gérée")
        totIn += c.numIn
        totOut += c.numOut
        f.coders.add c
      for _ in 0 ..< totOut - 1:
        f.bindIn.add r.rint()
        f.bindOut.add r.rint()
      let np = totIn - (totOut - 1)
      if np == 1:
        for i in 0 ..< totIn:
          if i notin f.bindIn:
            f.packed.add i
            break
      else:
        for _ in 0 ..< np: f.packed.add r.rint()
      f.firstPack = packIndex
      packIndex += np
      result.folders.add f
    if r.rb() != kCodersUnPackSize: fail("en-tête : tailles attendues")
    for f in result.folders.mitems:
      var n = 0
      for c in f.coders: n += c.numOut
      for _ in 0 ..< n: f.unpackSizes.add r.rnum()
    while true:
      id = r.rb()
      if id == kEnd: break
      if id == kCRC:
        let d = r.digests(result.folders.len)
        for i, f in result.folders.mpairs:
          f.hasCrc = d[i][0]
          f.crc = d[i][1]
      else: fail("en-tête : propriété inattendue " & $id)
    id = r.rb()
  # sous-flux (fichiers) ; par défaut, un fichier par dossier
  result.numUnpack = newSeq[int](result.folders.len)
  for x in result.numUnpack.mitems: x = 1
  if id == kSubStreamsInfo:
    id = r.rb()
    if id == kNumUnPackStream:
      for x in result.numUnpack.mitems: x = r.rint()
      id = r.rb()
    let haveSizes = id == kSize
    for i, f in result.folders:
      let n = result.numUnpack[i]
      if n == 0: continue
      var sum = 0'i64
      if haveSizes:
        for _ in 0 ..< n - 1:
          let s = r.rnum()
          result.sizes.add s
          sum += s
      result.sizes.add f.unpackSize - sum
    if haveSizes: id = r.rb()
    # CRC : ceux des dossiers à un seul fichier sont déjà connus
    var need = 0
    for i, f in result.folders:
      if not (result.numUnpack[i] == 1 and f.hasCrc): need += result.numUnpack[i]
    while id != kEnd:
      if id == kCRC:
        let d = r.digests(need)
        var k = 0
        for i, f in result.folders:
          if result.numUnpack[i] == 1 and f.hasCrc:
            result.crcs.add (true, f.crc)
          else:
            for _ in 0 ..< result.numUnpack[i]:
              result.crcs.add d[k]
              inc k
      else:
        r.skip(r.rnum())
      id = r.rb()
    id = r.rb()
  else:
    for f in result.folders: result.sizes.add f.unpackSize
  if result.crcs.len == 0:
    for i, f in result.folders:
      for _ in 0 ..< result.numUnpack[i]:
        result.crcs.add (result.numUnpack[i] == 1 and f.hasCrc, f.crc)
  if id != kEnd: fail("en-tête : fin attendue")

proc decodeFolder(data: openArray[byte], packPos: int64, packSizes: seq[int64], f: Folder): seq[byte] =
  if f.coders.len != 1:
    var names: seq[string]
    for c in f.coders: names.add c.id.mapIt(it.toHex(2)).join("")
    fail("chaîne de filtres non gérée (" & names.join(" + ") & ") ; recompresser en LZMA2 sans filtre")
  var start = 32'i64 + packPos
  for i in 0 ..< f.firstPack: start += packSizes[i]
  let size = packSizes[f.firstPack]
  if start < 0 or start + size > data.len: fail("archive tronquée")
  template src: untyped = data.toOpenArray(int(start), int(start + size) - 1)
  let outSize = int(f.unpackSize)
  let c = f.coders[0]
  if c.id == @[0x00'u8]:
    result = @src
  elif c.id == @[0x03'u8, 0x01, 0x01]:
    result = lzmaDecode(src, c.props, outSize)
  elif c.id == @[0x21'u8]:
    result = lzma2Decode(src, outSize)
  elif c.id == @[0x06'u8, 0xF1, 0x07, 0x01]:
    fail("archive chiffrée (AES) non gérée")
  else:
    fail("méthode de compression non gérée (" & c.id.mapIt(it.toHex(2)).join("") &
         ") ; utiliser LZMA ou LZMA2")
  if f.hasCrc and crc32(result) != f.crc: fail("CRC incorrect (archive endommagée)")

proc utf16Name(r: var Reader): string =
  while true:
    var u = r.rb() or (r.rb() shl 8)
    if u == 0: break
    if u >= 0xD800 and u <= 0xDBFF:
      let lo = r.rb() or (r.rb() shl 8)
      u = 0x10000 + ((u - 0xD800) shl 10) + (lo - 0xDC00)
    result.add Rune(u).toUTF8

proc safeName(n: string): string =
  var parts: seq[string]
  for p in n.replace('\\', '/').split('/'):
    if p.len == 0 or p == ".": continue
    if p == ".." or ':' in p: fail("nom de fichier refusé : " & n)
    parts.add p
  if parts.len == 0: fail("nom de fichier vide")
  parts.join("/")

proc open7z*(path: string): Archive7z =
  ## Lit l'inventaire d'une archive (aucun fichier n'est décompressé).
  result.path = path
  result.data = readFile(path)
  let d = cast[seq[byte]](result.data)
  if d.len < 32 or d[0 .. 5] != @[0x37'u8, 0x7A, 0xBC, 0xAF, 0x27, 0x1C]:
    fail("ce n'est pas une archive 7z : " & path)
  var r = Reader(s: d[12 .. 31])
  var nextOff = 0'i64
  var nextSize = 0'i64
  for i in 0 .. 7: nextOff = nextOff or (int64(d[12 + i]) shl (8 * i))
  for i in 0 .. 7: nextSize = nextSize or (int64(d[20 + i]) shl (8 * i))
  let nextCrc = block:
    var x = 0'u32
    for i in 0 .. 3: x = x or (uint32(d[28 + i]) shl (8 * i))
    x
  if nextSize == 0: return       # archive vide
  if 32 + nextOff + nextSize > d.len: fail("archive tronquée")
  r = Reader(s: d[int(32 + nextOff) ..< int(32 + nextOff + nextSize)])
  if crc32(r.s) != nextCrc: fail("CRC de l'en-tête incorrect")
  # en-tête compressé : à décompresser (éventuellement plusieurs fois)
  while true:
    let id = r.rb()
    if id == kHeader: break
    if id != kEncodedHeader: fail("en-tête inconnu")
    let st = r.readStreams()
    if st.folders.len == 0: fail("en-tête compressé vide")
    r = Reader(s: decodeFolder(d, st.packPos, st.packSizes, st.folders[0]))
  var st: Streams
  var id = r.rb()
  if id == kArchiveProperties:
    while true:
      let t = r.rb()
      if t == kEnd: break
      r.skip(r.rnum())
    id = r.rb()
  if id == kAdditionalStreamsInfo:
    discard r.readStreams()
    id = r.rb()
  if id == kMainStreamsInfo:
    st = r.readStreams()
    id = r.rb()
  result.packPos = st.packPos
  result.packSizes = st.packSizes
  result.folders = st.folders
  if id == kEnd: return
  if id != kFilesInfo: fail("en-tête : liste des fichiers attendue")
  let nfiles = r.rint()
  var empty = newSeq[bool](nfiles)
  var emptyFile: seq[bool]
  var names: seq[string]
  var attrs = newSeq[uint32](nfiles)
  var hasAttr = newSeq[bool](nfiles)
  while true:
    let t = int(r.rnum())
    if t == kEnd: break
    let size = r.rnum()
    let stop = r.p + int(size)
    case t
    of kEmptyStream:
      empty = r.bits(nfiles)
    of kEmptyFile:
      var ne = 0
      for e in empty:
        if e: inc ne
      emptyFile = r.bits(ne)
    of kName:
      if r.rb() != 0: fail("noms externes non gérés")
      for _ in 0 ..< nfiles: names.add r.utf16Name()
    of kWinAttributes:
      hasAttr = r.bitsOrAll(nfiles)
      if r.rb() != 0: fail("attributs externes non gérés")
      for i in 0 ..< nfiles:
        if hasAttr[i]: attrs[i] = r.ru32()
    else: discard
    r.p = stop
  if names.len != nfiles: fail("noms de fichiers manquants")
  # répartition des fichiers dans les dossiers
  var folder = 0
  var inFolder = 0
  var offset = 0'i64
  var stream = 0
  var ei = 0
  for i in 0 ..< nfiles:
    var e = Entry7z(name: safeName(names[i]), folder: -1)
    if empty[i]:
      let isFile = ei < emptyFile.len and emptyFile[ei]
      inc ei
      e.isDir = not isFile or (hasAttr[i] and (attrs[i] and 0x10) != 0)
    else:
      while folder < st.folders.len and inFolder >= st.numUnpack[folder]:
        inc folder
        inFolder = 0
        offset = 0
      if folder >= st.folders.len or stream >= st.sizes.len: fail("fichiers et flux incohérents")
      e.folder = folder
      e.offset = offset
      e.size = st.sizes[stream]
      if stream < st.crcs.len:
        e.hasCrc = st.crcs[stream][0]
        e.crc = st.crcs[stream][1]
      offset += e.size
      inc inFolder
      inc stream
    result.entries.add e

proc extract7z*(path, dest: string): int =
  ## Extrait toute l'archive dans dest ; rend le nombre de fichiers écrits.
  let a = open7z(path)
  let d = cast[seq[byte]](a.data)
  createDir(dest)
  var cacheFolder = -1
  var buf: seq[byte]
  for e in a.entries:
    let target = dest / e.name
    if e.isDir:
      createDir(target)
      continue
    createDir(target.parentDir)
    if e.folder < 0:
      writeFile(target, "")
      inc result
      continue
    if e.folder != cacheFolder:
      buf = decodeFolder(d, a.packPos, a.packSizes, a.folders[e.folder])
      cacheFolder = e.folder
    if e.offset + e.size > buf.len: fail("fichier hors du dossier compressé : " & e.name)
    if e.hasCrc and e.size > 0 and
       crc32(cast[ptr UncheckedArray[byte]](addr buf[int(e.offset)]), int(e.size)) != e.crc: fail("CRC incorrect : " & e.name)
    var f = open(target, fmWrite)
    try:
      if e.size > 0: discard f.writeBuffer(unsafeAddr buf[int(e.offset)], int(e.size))
    finally:
      f.close()
    inc result
