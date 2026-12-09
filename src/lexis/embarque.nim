# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   Lexis+ - projet embarqué : applications générées et bibliothèques Lexis+ (.lxb)
#
# Un projet embarqué est une liste d'entrées (nom, données) :
#   « @type », « @nom », « @principal », « @cible », « @ast » (signature de l'arbre,
#   voir astbin.nim), puis « ast:<chemin relatif> » (arbre d'un fichier .prg).
#   (Les anciens projets, format 1, contenaient « prg:<chemin> » : le texte des sources.)
#
# Format 2 :   u32 (graine xor GraineMasque)  puis, embrouillé avec la graine :
#              "WDLXB2" u32 n  puis n fois : u32 lgNom, nom, u32 lgDonnées, données
# Format 1 :   embrouillé avec la graine fixe 0x5EED1234 : "WDLXB1" … (relu pour les
#              applications générées avant le format 2).
#
# La graine est tirée au hasard à chaque génération : deux compilations du même projet
# ne donnent pas les mêmes octets. L'embrouillage cache le contenu à la lecture du
# binaire ; ce n'est pas un chiffrement (la graine est dans les données).

import std/[times, monotimes, os]
# Pas de std/sysrand : sous macOS il inclut <Security/SecRandom.h>, absent du
# sysroot de Zig (compilation croisée vers macos-x64 / macos-arm64 impossible).

const
  MagicV1 = "WDLXB1"
  MagicV2 = "WDLXB2"
  GraineV1 = 0x5EED1234'u32
  GraineMasque = 0x9E3779B9'u32

type BundleError* = object of ValueError

proc embrouiller*(data: var string, graine: uint32, debut = 0) =
  ## Symétrique : la même graine désembrouille.
  var k = graine
  for i in debut ..< data.len:
    k = k xor (k shl 13)
    k = k xor (k shr 17)
    k = k xor (k shl 5)
    data[i] = char(uint8(ord(data[i])) xor uint8(k and 0xFF))

proc melanger(x: var uint64): uint64 =
  ## splitmix64
  x += 0x9E3779B97F4A7C15'u64
  var z = x
  z = (z xor (z shr 30)) * 0xBF58476D1CE4E5B9'u64
  z = (z xor (z shr 27)) * 0x94D049BB133111EB'u64
  z xor (z shr 31)

proc nouvelleGraine*(): uint32 =
  ## Graine tirée à chaque génération : /dev/urandom quand il existe (Linux, macOS),
  ## sinon (Windows) horloge, compteur monotone, n° de processus et adresse de pile.
  var x = uint64(epochTime() * 1e6) xor uint64(getMonoTime().ticks) xor
          (uint64(getCurrentProcessId()) shl 32)
  var pile = 0
  x = x xor cast[uint64](addr pile)
  when not defined(windows):
    var f: File
    if open(f, "/dev/urandom"):
      var b: array[8, byte]
      if readBuffer(f, addr b[0], 8) == 8:
        for i in 0 .. 7: x = x xor (uint64(b[i]) shl (8 * i))
      close(f)
  result = uint32(melanger(x) and 0xFFFFFFFF'u64)
  if result == 0: result = 0x2545F491'u32       # une graine nulle n'embrouillerait rien.

proc addU32(r: var string, v: uint32) =
  for i in 0 .. 3: r.add char((v shr (8 * i)) and 0xFF)

proc encoderProjet*(entrees: openArray[(string, string)], graine = nouvelleGraine()): string =
  var corps = MagicV2
  corps.addU32 uint32(entrees.len)
  for (k, v) in entrees:
    corps.addU32 uint32(k.len)
    corps.add k
    corps.addU32 uint32(v.len)
    corps.add v
  embrouiller(corps, graine)
  result.addU32(graine xor GraineMasque)
  result.add corps

proc lireEntrees(d: string, debut: int): seq[(string, string)] =
  var pos = debut
  proc u32(): int =
    if pos + 4 > d.len: raise newException(BundleError, "projet embarqué tronqué")
    result = ord(d[pos]) or (ord(d[pos+1]) shl 8) or (ord(d[pos+2]) shl 16) or (ord(d[pos+3]) shl 24)
    pos += 4
  proc str(): string =
    let l = u32()
    if l < 0 or pos + l > d.len: raise newException(BundleError, "projet embarqué tronqué")
    result = d[pos ..< pos + l]
    pos += l
  let n = u32()
  for _ in 0 ..< n:
    let k = str()
    let v = str()
    result.add (k, v)

proc decoderProjet*(data: string): seq[(string, string)] =
  ## Entrées d'un projet embarqué (format 2, ou format 1 des générations précédentes).
  if data.len >= 10:
    var v1 = data[0 ..< 6]
    embrouiller(v1, GraineV1)
    if v1 == MagicV1:
      var d = data
      embrouiller(d, GraineV1)
      return lireEntrees(d, 6)
  if data.len < 14: raise newException(BundleError, "projet embarqué invalide")
  let g = (uint32(ord(data[0])) or (uint32(ord(data[1])) shl 8) or (uint32(ord(data[2])) shl 16) or
           (uint32(ord(data[3])) shl 24)) xor GraineMasque
  var d = data[4 .. ^1]
  embrouiller(d, g)
  if d[0 ..< 6] != MagicV2: raise newException(BundleError, "projet embarqué invalide")
  lireEntrees(d, 6)
