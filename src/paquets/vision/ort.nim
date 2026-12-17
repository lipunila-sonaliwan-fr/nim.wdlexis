# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet vision : ONNX Runtime par son API C, chargée à l'exécution.
#
# L'API C d'ONNX Runtime est une table de pointeurs de fonctions (OrtApi) obtenue par
# OrtGetApiBase()->GetApi(version). La table ne fait que s'allonger d'une version à
# l'autre : les indices ci-dessous (onnxruntime_c_api.h) restent valables. On demande la
# version 16 (ONNX Runtime 1.16 et suivants).
#
# Bibliothèque cherchée : chemin donné, variable WDLEXIS_ONNXRUNTIME, dossier linOS /
# macOS / winOS à côté de l'exécutable, du dossier courant ou du programme, puis
# bibliothèques du système (libonnxruntime.so, libonnxruntime.dylib, onnxruntime.dll).

import std/[dynlib, os, strutils, locks]

const
  ApiVersion = 16'u32
  LibNames = when defined(windows): @["onnxruntime.dll"]
             elif defined(macosx): @["libonnxruntime.dylib"]
             else: @["libonnxruntime.so", "libonnxruntime.so.1"]
  OsDir = when defined(windows): "winOS" elif defined(macosx): "macOS" else: "linOS"

  # indices dans OrtApi (onnxruntime_c_api.h)
  iGetErrorMessage = 2
  iCreateEnv = 3
  iCreateSessionFromArray = 8
  iRun = 9
  iCreateSessionOptions = 10
  iSetSessionGraphOptimizationLevel = 23
  iSetIntraOpNumThreads = 24
  iSessionGetInputCount = 30
  iSessionGetOutputCount = 31
  iSessionGetInputTypeInfo = 33
  iSessionGetOutputTypeInfo = 34
  iSessionGetInputName = 36
  iSessionGetOutputName = 37
  iCreateTensorWithDataAsOrtValue = 49
  iGetTensorMutableData = 51
  iCastTypeInfoToTensorInfo = 55
  iGetDimensionsCount = 61
  iGetDimensions = 62
  iGetTensorTypeAndShape = 65
  iCreateCpuMemoryInfo = 69
  iAllocatorFree = 76
  iGetAllocatorWithDefaultOptions = 78
  iReleaseStatus = 93
  iReleaseMemoryInfo = 94
  iReleaseSession = 95
  iReleaseValue = 96
  iReleaseTypeInfo = 98
  iReleaseTensorTypeAndShapeInfo = 99
  iReleaseSessionOptions = 100

type
  OrtStatusPtr = pointer
  OrtApiBase = object
    getApi: proc (version: uint32): ptr UncheckedArray[pointer] {.cdecl, gcsafe.}
    getVersionString: proc (): cstring {.cdecl, gcsafe.}
  GetApiBaseFn = proc (): ptr OrtApiBase {.cdecl, gcsafe.}

  Tenseur* = object
    ## sortie d'un modèle : forme et valeurs (float32)
    forme*: seq[int]
    valeurs*: seq[float32]

  Modele* = ref object
    ## une session ONNX Runtime ; entrée unique en float32
    session: pointer
    nomsEntrees*, nomsSorties*: seq[string]
    formeEntree*: seq[int]
    formesSorties*: seq[seq[int]]
    chemin*: string

var
  oLock: Lock
  api: ptr UncheckedArray[pointer]
  env: pointer
  memInfo: pointer
  allocateur: pointer
  versionOrt: string
  erreurChargement*: string
  cheminBib*: string
initLock(oLock)

template f(i: int, T: typedesc): untyped = cast[T](api[i])

proc verifier(st: OrtStatusPtr, quoi: string) =
  if st != nil:
    let msg = $f(iGetErrorMessage, proc (s: pointer): cstring {.cdecl, gcsafe.})(st)
    f(iReleaseStatus, proc (s: pointer) {.cdecl, gcsafe.})(st)
    raise newException(IOError, "ONNX Runtime (" & quoi & ") : " & msg)

proc candidats(chemin: string, extra: openArray[string]): seq[string] =
  if chemin.len > 0:
    if dirExists(chemin):
      for n in LibNames: result.add chemin / n
    else: result.add chemin
  let e = getEnv("WDLEXIS_ONNXRUNTIME")
  if e.len > 0:
    if dirExists(e):
      for n in LibNames: result.add e / n
    else: result.add e
  var dossiers = @[getAppDir() / OsDir, getAppDir(), getCurrentDir() / OsDir]
  when defined(macosx):
    dossiers.add getAppDir() / ".." / "Resources" / OsDir
  for d in extra:
    if d.len > 0: dossiers.add d / OsDir
  for d in dossiers:
    for n in LibNames: result.add d / n
    # versions numérotées (libonnxruntime.so.1.20.1)
    if dirExists(d):
      for k, p in walkDir(d):
        let n = p.extractFilename
        if n.startsWith("libonnxruntime.so.") or (n.startsWith("libonnxruntime.") and n.endsWith(".dylib")):
          result.add p
  for n in LibNames: result.add n

