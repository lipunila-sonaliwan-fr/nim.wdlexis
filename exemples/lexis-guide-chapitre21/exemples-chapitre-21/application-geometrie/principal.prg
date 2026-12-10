&& appli/principal.prg : utilise la bibliothèque Lexis+ lib/geometrie.lxb
locale geo = paquet("geometrie")          && charge, initialise, renvoie ses fonctions
? geo.surface(3, 4.5)                     && 13.5
locale c = geo.cercle(2)
? arrondi(c.surface, 2), arrondi(c.perimetre, 2)
? geo.saluer("Ada")
? geo.total({1, 2, 3.5}), geo.version()
essayer
  ? geo.saluer(42)
capturer e
  ? "erreur :", e
finessayer
pour chaque b dans bibliotheques()
  ? b.nom, b.chemin
suivant
? paquet("geometrie") = geo               && même table : chargée une seule fois
