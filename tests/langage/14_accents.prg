&& Noms et mots-clés insensibles aux accents : « procédure » = « procedure »,
&& « à » = « a », « jusqu'à » (droite ou typographique) = « jusqua », « état » = « ETAT ».

procédure TEST
  locale total = 0
  pour i = 1 à 4
    total += i
  suivant
  pour j = 1 jusqu'à 2
    total += j
  suivant
  pour k = 1 jusqu’à 2 pas 1
    total += k
  suivant
  pour m = 1 a 2
    total += m
  suivant
  ? "boucles", total
  état = "ok"
  ? Etat, ETAT, état, ÉTAT
  locale t = {}
  insérer "a" dans t
  insérer "b" dans t position 1
  insérer 7 dans t clé "SEPT"
  ? t[1], t[2], t.sept, nbéléments(t), nbelements(t)
  retirer de t position 1 dans enlevé
  ? enlevé, enleve
  libérer enlevé
  ? enlevé = nul
  locale fiche = {durée = 3, numéro = 12}
  ? fiche.duree, fiche.DURÉE, fiche.numero
  ? souschaîne("abcdef", 2, 3), souschaine("abcdef", 2, 3), répliquer("ab", 2)
  ? paquet("réseau") <> nul, paquet("système") <> nul, système.plateforme() = systeme.plateforme()
  ? MOITIÉ(9), moitie(3)
  locale f : procédure = @AFFICHER
  f("par référence")
  locale mt = {}
  mt.__index = mt
  mt:procédure DOUBLER comme double
  locale o = fixermétatable({v = 21}, mt)
  ? o:double(), obtenirmetatable(o) = mt
  essayer
    erreur "oups"
  capturer e
    ? "capturé :", e
  finessayer
  ? #requête("select 1 as numéro union all select 2"), requete("select 5 as durée")[1].duree
finprocédure

procédure AFFICHER(texte : chaîne)
  ? texte
finprocédure

fonction MOITIE(n : entier) : décimal
retourner n / 2

procédure DOUBLER(soi)
retourner soi.v * 2
