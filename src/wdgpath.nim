# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# Dossier de base des ressources (bibliothèques linOS/macOS/winOS, polices ttf/ ou ttf.7z) :
#   1. la variable d'environnement WDGUI_PATH si elle désigne un dossier ;
#   2. le dossier de l'exécutable (lancement par double-clic depuis le Finder, où
#      le dossier courant est le dossier personnel), ou ../Resources dans un .app ;
#   3. le dossier courant (comportement historique).
import std/os

proc wdguiBase*(probe: string): string =
  ## probe : chemin relatif d'une ressource attendue (ex. "macOS/libSDL3.dylib").
  let env = getEnv("WDGUI_PATH")
  if env.len > 0 and dirExists(env): return env
  let app = getAppDir()
  for d in [app, app / ".." / "Resources", getCurrentDir()]:
    if fileExists(d / probe) or dirExists(d / probe): return d
  "."

#
# Windows : bibliothèques chargées par leur seul nom (OpenSSL de la bibliothèque standard
# de Nim, libssl-1_1-x64.dll et libcrypto-1_1-x64.dll, et leurs dépendances) cherchées
# aussi dans winOS. Le dossier est déclaré au chargement de l'exécutable, avant
# l'initialisation de Nim qui ouvre ces bibliothèques. Ordre : WDGUI_PATH\winOS, puis
# winOS à côté de l'exécutable, puis winOS dans le dossier courant. Les DLL posées à
# côté de l'exécutable restent trouvées en premier.
#

when defined(windows):
  {.emit: """/*INCLUDESECTION*/
#include <windows.h>
""".}
  {.emit: """
static int wdgWinOS(wchar_t* base, DWORD n) {
  if (n == 0 || n > 32000) return 0;
  wchar_t p[32800];
  lstrcpynW(p, base, 32000);
  lstrcatW(p, L"\\winOS");
  DWORD a = GetFileAttributesW(p);
  if (a == INVALID_FILE_ATTRIBUTES || !(a & FILE_ATTRIBUTE_DIRECTORY)) return 0;
  return SetDllDirectoryW(p) != 0;
}

__attribute__((constructor)) static void wdgDllDirectory(void) {
  static wchar_t b[32768];
  DWORD n = GetEnvironmentVariableW(L"WDGUI_PATH", b, 32768);
  if (n > 0 && n < 32768 && wdgWinOS(b, n)) return;
  n = GetModuleFileNameW(NULL, b, 32768);
  if (n > 0 && n < 32768) {
    wchar_t* s = b + n;
    while (s > b && *s != L'\\' && *s != L'/') s--;
    *s = 0;
    if (wdgWinOS(b, (DWORD)(s - b))) return;
  }
  n = GetCurrentDirectoryW(32768, b);
  if (n > 0 && n < 32768) wdgWinOS(b, n);
}
""".}

#
# Polices : dossier ttf, ou archive ttf.7z décompressée une fois dans le cache
# de l'utilisateur (~/.cache/wdlexis, ~/Library/Caches/wdlexis, %LOCALAPPDATA%\wdlexis\cache).
#

import std/[locks, strutils, times]
import wd7z

var ttfLock: Lock
initLock(ttfLock)
var ttfCached {.global.}: string

proc hasFonts(d: string): bool =
  if not dirExists(d): return false
  for k, f in walkDir(d):
    let l = f.toLowerAscii
    if k in {pcFile, pcLinkToFile} and (l.endsWith(".ttf") or l.endsWith(".otf")):
      return true

proc ttfFromArchive(arc: string): string =
  ## Dossier des polices extraites de arc (extraction faite une seule fois par version
  ## de l'archive ; les extractions des versions précédentes sont supprimées).
  let info = getFileInfo(arc)
  let key = "ttf-" & toHex(info.size, 8).toLowerAscii & "-" & toHex(info.lastWriteTime.toUnix, 10).toLowerAscii
  let cache = getCacheDir("wdlexis")
  let root = cache / key
  if not fileExists(root / ".complet"):
    let tmp = cache / key & ".tmp" & $getCurrentProcessId()
    removeDir(tmp)
    discard extract7z(arc, tmp)
    writeFile(tmp / ".complet", arc)
    try:
      removeDir(root)
      moveDir(tmp, root)
    except OSError:
      removeDir(tmp)                       # extraite au même moment par un autre programme
      if not fileExists(root / ".complet"): raise
    for k, d in walkDir(cache):
      let n = extractFilename(d)
      if k == pcDir and n.startsWith("ttf-") and n != key and ".tmp" notin n:
        try: removeDir(d) except OSError: discard
  result = root
  if not hasFonts(root):                   # archive contenant le dossier ttf lui-même
    for k, d in walkDir(root):
      if k == pcDir and hasFonts(d): return d

proc ttfDir*(): string =
  ## Dossier des polices fournies (Poppins, Lora, JuliaMono, DejaVu, GoNoto...) : le dossier
  ## ttf, ou à défaut l'archive ttf.7z (décompressée dans le cache), cherchés dans
  ## WDGUI_PATH, à côté de l'exécutable, dans ../Resources (.app), puis dans le dossier courant.
  {.cast(gcsafe).}:
    withLock ttfLock:
      if ttfCached.len > 0: return ttfCached
      var bases: seq[string]
      let env = getEnv("WDGUI_PATH")
      if env.len > 0 and dirExists(env): bases.add env
      let app = getAppDir()
      bases.add [app, app / ".." / "Resources", getCurrentDir()]
      for b in bases:
        if hasFonts(b / "ttf"):
          ttfCached = b / "ttf"
          break
        if fileExists(b / "ttf.7z"):
          try:
            ttfCached = ttfFromArchive(b / "ttf.7z")
            break
          except CatchableError as e:
            stderr.writeLine "wdlexis+ : polices de " & b / "ttf.7z" & " illisibles (" & e.msg & ")"
      if ttfCached.len == 0: ttfCached = "ttf"
      result = ttfCached
