&& principal.prg : les signatures typées, lues par programme
locale typees = 0
locale toutes = lexis.documentation()
pour chaque d dans toutes
  si d.propriétaire = "" et (d.nom = "souschaîne" ou d.nom = "code")
    ? d.typée, "→", d.résultat
  finsi
  si d.résultat <> ""
    typees = typees + 1
  finsi
suivant
? typees, "sur", #toutes, "entrées ont un résultat typé"
