&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Atelier Lexis+ : boîte « Générer l'application ». Les choix sont ceux de
&& l'atelier natif et s'enregistrent au même format (.wdlexis/application.ini) ;
&& la compilation est faite par l'outil wdlexisgen livré avec le runtime, lancé en
&& arrière-plan (systeme.lancer) : son journal s'affiche dans la page « Détails ».
&& Deux pages comme l'atelier natif : « Projet » (options) et « Détails » (journal
&& coloré des commandes, grisée jusqu'à la compilation) ; en pied, l'étape en cours,
&& la progression et le chronomètre, puis Annuler (Fermer en fin de compilation),
&& Sauver et Compiler.


fonction CIBLES_GEN()
retourner {{id = "linux-x64", libelle = "Linux x64"}, {id = "linux-arm64", libelle = "Linux arm64"}, ;
           {id = "macos-x64", libelle = "macOS x64"}, {id = "macos-arm64", libelle = "macOS Mx"}, ;
           {id = "windows-x64", libelle = "Windows x64"}, {id = "windows-arm64", libelle = "Windows arm64"}}

fonction TYPES_GEN()
  && bibliotheque-lexis : fichier lib/<nom>.lxb, chargé par paquet("nom") ;
  && bibliotheque : bibliothèque OS (.so / .dylib / .dll, appelée depuis C, Python…)
retourner {"console", "graphique", "service", "bibliotheque-lexis", "bibliotheque"}

fonction FICHIER_INI()
retourner fichier.joindre(dossier, ".wdlexis", "application.ini")

fonction PROJET_INTERFACE()
  && un projet qui utilise le paquet interface est forcément « graphique »
  pour chaque nom dans fichier.liste(dossier, vrai)
    si minuscule(fichier.extension(nom)) = ".prg"
      locale t = fichier.lire(fichier.joindre(dossier, nom))
      si ("paquet(" + car(34) + "interface" + car(34) + ")") $ t ou ("interface." $ t)
        retourner vrai
      finsi
    finsi
  suivant
retourner faux

fonction LIRE_INI()
  locale plat = systeme.plateforme()
  locale defaut = sisinon(plat = "windows", "windows-x64", sisinon(plat = "macosx", "macos-arm64", "linux-x64"))
  locale s = {type = "console", cibles = defaut, distribution = "dossier", bibliotheques = "1", icone = "", cadrage = ""}
  locale p = FICHIER_INI()
  si fichier.existe(p)
    pour chaque l dans fichier.lignes(p)
      locale i = position("=", l)
      si i > 1 et non commencepar(rogner(l), "#")
        s[majuscule(rogner(gauche(l, i - 1)))] = rogner(souschaine(l, i + 1))
      finsi
    suivant
  finsi
  si PROJET_INTERFACE() et s.type <> "bibliotheque-lexis"
    s.type = "graphique"
  finsi
retourner s