proc chargerSansVerrou(chemin: string, extra: openArray[string]): bool =
  if api != nil: return true
  block:
    var lib: LibHandle
    for c in candidats(chemin, extra):
      if c.isAbsolute and not fileExists(c): continue
      lib = loadLib(c)
      if lib != nil:
        cheminBib = c
        break
    if lib == nil:
      erreurChargement = "ONNX Runtime introuvable : placez la bibliothèque (" & LibNames[0] &
        ") dans le dossier « " & OsDir & " » à côté de l'exécutable ou du programme, ou indiquez son " &
        "chemin avec l'option onnxruntime ou la variable WDLEXIS_ONNXRUNTIME " &
        "(https://github.com/microsoft/onnxruntime/releases, archive onnxruntime-<système>-<version>)"
      return false
    let g = cast[GetApiBaseFn](lib.symAddr("OrtGetApiBase"))
    if g == nil:
      erreurChargement = "bibliothèque sans OrtGetApiBase : " & cheminBib
      return false
    let base = g()
    versionOrt = $base.getVersionString()
    let t = base.getApi(ApiVersion)
    if t == nil:
      erreurChargement = "ONNX Runtime " & versionOrt & " trop ancien (1.16 ou plus requis)"
      return false
    api = t
    try:
      var e: pointer
      verifier(f(iCreateEnv, proc (lvl: cint, id: cstring, o: ptr pointer): pointer {.cdecl, gcsafe.})(3, "wdlexis", addr e), "CreateEnv")
      env = e
      var m: pointer
      verifier(f(iCreateCpuMemoryInfo, proc (t, mt: cint, o: ptr pointer): pointer {.cdecl, gcsafe.})(1, 0, addr m), "CreateCpuMemoryInfo")
      memInfo = m
      var al: pointer
      verifier(f(iGetAllocatorWithDefaultOptions, proc (o: ptr pointer): pointer {.cdecl, gcsafe.})(addr al), "GetAllocator")
      allocateur = al
    except IOError as ex:
      api = nil
      erreurChargement = ex.msg
      return false
  true

proc charger*(chemin = "", extra: openArray[string] = []): bool =
  ## Charge ONNX Runtime une fois ; erreurChargement explique un échec.
  withLock oLock:
    result = chargerSansVerrou(chemin, extra)

proc version*(): string = versionOrt

proc forme(info: pointer): seq[int] =
  var n: csize_t
  verifier(f(iGetDimensionsCount, proc (i: pointer, o: ptr csize_t): pointer {.cdecl, gcsafe.})(info, addr n), "GetDimensionsCount")
  if n == 0: return @[]
  var d = newSeq[int64](int(n))
  verifier(f(iGetDimensions, proc (i: pointer, o: ptr int64, n: csize_t): pointer {.cdecl, gcsafe.})(info, addr d[0], n), "GetDimensions")
  for x in d: result.add int(x)

proc formeTypeInfo(ti: pointer): seq[int] =
  var tinfo: pointer
  verifier(f(iCastTypeInfoToTensorInfo, proc (t: pointer, o: ptr pointer): pointer {.cdecl, gcsafe.})(ti, addr tinfo), "CastTypeInfoToTensorInfo")
  result = forme(tinfo)

