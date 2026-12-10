ui = paquet("interface")
fen = ui.fenetre{titre = "Action!", largeur = 620, hauteur = 520}
fen.surdepot = @DEPOT

procedure DEPOT(ev)
  locale p = ev.texte                       && chemin du fichier déposé
  si non finitpar(minuscule(p), ".act")
    ui.alerte("« " + fichier.nom(p) + " » n'est pas un scénario.", "information", "Action!")
    retourner
  finsi
  si ev.index = 1                           && déposé sur la fenêtre
    CONCEPTEUR_OUVRIR(p)
  sinon                                     && ouvert par le système
    EXECUTION_OUVRIR(p)
  finsi
retourner

procedure CONCEPTEUR_OUVRIR(p)
retourner
procedure EXECUTION_OUVRIR(p)
retourner