procedure GENERER_DIALOGUE
  globale gendlg, genctl
  si gendlg <> nul
    retourner
  finsi
  locale s = LIRE_INI()
  locale ui_force = PROJET_INTERFACE()
  gendlg = ui.fenetre{titre = "Générer l'application - " + fichier.nom(dossier), largeur = 780, hauteur = 760, ;
                      disposition = "bordure", sombre = reglages.sombre, densite = "compacte"}
  gendlg.surfermeture = @GEN_FERMETURE
  genctl = {lance = faux, fin = faux, blanc = vrai}
  && pied : étape, progression et chronomètre (affichés à la compilation), puis boutons
  locale pied = gendlg:ajouter(ui.colonne())
  pied.ancrage = "bas"
  genctl.progres = pied:ajouter(ui.colonne())
  genctl.etape = genctl.progres:ajouter(ui.etiquette("Prêt"))
  locale lp = genctl.progres:ajouter(ui.rangee())
  genctl.jauge = lp:ajouter(ui.jauge())
  genctl.jauge.poids = 1
  genctl.chrono = lp:ajouter(ui.etiquette("⏱ 00:00"))
  genctl.chrono.largeurfixe = 90
  genctl.progres.visible = faux
  locale rb = pied:ajouter(ui.rangee())
  genctl.etat = rb:ajouter(ui.etiquette(""))
  genctl.etat.poids = 1
  genctl.annuler = rb:ajouter(ui.bouton("Annuler", {annuler = vrai}))
  genctl.annuler.surclic = @GEN_FERMER
  genctl.sauver = rb:ajouter(ui.bouton("Sauver"))
  genctl.sauver.infobulle = "Enregistre ces paramètres dans le projet"
  genctl.sauver.surclic = @GEN_SAUVER
  genctl.compiler = rb:ajouter(ui.bouton("Compiler", {defaut = vrai}))
  genctl.compiler.infobulle = "Transpile le projet en C et compile chaque cible avec Zig"
  genctl.compiler.surclic = @GEN_COMPILER
  && pages : Projet (options), Détails (journal, grisée jusqu'à la compilation)
  genctl.onglets = gendlg:ajouter(ui.onglets())
  genctl.onglets.ancrage = "centre"
  locale pp = genctl.onglets:ajouterpage("Projet")
  genctl.corps = pp
  locale pd = genctl.onglets:ajouterpage("Détails", "bordure")
  genctl.journal = pd:ajouter(ui.journal())
  genctl.journal.ancrage = "centre"
  genctl.details = pd
  && page Projet : même ordre que l'atelier natif (type, icône, cibles, distribution)
  pp:ajouter(ui.etiquette("Type d'application :"))
  locale rt = ui.radio("Console", "Graphique", "Service", "Bibliothèque Lexis+", "Bibliothèque OS (.so/.dylib/.dll)")
  rt.horizontal = vrai
  genctl.type = pp:ajouter(rt)
  genctl.type.infobulle = "Bibliothèque Lexis+ : fichier lib/<nom>.lxb, chargé par malib = paquet(" + car(34) + "nom" + ;
                          car(34) + ")" + car(10) + "Bibliothèque OS : .so / .dylib / .dll pour C, Python, C#…"
  genctl.ui_force = ui_force
  pour i = 1 a 5
    si TYPES_GEN()[i] = s.type
      genctl.type.valeur = i
    finsi
  suivant
  genctl.type.surchangement = @GEN_TYPE_CHANGE
  si ui_force
    genctl.type.infobulle = "Le projet utilise le paquet « interface » : application graphique ou bibliothèque Lexis+"
  finsi
  && icône : aperçu de l'image avec son cadrage
  pp:ajouter(ui.etiquette("Icône de l'application :"))
  locale rang = pp:ajouter(ui.rangee())
  rang.espacement = 12
  genctl.cadrage = rang:ajouter(ui.cadrage())
  genctl.cadrage.largeurfixe = 230
  genctl.cadrage.hauteurfixe = 150
  locale ci = rang:ajouter(ui.colonne())
  ci.poids = 1
  genctl.choisir = ci:ajouter(ui.bouton("Choisir une image…"))
  genctl.choisir.etirer = faux
  genctl.choisir.surclic = @GEN_ICONE
  genctl.retirer = ci:ajouter(ui.bouton("Retirer l'icône"))
  genctl.retirer.etirer = faux
  genctl.retirer.surclic = @GEN_RETIRER_ICONE
  genctl.icone = ci:ajouter(ui.etiquette(""))
  && cibles : grille de 3 colonnes (Linux, macOS, Windows), une case par cible
  pp:ajouter(ui.etiquette("Générer un exécutable pour :"))
  locale grille = pp:ajouter(ui.conteneur("grille", 3))
  genctl.cibles = {}
  pour chaque i dans {1, 3, 5, 2, 4, 6}
    locale cc = grille:ajouter(ui.cases(CIBLES_GEN()[i].libelle))
    cc:cocher(1, contient(s.cibles, CIBLES_GEN()[i].id))
    genctl.cibles[i] = cc
  suivant
  pp:ajouter(ui.etiquette("Distribution :"))
  genctl.distribution = pp:ajouter(ui.radio("Fichiers dans un dossier", ;
                                            "Archive (zip ou tgz selon l'environnement) dans un dossier"))
  genctl.distribution.valeur = sisinon(s.distribution = "archive", 2, 1)
  genctl.bibliotheques = pp:ajouter(ui.cases("Intégrer les bibliothèques requises"))
  genctl.bibliotheques:cocher(1, s.bibliotheques = "1" ou s.bibliotheques = "oui" ou s.bibliotheques = "vrai")
  genctl.bibliotheques.infobulle = "Dossier linOS, macOS ou winOS (selon la cible), bibliothèques à côté de wdlexis+ et dossier ttf"
  locale info = pp:ajouter(ui.etiquette("Fichier principal : " + FICHIER_PRINCIPAL() + car(10) + ;
                                        "Destination : " + fichier.joindre(dossier, "distribution")))
  info.couleur = "#8A8F98"
  genctl.cheminicone = ""
  genctl.taille = nul
  && icône enregistrée (chemin relatif au projet ou absolu) et son cadrage
  si s.icone <> ""
    locale iconeabs = fichier.joindre(dossier, s.icone)      && relatif au projet…
    si non fichier.estfichier(iconeabs)
      iconeabs = s.icone                                    && … ou absolu
    finsi
    si fichier.estfichier(iconeabs)
      GEN_CHARGER_ICONE(iconeabs, s.cadrage)
    finsi
  finsi
  GEN_ETAT_ICONE()
  genctl.details.actif = faux
retourner

fonction GEN_CHOIX()
  locale c = {}
  pour i = 1 a 6
    si genctl.cibles[i]:coche(1)
      inserer(c, CIBLES_GEN()[i].id)
    finsi
  suivant
  locale t = TYPES_GEN()[max(1, nombre(genctl.type.valeur) ou 1)]
  locale r = {type = t, cibles = joindre(c, ","), archive = nombre(genctl.distribution.valeur) = 2}
  r.bibliotheques = genctl.bibliotheques:coche(1)
  r.icone = genctl.cheminicone
  r.cadrage = sisinon(r.icone <> "", genctl.cadrage.valeur, "")     && « gauche,haut,cote »
retourner r

procedure GEN_ICONE
  locale dossierdepart = sisinon(genctl.cheminicone <> "", fichier.dossier(genctl.cheminicone), dossier)
  locale p = ui.ouvrirfichier{titre = "Image de l'icône", dossier = dossierdepart, ;
                              filtre = "Images|*.png;*.jpg;*.jpeg;*.gif"}      && formats lus par ui.cadrage
  si p <> nul et gendlg <> nul
    si GEN_CHARGER_ICONE(p, nul)
      genctl.etat.libelle = ""
    finsi
    GEN_ETAT_ICONE()
  finsi
retourner

fonction GEN_CHARGER_ICONE(p, cadrage)
  && image dans l'aperçu ; sans cadrage enregistré : le plus grand carré centré
  locale t = genctl.cadrage:charger(p, sisinon(cadrage = "", nul, cadrage))
  si t = nul
    genctl.etat.libelle = "Image illisible : " + fichier.nom(p)
    retourner faux
  finsi
  genctl.cheminicone = p
  genctl.taille = t
retourner vrai

procedure GEN_RETIRER_ICONE
  genctl.cadrage:vider()
  genctl.cheminicone = ""
  genctl.taille = nul
  GEN_ETAT_ICONE()
retourner

procedure GEN_TYPE_CHANGE
  && paquet interface : seuls Graphique et Bibliothèque Lexis+ sont possibles
  locale t = TYPES_GEN()[max(1, nombre(genctl.type.valeur) ou 1)]
  si genctl.ui_force et t <> "graphique" et t <> "bibliotheque-lexis"
    genctl.type.valeur = 2
    genctl.etat.libelle = "Le projet utilise le paquet « interface » : application graphique ou bibliothèque Lexis+."
  finsi
  GEN_ETAT_ICONE()
retourner

procedure GEN_ETAT_ICONE
  && l'icône n'a de sens que pour une application graphique ; une bibliothèque Lexis+
  && (un fichier .lxb pour tous les systèmes) n'a ni cible, ni distribution, ni bibliothèques
  locale lexis = TYPES_GEN()[max(1, nombre(genctl.type.valeur) ou 1)] = "bibliotheque-lexis"
  pour i = 1 a 6
    genctl.cibles[i].actif = non lexis
  suivant
  genctl.distribution.actif = non lexis
  genctl.bibliotheques.actif = non lexis
  locale graphique = TYPES_GEN()[max(1, nombre(genctl.type.valeur) ou 1)] = "graphique"
  locale image = genctl.cheminicone <> ""
  genctl.cadrage.actif = graphique
  genctl.choisir.actif = graphique
  genctl.retirer.actif = graphique et image
  faire cas
  cas image
    genctl.icone.libelle = fichier.nom(genctl.cheminicone) + car(10) + ;
                           chaine(genctl.taille.largeur) + " x " + chaine(genctl.taille.hauteur) + " px" + car(10) + ;
                           "Glissez le cadre pour choisir la partie" + car(10) + "retenue ; molette ou coin : taille."
  cas graphique
    genctl.icone.libelle = "Aucune icône : celle du système" + car(10) + "sera utilisée."
  autrement
    genctl.icone.libelle = "Icône : applications graphiques" + car(10) + "uniquement."
  fincas
retourner

procedure GEN_SAUVER
  si genctl.lance
    retourner
  finsi
  locale c = GEN_CHOIX()
  && image dans le projet : chemin relatif (comme l'atelier natif)
  si c.icone <> "" et (commencepar(c.icone, dossier + "/") ou commencepar(c.icone, dossier + car(92)))
    c.icone = remplacertexte(souschaine(c.icone, #dossier + 2), car(92), "/")
  finsi
  locale l = {"# wdlexis+ : paramètres de génération de l'application", "type=" + c.type, ;
              "cibles=" + c.cibles, "distribution=" + sisinon(c.archive, "archive", "dossier"), ;
              "bibliotheques=" + sisinon(c.bibliotheques, "1", "0"), "icone=" + c.icone, "cadrage=" + c.cadrage}
  fichier.creerdossier(fichier.joindre(dossier, ".wdlexis"))
  fichier.ecrire(FICHIER_INI(), joindre(l, car(10)) + car(10))
  genctl.etat.libelle = "Paramètres enregistrés dans .wdlexis/application.ini"
retourner

procedure GEN_COMPILER
  locale c = GEN_CHOIX()
  si c.cibles = "" et c.type <> "bibliotheque-lexis"
    genctl.etat.libelle = "Choisissez au moins une cible."
    retourner
  finsi
  locale outil = lexis.outil("wdlexisgen")
  si outil = nul
    genctl.etat.libelle = "Outil wdlexisgen introuvable à côté du runtime."
    retourner
  finsi
  locale q = car(34)
  locale cmd = q + outil + q + " " + q + dossier + q + " --type=" + c.type + " --cibles=" + c.cibles + ;
               " --principal=" + q + FICHIER_PRINCIPAL() + q
  si c.archive
    cmd = cmd + " --archive"
  finsi
  si non c.bibliotheques
    cmd = cmd + " --sans-bibliotheques"
  finsi
  si c.icone <> "" et c.type = "graphique"
    cmd = cmd + " --icone=" + q + c.icone + q + " --cadrage=" + c.cadrage
  finsi
  && options grisées, page Détails active et affichée, progression visible
  genctl.lance = vrai
  genctl.corps.actif = faux
  genctl.sauver.actif = faux
  genctl.compiler.actif = faux
  genctl.details.actif = vrai
  genctl.progres.visible = vrai
  genctl.etat.libelle = ""
  genctl.onglets.valeur = 2
  genctl.etape.libelle = "Préparation…"
  genctl.jauge.valeur = 0
  genctl.journal:vider()
  genctl.journal:ajouter("$ " + cmd, "commande")
  genctl.blanc = faux
  genctl.debut = systeme.horloge()
  genctl.minuterie = ui.minuterie(250, @GEN_CHRONO)
  genctl.processus = systeme.lancer(cmd + " --journal", @GEN_LIGNE, @GEN_FIN)
retourner

fonction GEN_DUREE()
  locale s = plancher(systeme.horloge() - genctl.debut)
  locale m = plancher(s / 60)
  s = s - m * 60
retourner sisinon(m < 10, "0", "") + chaine(m) + ":" + sisinon(s < 10, "0", "") + chaine(s)

procedure GEN_CHRONO(ev)
  si gendlg <> nul et non genctl.fin
    genctl.chrono.libelle = "⏱ " + GEN_DUREE()
  finsi
retourner

procedure GEN_BLANC
  si non genctl.blanc
    genctl.journal:ajouter("")
    genctl.blanc = vrai
  finsi
retourner

procedure GEN_LIGNE(ev)
  && lignes de wdlexisgen --journal : « J<tab>genre<tab>texte », « P<tab>fraction<tab>libellé »
  si gendlg = nul
    retourner
  finsi
  locale l = ev.ligne
  locale t = car(9)
  si commencepar(l, "P" + t)
    locale r = souschaine(l, 3)
    locale i = position(t, r)
    si i > 0
      genctl.jauge.valeur = arrondi(nombre(gauche(r, i - 1)) * 100)
      locale lib = souschaine(r, i + 1)
      si lib <> "" et lib <> genctl.dernieretape
        genctl.dernieretape = lib
        genctl.etape.libelle = lib
      finsi
    finsi
    retourner
  finsi
  si non commencepar(l, "J" + t)
    genctl.journal:ajouter(l)              && sortie inattendue : telle quelle
    genctl.blanc = faux
    retourner
  finsi
  locale r = souschaine(l, 3)
  locale i = position(t, r)
  locale genre = gauche(r, i - 1)
  locale texte = souschaine(r, i + 1)
  faire cas
  cas genre = "suite"
    genctl.journal:ajouter(texte, genctl.genre)
  cas genre = "etape" ou genre = "ok"
    GEN_BLANC()
    genctl.journal:ajouter(texte, genre)
    genctl.journal:ajouter("")
    genctl.blanc = vrai
  cas genre = "final"
    GEN_BLANC()
    genctl.journal:ajouter(texte, "ok")
    genctl.blanc = faux
    genctl.etape.libelle = texte
    genctl.etape.couleur = "#3FB950"
  cas genre = "commande"
    genctl.journal:ajouter("$ " + texte, "commande")
    genctl.blanc = faux
  autrement
    genctl.journal:ajouter(texte, genre)
    genctl.blanc = faux
    si genre = "erreur" et (commencepar(texte, "Génération interrompue") ou commencepar(texte, "Génération arrêtée"))
      genctl.etape.libelle = texte
      genctl.etape.couleur = "#F85149"
    finsi
  fincas
  si genre <> "suite"
    genctl.genre = genre
  finsi
retourner

procedure GEN_FIN(ev)
  && fin de wdlexisgen : bouton Annuler -> Fermer, arbre du projet à jour
  genctl.fin = vrai
  genctl.lance = faux
  si genctl.minuterie <> nul
    genctl.minuterie:arreter()
  finsi
  si gendlg <> nul
    genctl.chrono.libelle = "⏱ " + GEN_DUREE()
    si ev.code = 0
      genctl.jauge.valeur = 100
    sinon
      si ev.arrete ou genctl.interrompu
        genctl.etape.libelle = "Génération interrompue."
      sinon
        si genctl.etape.libelle = "Préparation…" ou non commencepar(genctl.etape.libelle, "Génération")
          genctl.etape.libelle = "Échec de la génération (code " + chaine(ev.code) + ")."
        finsi
      finsi
      genctl.etape.couleur = "#F85149"
    finsi
    genctl.annuler.libelle = "Fermer"
    si genctl.fermerapres
      GEN_FERMER()
    finsi
  finsi
  ARBRE_PROJET()
retourner

procedure GEN_FERMER
  globale gendlg
  si genctl <> nul et genctl.lance
    && compilation en cours : on l'interrompt, la boîte se ferme à la fin
    genctl.interrompu = vrai
    genctl.fermerapres = vrai
    genctl.etape.libelle = "Interruption…"
    genctl.processus:ecrire("annuler")
    retourner
  finsi
  si gendlg <> nul
    gendlg:fermer()
  finsi
  gendlg = nul
retourner

procedure GEN_FERMETURE(ev)
  globale gendlg
  si genctl <> nul et genctl.lance
    genctl.interrompu = vrai
    genctl.processus:ecrire("annuler")       && croix : la compilation est interrompue
  finsi
  gendlg = nul
retourner
