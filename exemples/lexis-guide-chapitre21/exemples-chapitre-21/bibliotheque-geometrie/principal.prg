&& geometrie : bibliothèque d'exemple (Lexis+ .lxb et bibliothèque OS)
&& En tête : initialisation (exécutée au premier appel).
version_geometrie = "1.0"

fonction SURFACE(largeur : nombre, hauteur : nombre) : nombre
retourner largeur * hauteur

fonction CERCLE(rayon : nombre) : table
retourner {perimetre = 2 * pi() * rayon, surface = pi() * rayon ^ 2}

fonction SALUER(nom : chaine) : chaine
retourner "Bonjour " + nom + " !"

fonction TOTAL(valeurs : table) : nombre
  locale s : decimal = 0.0
  pour chaque v dans valeurs
    s = s + v
  suivant
retourner s

fonction VERSION() : chaine
retourner version_geometrie

fonction ETIQUETTE(article : table) : chaine
  && clefs reçues telles quelles du JSON : article["nom"] (article.nom lit la clef NOM)
retourner article["nom"] + " : " + chaine(article["prix"]) + " €"