proc ouvrir*(chemin: string, fils = 2): Modele =
  ## Charge un modèle .onnx (à appeler après charger()).
  if api == nil: raise newException(IOError, erreurChargement)
  if not fileExists(chemin): raise newException(IOError, "modèle introuvable : " & chemin)
  let donnees = readFile(chemin)
  var so: pointer
  verifier(f(iCreateSessionOptions, proc (o: ptr pointer): pointer {.cdecl, gcsafe.})(addr so), "CreateSessionOptions")
  defer: f(iReleaseSessionOptions, proc (p: pointer) {.cdecl, gcsafe.})(so)
  verifier(f(iSetIntraOpNumThreads, proc (o: pointer, n: cint): pointer {.cdecl, gcsafe.})(so, cint(max(1, fils))), "SetIntraOpNumThreads")
  verifier(f(iSetSessionGraphOptimizationLevel, proc (o: pointer, n: cint): pointer {.cdecl, gcsafe.})(so, 99), "SetSessionGraphOptimizationLevel")
  var s: pointer
  verifier(f(iCreateSessionFromArray, proc (e: pointer, d: pointer, n: csize_t, o: pointer, s: ptr pointer): pointer {.cdecl, gcsafe.})(
    env, unsafeAddr donnees[0], csize_t(donnees.len), so, addr s), "CreateSession " & chemin.extractFilename)
  result = Modele(session: s, chemin: chemin)
  var n: csize_t
  verifier(f(iSessionGetInputCount, proc (s: pointer, o: ptr csize_t): pointer {.cdecl, gcsafe.})(s, addr n), "SessionGetInputCount")
  for i in 0 ..< int(n):
    var nom: cstring
    verifier(f(iSessionGetInputName, proc (s: pointer, i: csize_t, a: pointer, o: ptr cstring): pointer {.cdecl, gcsafe.})(s, csize_t(i), allocateur, addr nom), "SessionGetInputName")
    result.nomsEntrees.add $nom
    discard f(iAllocatorFree, proc (a: pointer, p: pointer): pointer {.cdecl, gcsafe.})(allocateur, nom)
    if i == 0:
      var ti: pointer
      verifier(f(iSessionGetInputTypeInfo, proc (s: pointer, i: csize_t, o: ptr pointer): pointer {.cdecl, gcsafe.})(s, 0, addr ti), "SessionGetInputTypeInfo")
      result.formeEntree = formeTypeInfo(ti)
      f(iReleaseTypeInfo, proc (p: pointer) {.cdecl, gcsafe.})(ti)
  verifier(f(iSessionGetOutputCount, proc (s: pointer, o: ptr csize_t): pointer {.cdecl, gcsafe.})(s, addr n), "SessionGetOutputCount")
  for i in 0 ..< int(n):
    var nom: cstring
    verifier(f(iSessionGetOutputName, proc (s: pointer, i: csize_t, a: pointer, o: ptr cstring): pointer {.cdecl, gcsafe.})(s, csize_t(i), allocateur, addr nom), "SessionGetOutputName")
    result.nomsSorties.add $nom
    discard f(iAllocatorFree, proc (a: pointer, p: pointer): pointer {.cdecl, gcsafe.})(allocateur, nom)
    var ti: pointer
    verifier(f(iSessionGetOutputTypeInfo, proc (s: pointer, i: csize_t, o: ptr pointer): pointer {.cdecl, gcsafe.})(s, csize_t(i), addr ti), "SessionGetOutputTypeInfo")
    result.formesSorties.add formeTypeInfo(ti)
    f(iReleaseTypeInfo, proc (p: pointer) {.cdecl, gcsafe.})(ti)

proc executer*(m: Modele, entree: var seq[float32], forme: openArray[int]): seq[Tenseur] =
  ## Exécute le modèle sur une entrée float32 ; renvoie toutes les sorties.
  var dims = newSeq[int64](forme.len)
  for i, d in forme: dims[i] = int64(d)
  var valeur: pointer
  verifier(f(iCreateTensorWithDataAsOrtValue, proc (mi: pointer, d: pointer, n: csize_t, s: ptr int64, sn: csize_t,
      t: cint, o: ptr pointer): pointer {.cdecl, gcsafe.})(memInfo, addr entree[0], csize_t(entree.len * 4),
      addr dims[0], csize_t(dims.len), 1, addr valeur), "CreateTensor")
  defer: f(iReleaseValue, proc (p: pointer) {.cdecl, gcsafe.})(valeur)
  var nomsE = allocCStringArray(m.nomsEntrees[0 .. 0])
  var nomsS = allocCStringArray(m.nomsSorties)
  defer:
    deallocCStringArray(nomsE)
    deallocCStringArray(nomsS)
  var sorties = newSeq[pointer](m.nomsSorties.len)
  verifier(f(iRun, proc (s: pointer, ro: pointer, ne: cstringArray, e: ptr pointer, nn: csize_t, ns: cstringArray,
      nsn: csize_t, o: ptr pointer): pointer {.cdecl, gcsafe.})(m.session, nil, nomsE, addr valeur, 1, nomsS,
      csize_t(sorties.len), addr sorties[0]), "Run " & m.chemin.extractFilename)
  for o in sorties:
    var info: pointer
    verifier(f(iGetTensorTypeAndShape, proc (v: pointer, o: ptr pointer): pointer {.cdecl, gcsafe.})(o, addr info), "GetTensorTypeAndShape")
    let fo = forme(info)
    f(iReleaseTensorTypeAndShapeInfo, proc (p: pointer) {.cdecl, gcsafe.})(info)
    var n = 1
    for d in fo: n *= max(d, 1)
    var p: pointer
    verifier(f(iGetTensorMutableData, proc (v: pointer, o: ptr pointer): pointer {.cdecl, gcsafe.})(o, addr p), "GetTensorMutableData")
    var t = Tenseur(forme: fo, valeurs: newSeq[float32](n))
    if n > 0: copyMem(addr t.valeurs[0], p, n * 4)
    result.add t
    f(iReleaseValue, proc (p: pointer) {.cdecl, gcsafe.})(o)

proc fermer*(m: Modele) =
  if m != nil and m.session != nil and api != nil:
    f(iReleaseSession, proc (p: pointer) {.cdecl, gcsafe.})(m.session)
    m.session = nil
