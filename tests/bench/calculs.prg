fonction FIB(n)
  si n < 2
    retourner n
  finsi
retourner FIB(n - 1) + FIB(n - 2)

fonction FIBT(n : entier) : entier
  si n < 2
    retourner n
  finsi
retourner FIBT(n - 1) + FIBT(n - 2)

fonction BOUCLE(n)
  locale s = 0
  locale i = 1
  tantque i <= n
    s = s + i * i % 7
    i = i + 1
  fintantque
retourner s

fonction BOUCLET(n : entier) : entier
  locale s : entier = 0
  locale i : entier = 1
  tantque i <= n
    s = s + i * i % 7
    i = i + 1
  fintantque
retourner s

fonction FLOT(n)
  locale x = 0.0
  pour i = 1 a n
    x = x * 0.999 + i / 3.0
  suivant
retourner x

fonction FLOTT(n : entier) : decimal
  locale x : decimal = 0.0
  locale k : decimal = 0.0
  pour i = 1 a n
    k = k + 1.0
    x = x * 0.999 + k / 3.0
  suivant
retourner x

fonction TABLES(n)
  locale t = {}
  pour i = 1 a n
    inserer i * 2 dans t
  suivant
  locale s = 0
  pour chaque v dans t
    s = s + v
  suivant
  pour i = 1 a n
    t[i] = t[i] + 1
  suivant
retourner s + #t

fonction CHAINES(n)
  locale s = ""
  locale c = 0
  pour i = 1 a n
    s = "x" + chaine(i % 10)
    si s = "x5"
      c = c + 1
    finsi
  suivant
retourner c

fonction POURT(n : entier) : entier
  locale s : entier = 0
  pour i = 1 a n
    si i % 3 = 0
      s = s + i * 2
    finsi
  suivant
retourner s

fonction POUR(n)
  locale s = 0
  pour i = 1 a n
    si i % 3 = 0
      s = s + i * 2
    finsi
  suivant
retourner s
