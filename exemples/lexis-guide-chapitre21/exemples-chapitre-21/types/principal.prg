&& principal.prg : des calculs typés, compilés sur entiers et décimaux machine
? SOMME_CARRES(1000000)
? arrondi(CAPITAL(1000, 2.5, 10), 2)

fonction SOMME_CARRES(n : entier) : entier
  locale s : entier = 0
  pour i = 1 a n                    && compteur entier : lu sans conversion
    s = s + (i * i) % 7             && calculé sur int64
  suivant
retourner s

fonction CAPITAL(depart : decimal, taux : decimal, annees : entier) : decimal
  locale c : decimal = depart
  pour a = 1 a annees
    c = c * (1 + taux / 100)        && calculé sur float64
  suivant
retourner c
