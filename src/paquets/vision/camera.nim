# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet vision : caméras par l'API caméra de SDL3 (3.2 et suivants), chargée à
#   l'exécution depuis la même bibliothèque que l'interface (linOS/libSDL3.so, macOS/…,
#   winOS/SDL3.dll). Pilotes : V4L2 et PipeWire (Linux), AVFoundation (macOS), Media
#   Foundation (Windows). Les images sont converties en RVB 24 bits par SDL.

import std/[dynlib, os]
import ../../wdgpath
from ../../nimllm/image import Image

const
  SDL_INIT_CAMERA = 0x00010000'u32
  SDL_PIXELFORMAT_RGB24 = 0x17101803'u32
  SdlLib = when defined(windows): "winOS/SDL3.dll"
           elif defined(macosx): "macOS/libSDL3.dylib"
           else: "linOS/libSDL3.so"

type
  CameraSpec {.bycopy.} = object
    format, colorspace: uint32
    width, height, fpsNum, fpsDen: cint
  Surface = object
    flags, format: uint32
    w, h, pitch: cint
    pixels: pointer
  InfoCamera* = object
    numero*: int
    id*: uint32
    nom*: string
    position*: string
  Camera* = ref object
    cam: pointer
    largeur*, hauteur*: int
    nom*: string

var
  lib: LibHandle
  erreurCamera*: string
  initSub: proc (f: uint32): bool {.cdecl, gcsafe.}
  getError: proc (): cstring {.cdecl, gcsafe.}
  sdlFree: proc (p: pointer) {.cdecl, gcsafe.}
  getCameras: proc (n: ptr cint): ptr UncheckedArray[uint32] {.cdecl, gcsafe.}
  getCameraName: proc (id: uint32): cstring {.cdecl, gcsafe.}
  getCameraPosition: proc (id: uint32): cint {.cdecl, gcsafe.}
  openCamera: proc (id: uint32, spec: ptr CameraSpec): pointer {.cdecl, gcsafe.}
  closeCamera: proc (c: pointer) {.cdecl, gcsafe.}
  acquire: proc (c: pointer, ts: ptr uint64): ptr Surface {.cdecl, gcsafe.}
  release: proc (c: pointer, s: ptr Surface) {.cdecl, gcsafe.}
  permission: proc (c: pointer): cint {.cdecl, gcsafe.}
  getFormat: proc (c: pointer, s: ptr CameraSpec): bool {.cdecl, gcsafe.}
  convert: proc (s: ptr Surface, f: uint32): ptr Surface {.cdecl, gcsafe.}
  destroy: proc (s: ptr Surface) {.cdecl, gcsafe.}
  pret: bool

proc sym[T](nom: string, v: var T): bool =
  v = cast[T](lib.symAddr(nom))
  v != nil

proc charger*(): bool =
  ## SDL3 et son sous-système caméra
  if pret: return true
  let base = wdguiBase(SdlLib)
  let chemin = if base == ".": SdlLib else: base / SdlLib
  lib = loadLib(chemin)
  if lib == nil: lib = loadLib(chemin.extractFilename)
  if lib == nil:
    erreurCamera = "SDL3 introuvable (" & chemin & ")"
    return false
  if not (sym("SDL_InitSubSystem", initSub) and sym("SDL_GetError", getError) and sym("SDL_free", sdlFree) and
          sym("SDL_GetCameras", getCameras) and sym("SDL_GetCameraName", getCameraName) and
          sym("SDL_GetCameraPosition", getCameraPosition) and sym("SDL_OpenCamera", openCamera) and
          sym("SDL_CloseCamera", closeCamera) and sym("SDL_AcquireCameraFrame", acquire) and
          sym("SDL_ReleaseCameraFrame", release) and sym("SDL_GetCameraPermissionState", permission) and
          sym("SDL_GetCameraFormat", getFormat) and sym("SDL_ConvertSurface", convert) and
          sym("SDL_DestroySurface", destroy)):
    erreurCamera = "cette version de SDL3 n'a pas l'API caméra (SDL 3.2 ou plus requis)"
    return false
  if not initSub(SDL_INIT_CAMERA):
    erreurCamera = "sous-système caméra de SDL3 : " & $getError()
    return false
  pret = true
  true

proc cameras*(): seq[InfoCamera] =
  if not charger(): return
  var n: cint
  let ids = getCameras(addr n)
  if ids == nil: return
  for i in 0 ..< int(n):
    let id = ids[i]
    let p = getCameraPosition(id)
    let pos = if p == 1: "avant" elif p == 2: "arrière" else: "inconnue"
    result.add InfoCamera(numero: i, id: id, nom: $getCameraName(id), position: pos)
  sdlFree(ids)

proc ouvrir*(numero, largeur, hauteur: int): Camera =
  if not charger(): raise newException(IOError, erreurCamera)
  let l = cameras()
  if l.len == 0: raise newException(IOError, "aucune caméra trouvée")
  if numero < 0 or numero >= l.len:
    raise newException(IOError, "caméra " & $numero & " absente (" & $l.len & " caméra(s))")
  var spec = CameraSpec(format: SDL_PIXELFORMAT_RGB24, width: cint(largeur), height: cint(hauteur), fpsNum: 30, fpsDen: 1)
  let c = openCamera(l[numero].id, addr spec)
  if c == nil: raise newException(IOError, "ouverture de la caméra " & $numero & " : " & $getError())
  result = Camera(cam: c, largeur: largeur, hauteur: hauteur, nom: l[numero].nom)
  var s: CameraSpec
  if getFormat(c, addr s) and s.width > 0:
    result.largeur = s.width
    result.hauteur = s.height

proc permise*(c: Camera): int =
  ## 1 : autorisée ; 0 : en attente de l'utilisateur ; -1 : refusée
  int(permission(c.cam))

proc lire*(c: Camera, horodatage: var uint64): Image =
  ## image suivante, ou nil s'il n'y en a pas encore
  let s = acquire(c.cam, addr horodatage)
  if s == nil: return nil
  var src = s
  var conv: ptr Surface = nil
  if s.format != SDL_PIXELFORMAT_RGB24:
    conv = convert(s, SDL_PIXELFORMAT_RGB24)
    if conv == nil:
      release(c.cam, s)
      raise newException(IOError, "conversion de l'image de la caméra : " & $getError())
    src = conv
  let w = int(src.w)
  let h = int(src.h)
  result = Image(width: w, height: h, pixels: newSeq[uint8](w * h * 3))
  let base = cast[ptr UncheckedArray[uint8]](src.pixels)
  for y in 0 ..< h:
    copyMem(addr result.pixels[y * w * 3], addr base[y * int(src.pitch)], w * 3)
  if conv != nil: destroy(conv)
  release(c.cam, s)

proc fermer*(c: Camera) =
  if c != nil and c.cam != nil:
    closeCamera(c.cam)
    c.cam = nil
