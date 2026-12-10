# appel.py : utiliser la bibliothèque Lexis+ « geometrie » depuis Python (ctypes).
import ctypes, json, sys

nom = {"win32": "geometrie.dll", "darwin": "libgeometrie.dylib"}.get(sys.platform, "./libgeometrie.so")
lib = ctypes.CDLL(nom)
lib.wdlexis_appeler.argtypes = [ctypes.c_char_p, ctypes.c_char_p]
lib.wdlexis_appeler.restype = ctypes.c_void_p          # pointeur brut : à libérer
lib.wdlexis_liberer.argtypes = [ctypes.c_void_p]
lib.wdlexis_derniere_erreur.restype = ctypes.c_char_p

def appeler(procedure, *args):
    """Appelle une procédure Lexis+ ; arguments et résultat en JSON."""
    p = lib.wdlexis_appeler(procedure.encode(), json.dumps(args).encode())
    if not p:
        raise RuntimeError(lib.wdlexis_derniere_erreur().decode())
    try:
        return json.loads(ctypes.string_at(p).decode())
    finally:
        lib.wdlexis_liberer(p)

print(appeler("surface", 3, 4.5))              # 13.5
c = appeler("cercle", 2)                       # clefs en majuscules
print(round(c["SURFACE"], 2), round(c["PERIMETRE"], 2))
print(appeler("saluer", "Ada"))
print(appeler("total", [1, 2, 3.5]))
print(appeler("etiquette", {"nom": "Stylo", "prix": 2.5}))
try:
    appeler("saluer", 42)
except RuntimeError as e:
    print("erreur :", e)
lib.wdlexis_terminer()
