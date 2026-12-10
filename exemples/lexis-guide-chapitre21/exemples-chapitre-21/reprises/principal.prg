&& principal.prg : les reprises par le calcul général donnent les mêmes résultats
locale t : entier = 3.0             && 3.0 est accepté par « entier »
? t + 1, type(t + 1)                && repris par le calcul général, comme avant
locale n : entier                   && nul jusqu'à la première affectation
essayer
  ? n + 1
capturer e
  ? "erreur :", e
finessayer
locale m : entier = 9223372036854775807
m = m + 1                           && débordement : le même qu'avant
? m
