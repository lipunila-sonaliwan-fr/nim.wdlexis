&& Compilation en fermetures : mêmes résultats (et mêmes erreurs) que l'interprétation
&& par l'arbre, en particulier pour les calculs typés sur int64 / float64 et leurs
&& reprises génériques (nul, 3.0 rangé dans un entier, débordement, divisions).

procedure TEST
  ARITH_TYPEE()
  REPRISES()
  ERREURS()
  BOUCLES()
  CONDITIONS()
  AFFECTATIONS()
  ? "fib(20) =", FIB(20), " somme =", SOMME(1000), " moyenne =", MOYENNE(10)
retourner

procedure ARITH_TYPEE
  locale a : entier = 7
  locale b : entier = -3
  locale x : decimal = 2.5
  locale y : decimal = 0.5
  ? a + b, a - b, a * b, a % b, -a % 3, a / b, a / 7, a ^ 2
  ? x + y, x * y, x / y, x - a, a * x, (a + b) * x, x % y, -x
  ? (a + 1) * (b - 1) - a % 2, 9223372036854775807 + a - 6
  locale m : entier = 9223372036854775807
  m = m + 1
  ? "débordement :", m
retourner

procedure REPRISES
  && entier pas encore affecté (nul) : erreur de l'arbre, interceptée
  locale n : entier
  essayer
    ? n + 1
  capturer e
    ? "nul :", e
  finessayer
  ? "nul = 0 :", n = 0, " nul <> 0 :", n <> 0
  && 3.0 accepté par « entier » : le calcul reprend en générique (résultat décimal)
  locale t : entier = 3.0
  ? "3.0 :", t + 1, t * 2, t / 2, type(t + 1)
  locale d : decimal = 4
  ? "décimal = entier :", d + 0.5, d * 2, d / 3, type(d * 2)
  d = d + 1
  ? "d :", d, type(d)
retourner

procedure ERREURS
  locale z : entier = 0
  locale u : decimal = 0.0
  locale k : entier = 5
  essayer
    ? k % z
  capturer e
    ? "mod :", e
  finessayer
  essayer
    ? 1.5 / u
  capturer e
    ? "div :", e
  finessayer
  essayer
    ? k / z
  capturer e
    ? "div entière :", e
  finessayer
  essayer
    ? k + "abc"
  capturer e
    ? "concat :", e
  finessayer
retourner

procedure BOUCLES
  locale s : entier = 0
  pour i = 1 a 10
    s += i
  suivant
  ? "pour :", s
  s = 0
  pour i = 10 a 1 pas -3
    s = s * 10 + i
  suivant
  ? "pas -3 :", s
  locale f : decimal = 0.0
  pour v = 0 a 1 pas 0.25
    f = f + v
  suivant
  ? "pas décimal :", f
  && la variable de boucle modifiée par le corps
  locale vu = {}
  pour i = 1 a 10
    inserer i dans vu
    i = i + 2
  suivant
  ? "modifiée :", joindre(vu, ",")
  && sortir / boucler / retourner depuis une boucle imbriquée
  ? "cherche :", CHERCHE(7), CHERCHE(99)
  locale w : entier = 0
  locale c = 0
  tantque w < 20
    w += 1
    si w % 2 = 0
      boucler
    finsi
    si w > 15
      sortir
    finsi
    c += 1
  fintantque
  ? "tantque :", w, c
  locale t = {a = 1, b = 2, c = 3}
  locale total = 0
  pour chaque k, v dans t
    total += v
  suivant
  ? "pour chaque :", total
  && compteur lu en entier : modifié en décimal ou en chaîne par le corps
  locale r = {}
  pour i = 1 a 6
    inserer i * 2 dans r
    si i = 2
      i = i + 0.5
    finsi
  suivant
  ? "compteur décimal :", joindre(r, ",")
  essayer
    pour i = 1 a 3
      ? "tour", i % 2
      i = "x"
    suivant
  capturer e
    ? "compteur chaîne :", e
  finessayer
retourner

fonction CHERCHE(n : entier) : logique
  pour i = 1 a 5
    pour j = 1 a 5
      si i + j = n
        retourner vrai
      finsi
    suivant
  suivant
retourner faux

procedure CONDITIONS
  locale a : entier = 3
  locale x : decimal = 3.0
  ? a = x, a < x, a <= x, x >= a, a <> x, a > 2.5, a < 3.5
  ? sisinon(a > 2 et x < 4, "oui", "non"), non (a = 3), a = 3 ou rien(), a <> 3 et rien()
  locale s = "abc"
  ? s < "abd", s = "abc", "b" $ s, 1 = "1", nul = nul, nul = faux
retourner

fonction RIEN()
  ? "non appelée"
retourner faux

procedure AFFECTATIONS
  locale e : entier = 1
  essayer
    e = 2.5
  capturer err
    ? "affectation :", err
  finessayer
  ? "e :", e
  locale t = {1, 2, 3}
  t[2] += 10
  t[4] = t[1] + t[2]
  ? joindre(t, ",")
  locale o = {}
  fixermetatable o, {__add = @PLUS_META}
  ? "métatable :", o + 5
  stocker 4 dans p, q
  ? p + q
retourner

fonction PLUS_META(a, b)
retourner "meta " + chaine(b)

fonction FIB(n : entier) : entier
  si n < 2
    retourner n
  finsi
retourner FIB(n - 1) + FIB(n - 2)

fonction SOMME(n : entier) : entier
  locale s : entier = 0
  locale i : entier = 1
  tantque i <= n
    s = s + i * i % 7
    i = i + 1
  fintantque
retourner s

fonction MOYENNE(n : entier) : decimal
  locale s : decimal = 0.0
  pour i = 1 a n
    s = s + i / 2.0
  suivant
retourner s / n
