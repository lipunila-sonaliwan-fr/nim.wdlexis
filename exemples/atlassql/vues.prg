&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Atlas SQL : vues centrales.
&&   Tableau de bord, Cartographie (module 2), Dépendances (3), Dictionnaire (4),
&&   Types métier (5), Flux (12), Duplications (7), SQL dynamique (8),
&&   Performances (10), Patrimoine (16), Diagnostics.
&& (Code SQL, Refactoring : editeur.prg ; Interception : interception.prg ;
&&  Assistant : assistant.prg)

fonction TITRES_VUES()
  && libellés courts des onglets (les noms longs restent dans le menu Affichage)
retourner {"⌂ Accueil", "Carte", "Dépendances", "Dictionnaire", "Types", "Code", "Flux", ;
           "Doublons", "Dynamique", "Perfs", "Patrimoine", "Refacto", "Captures", "Assistant", "Constats"}

fonction NOMS_VUES()
retourner {"Tableau de bord", "Cartographie", "Dépendances", "Dictionnaire", "Types métier", "Code SQL", "Flux", ;
           "Duplications", "SQL dynamique", "Performances", "Patrimoine", "Refactoring", "Interception", "Assistant", ;
           "Diagnostics"}

procedure CONSTRUIRE_VUES(o)
  globale pages
  pages = {}
  locale titres = TITRES_VUES()
  locale noms = NOMS_VUES()
  pour i = 1 a #noms
    pages[noms[i]] = o:ajouterpage(titres[i], "bordure")
  suivant
  CONSTRUIRE_TABLEAU(pages["Tableau de bord"])
  CONSTRUIRE_CARTO(pages["Cartographie"])
  CONSTRUIRE_DEPENDANCES(pages["Dépendances"])
  CONSTRUIRE_DICO(pages["Dictionnaire"])
  CONSTRUIRE_TYPES_VUE(pages["Types métier"])
  CONSTRUIRE_EDITEUR(pages["Code SQL"])
  CONSTRUIRE_FLUX(pages["Flux"])
  CONSTRUIRE_DUP(pages["Duplications"])
  CONSTRUIRE_DYN(pages["SQL dynamique"])
  CONSTRUIRE_PERF(pages["Performances"])
  CONSTRUIRE_PATRIMOINE(pages["Patrimoine"])
  CONSTRUIRE_REFACTORING(pages["Refactoring"])
  CONSTRUIRE_INTERCEPTION(pages["Interception"])
  CONSTRUIRE_ASSISTANT(pages["Assistant"])
  CONSTRUIRE_DIAG(pages["Diagnostics"])
retourner

fonction INDEX_VUE(nom)
  locale l = NOMS_VUES()
  pour i = 1 a #l
    si l[i] = nom
      retourner i
    finsi
  suivant
retourner 1

procedure VOIR_VUE(nom)
  vues.valeur = INDEX_VUE(nom)
  VUE_ACTIVEE(INDEX_VUE(nom))
retourner

procedure VUE_CHANGEE(ev)
  VUE_ACTIVEE(vues.valeur)
retourner

procedure VUE_ACTIVEE(i)
  globale vueactive
  vueactive = nombre(i)
  locale nom = NOMS_VUES()[vueactive]
  faire cas
  cas nom = "Dépendances"
    REMPLIR_DEPENDANCES()
  cas nom = "Cartographie" et carto.niveau = nul
    CARTO_GLOBALE()
  cas nom = "Code SQL"
    && l'éditeur suit l'objet courant ; sans objet, un script vierge plutôt qu'un éditeur vide
    si courant <> nul et courant.id <> edi.dernier et courant.definition <> nul
      OUVRIR_CODE(courant.id)
    sinonsi sisinon(edi.ouverts = nul, 0, edi.ouverts) = 0
      NOUVEAU_SCRIPT("Script 1.sql", "-- Script libre : tapez du T-SQL, l'analyse est immédiate (synoptique, arbre, constats)." + car(10) + car(10))
    finsi
  fincas
retourner

procedure RAFRAICHIR_VUES
  REMPLIR_TABLEAU()
  CARTO_GLOBALE()
  REMPLIR_DICO()
  REMPLIR_TYPES()
  REMPLIR_FLUX()
  REMPLIR_DUP()
  REMPLIR_DYN()
  REMPLIR_PERF()
  REMPLIR_PATRIMOINE()
  REMPLIR_DIAG()
  REMPLIR_CAPTURES()
  NOMS_COMPLETION()
retourner

procedure RAFRAICHIR_VUE_OBJET(origine)
  && vues qui suivent l'objet courant
  locale nom = NOMS_VUES()[vueactive]
  && la carte suit l'objet courant : dans son onglet, ou dans sa fenêtre (second écran) ;
  && un objet choisi sur la carte elle-même ne la recentre pas
  si (nom = "Cartographie" ou carto.fen <> nul) et carto.suivre et origine <> "carto"
    CARTO_OBJET(courant.id)
  finsi
  si nom = "Dépendances"
    REMPLIR_DEPENDANCES()
  finsi
  && Code SQL : le code n'est ouvert qu'à la demande (double-clic, bouton Code)
retourner

fonction GRILLE(parent, colonnes)
  && colonnes : {{nom, titre, largeur[, genre]}…}
  locale g = parent:ajouter(ui.grille())
  pour chaque c dans colonnes
    g:ajoutercolonne{nom = c[1], titre = c[2], largeur = c[3], genre = sisinon(#c >= 4, c[4], "texte")}
  suivant
retourner g

procedure FORMATS_NIVEAU(g, col)
  g:ajouterformat(col, "=", "⬤ critique", {texte = "#FCA5A5", ligneentiere = vrai})
  g:ajouterformat(col, "=", "▲ important", {texte = "#FDBA74"})
  g:ajouterformat(col, "=", "◇ opportunité", {texte = "#FDE68A"})
retourner

fonction NIVEAU_TEXTE(n)
  faire cas
  cas n = "critique"
    retourner "⬤ critique"
  cas n = "important"
    retourner "▲ important"
  cas n = "opportunite"
    retourner "◇ opportunité"
  fincas
retourner "○ " + chaine(n)

&&
&& Tableau de bord
&&

procedure CONSTRUIRE_TABLEAU(page)
  globale tab
  tab = {}
  locale haut = page:ajouter(ui.rangee())
  haut.ancrage = "haut"
  haut.marge = 2
  tab.cartes = {}
  pour chaque c dans {{"objets", "Objets", "#60A5FA"}, {"serveurs", "Serveurs · bases", "#22D3EE"}, ;
                      {"code", "Modules", "#A78BFA"}, {"relations", "Relations", "#2DD4BF"}, ;
                      {"interserveur", "Inter-serveurs", "#FB923C"}, {"rgpd", "Tables RGPD", "#F472B6"}, ;
                      {"critiques", "Critiques", "#F87171"}, {"dette", "Dette", "#FACC15"}, ;
                      {"duplication", "Duplication", "#C084FC"}}
    locale k = haut:ajouter(ui.colonne())
    k.fond = "#1F2937"
    k.rayon = 8
    k.marge = 6
    k.espacement = 0
    k.poids = 1
    locale v = k:ajouter(ui.etiquette("–"))
    v.couleur = c[3]
    locale l = k:ajouter(ui.etiquette(c[2]))
    l.couleur = "#9CA3AF"
    tab.cartes[c[1]] = v
  suivant
  locale centre = page:ajouter(ui.separateur{vertical = faux, position = 0.6})
  centre.ancrage = "centre"
  tab.graphes = centre:ajouter(ui.rangee())
  locale bas_ = centre:ajouter(ui.separateur{vertical = vrai, position = 0.58})
  locale cr = bas_:ajouter(ui.colonne())
  locale lr = cr:ajouter(ui.etiquette("Objets à risque (score : complexité, couplage, dette, criticité)"))
  lr.couleur = "#9CA3AF"
  tab.risques = GRILLE(cr, {{"objet", "Objet", 260}, {"genre", "Genre", 90}, {"score", "Score", 60, "nombre"}, ;
                            {"classe", "Classement", 260}, {"dette", "Dette (min)", 80, "nombre"}})
  tab.risques.poids = 1
  tab.risques.surdoubleclic = @TAB_RISQUE
  tab.synthese = bas_:ajouter(ui.markdown(""))
retourner

procedure CARTE(cle, valeur)
  tab.cartes[cle].libelle = chaine(valeur)
retourner

procedure REMPLIR_TABLEAU
  locale n = RV(nul, "select count(*) from objets", nul)
  CARTE("objets", NB(n))
  CARTE("serveurs", RV(nul, "select count(distinct serveur) from objets", nul) + " · " + ;
        RV(nul, "select count(distinct serveur || base) from objets where genre = 'TABLE'", nul))
  CARTE("code", NB(RV(nul, "select count(*) from metriques where lignes_code > 0", nul)))
  CARTE("relations", NB(RV(nul, "select count(*) from dependances", nul)))
  CARTE("interserveur", NB(RV(nul, "select count(*) from dependances where interserveur", nul)))
  CARTE("rgpd", NB(RV(nul, "select count(*) from dico_tables where rgpd", nul)))
  CARTE("critiques", NB(RV(nul, "select count(*) from diagnostics where niveau = 'critique'", nul)))
  locale dette = RV(nul, "select valeur from meta where cle = 'dette_h'", nul)
  CARTE("dette", sisinon(dette = nul, "–", dette + " h"))
  locale dup = RV(nul, "select valeur from meta where cle = 'dup_pct'", nul)
  CARTE("duplication", sisinon(dup = nul, "–", dup + " %"))
  && graphes (recréés : les graphes n'ont pas de « vider »)
  si tab.g1 <> nul
    tab.g1:detruire()
    tab.g2:detruire()
    tab.g3:detruire()
  finsi
  tab.g1 = tab.graphes:ajouter(ui.graphe("secteurs", "Objets par genre"))
  tab.g1.poids = 1
  locale i = 0
  pour chaque r dans RQ(nul, "select genre, count(*) as n from objets where genre in ('TABLE', 'VUE', 'PROCEDURE', 'FONCTION', " + ;
                             "'DECLENCHEUR', 'SYNONYME', 'JOB', 'INDEX') group by genre order by n desc", nul)
    i += 1
    tab.g1:ajouterdonnee(1, i, r.n)
    tab.g1:libellecategorie(i, LIBELLE_GENRE(r.genre))
  suivant
  tab.g2 = tab.graphes:ajouter(ui.graphe("colonnes", "Constats par module"))
  tab.g2.poids = 1
  i = 0
  locale niveaux = {"critique", "important", "opportunite"}
  pour s = 1 a 3
    tab.g2:libelleserie(s, NIVEAU_TEXTE(niveaux[s]))
  suivant
  pour chaque r dans RQ(nul, "select module, sum(case when niveau = 'critique' then 1 else 0 end) as c, " + ;
                             "sum(case when niveau = 'important' then 1 else 0 end) as i, " + ;
                             "sum(case when niveau = 'opportunite' then 1 else 0 end) as o from diagnostics group by module order by module", nul)
    i += 1
    tab.g2:libellecategorie(i, r.module)
    tab.g2:ajouterdonnee(1, i, r.c)
    tab.g2:ajouterdonnee(2, i, r.i)
    tab.g2:ajouterdonnee(3, i, r.o)
  suivant
  tab.g3 = tab.graphes:ajouter(ui.mosaique())
  tab.g3.poids = 1
  tab.g3.infobulle = "Volume des bases (Mo)"
  pour chaque r dans RQ(nul, "select serveur || ' › ' || base as b, round(sum(coalesce(taille_ko, 0)) / 1024)::bigint as mo from objets " + ;
                             "where genre = 'TABLE' group by 1 order by 2 desc", nul)
    tab.g3:ajouter(r.b + " · " + NB(r.mo) + " Mo", max(1, r.mo))
  suivant
  && objets à risque
  tab.risques:vider()
  tab.risque_ids = {}
  pour chaque r dans RQ(nul, "select o.id, o.sch || '.' || o.nom as nom, o.genre, round(m.score) as score, m.classe, round(m.dette_min) as dette " + ;
                             "from metriques m join objets o on o.id = m.objet_id where m.score is not null order by m.score desc limit 25", nul)
    tab.risques:ajouterligne(r.nom, LIBELLE_GENRE(r.genre), r.score, r.classe, r.dette)
    inserer(tab.risque_ids, r.id)
  suivant
  tab.synthese.valeur = SYNTHESE()
retourner

procedure TAB_RISQUE(ev)
  locale i = tab.risques:selection()
  si i <> nul et i >= 1 et i <= #tab.risque_ids
    ALLER_OBJET(tab.risque_ids[i], "tableau")
  finsi
retourner

fonction SYNTHESE()
  locale md = {"### Synthèse", ""}
  si RV(nul, "select count(*) from objets", nul) = 0
    inserer(md, "Aucune analyse : ajoutez une source (+ Source) puis lancez l'analyse (▶ Analyser, F5).")
    retourner joindre(md, car(10))
  finsi
  pour chaque r dans RQ(nul, "select serveur, count(distinct base) as b, count(*) as n from objets group by serveur order by serveur", nul)
    inserer(md, "- 🖥 **" + r.serveur + "** : " + r.b + " base(s), " + r.n + " objets")
  suivant
  inserer(md, "")
  locale x = RQ(nul, "select (select count(*) from dependances where interbase) as ib, (select count(*) from dependances where interserveur) as isv, " + ;
                     "(select count(*) from sql_dynamique) as dyn, (select count(*) from dependances where vers_id is null) as nr, " + ;
                     "(select count(*) from metriques where classe like '%Inutilisé%') as inu, " + ;
                     "(select count(*) from metriques where classe like '%Obsolète%') as obs", nul)[1]
  inserer(md, "- **" + x.ib + "** dépendances inter-bases, **" + x.isv + "** inter-serveurs (serveurs liés, OPENQUERY, synonymes)")
  inserer(md, "- **" + x.dyn + "** SQL dynamiques reconstitués, **" + x.nr + "** références introuvables")
  inserer(md, "- **" + x.inu + "** objets inutilisés, **" + x.obs + "** obsolètes")
  inserer(md, "")
  inserer(md, "**À traiter en priorité**")
  pour chaque d dans RQ(nul, "select o.sch || '.' || o.nom as nom, d.message from diagnostics d left join objets o on o.id = d.objet_id " + ;
                             "where d.niveau = 'critique' order by d.module limit 8", nul)
    inserer(md, "- ⬤ " + sisinon(d.nom = nul, "", "**" + d.nom + "** — ") + MDCELL(d.message))
  suivant
retourner joindre(md, car(10))

&&
&& Cartographie (module 2) : globale, serveur, base, schéma, objet
&&

procedure CONSTRUIRE_CARTO(page)
  globale carto
  carto = {niveau = nul, suivre = vrai, cible = nul, ids = {}, cle = "", titres = {}, trouve = 0, trouves = {}, ;
           fen = nul, page = page, isole = faux}
  && tout le contenu de la carte vit dans « contenu » : il peut partir dans sa propre fenêtre
  && (second écran) puis revenir ; la page affiche alors un rappel
  carto.attente = page:ajouter(ui.colonne())
  carto.attente.ancrage = "centre"
  carto.attente.marge = 30
  carto.attente.visible = faux
  locale la = carto.attente:ajouter(ui.etiquette("La cartographie est affichée dans sa propre fenêtre."))
  la.couleur = "#9CA3AF"
  OUTIL(carto.attente, "⧈ Ramener la carte ici", @CARTO_FENETRE, "Remettre la cartographie dans la fenêtre principale")
  carto.contenu = page:ajouter(ui.conteneur("bordure"))
  carto.contenu.ancrage = "centre"
  carto.contenu.marge = 0
  carto.contenu.espacement = 0
  locale haut = carto.contenu:ajouter(ui.rangee())
  haut.marge = 2
  haut.espacement = 2
  haut.ancrage = "haut"
  carto.vue = haut:ajouter(ui.combo("Globale", "Serveur", "Base", "Schéma", "Objet"))
  carto.vue.largeurfixe = 104
  carto.vue:selectionner(1)
  carto.vue.surselection = @CARTO_VUE
  carto.vue.infobulle = "Niveau de la carte (double-clic sur un élément : descendre d'un niveau)"
  && genres d'objets affichés : une case par genre
  carto.opt = {}
  pour chaque lib dans {"Tables", "Vues", "Code"}
    locale cc = haut:ajouter(ui.cases(lib))
    cc:cocher(1, vrai)
    cc.surchangement = @CARTO_REFAIRE
    inserer(carto.opt, cc)
  suivant
  ESPACE_BARRE(haut)
  && voisinage : niveaux et sens (vue objet ; ailleurs avec « Isoler »)
  carto.niv = haut:ajouter(ui.combo("1 niveau", "2 niveaux", "4 niveaux", "Tous niveaux"))
  carto.niv.largeurfixe = 138
  carto.niv:selectionner(1)
  carto.niv.surselection = @CARTO_VOISINAGE
  carto.niv.infobulle = "Profondeur du voisinage : vue objet, ou élément isolé (« Isoler »)"
  carto.sens = haut:ajouter(ui.combo("⇄ Les deux", "← Entrants", "→ Sortants"))
  carto.sens.largeurfixe = 124
  carto.sens:selectionner(1)
  carto.sens.surselection = @CARTO_VOISINAGE
  carto.sens.infobulle = "Entrants : ce qui utilise l'élément (amont) ; sortants : ce qu'il utilise (aval)"
  carto.isoler = haut:ajouter(ui.cases("Isoler"))
  carto.isoler.surchangement = @CARTO_ISOLER
  carto.isoler.infobulle = "N'afficher que le voisinage de l'élément sélectionné (niveaux et sens ci-contre) ; double-clic : isoler un autre élément"
  ESPACE_BARRE(haut)
  carto.cherche = haut:ajouter(ui.saisie{indication = "Trouver sur la carte…"})
  carto.cherche.largeurfixe = 150
  carto.cherche.surchangement = @CARTO_CHERCHE_CHANGE
  carto.cherche.surtouchebas = @CARTO_CHERCHER_TOUCHE
  carto.cherche.infobulle = "Nom (ou partie) d'un élément affiché ; Entrée : suivant"
  ESPACE_BARRE(haut)
  OUTIL(haut, "Disposer", @CARTO_DISPOSER, "Disposition automatique en couches (oublie les positions déplacées à la souris)")
  OUTIL(haut, "Ajuster", @CARTO_AJUSTER, "Tout le graphe dans la vue (touche 0)")
  OUTIL(haut, "−", @CARTO_ZOOM_MOINS, "Zoom arrière (molette, touche -)")
  OUTIL(haut, "+", @CARTO_ZOOM_PLUS, "Zoom avant (molette, touche +)")
  carto.bfen = OUTIL(haut, "⧉ Fenêtre", @CARTO_FENETRE, "Afficher la cartographie dans sa propre fenêtre (second écran) ; la fermer la ramène ici")
  carto.dia = carto.contenu:ajouter(ui.diagramme{modifiable = faux, deplacable = vrai, direction = "droite"})
  carto.dia.ancrage = "centre"
  carto.dia.surselection = @CARTO_CHOIX
  carto.dia.surdoubleclic = @CARTO_DOUBLE
  carto.dia.surchangement = @CARTO_DEPLACE
  && légende et mesures sous la carte
  locale bas = carto.contenu:ajouter(ui.rangee())
  bas.ancrage = "bas"
  bas.marge = 2
  carto.resume = bas:ajouter(ui.etiquette(""))
  carto.resume.poids = 1
  carto.resume.couleur = "#9CA3AF"
retourner

fonction CARTO_OPTION(i)
retourner carto.opt[i]:coche(1)

fonction CARTO_NIVEAUX()
  && profondeur choisie : 1, 2, 4 ou « tous » (borné par le nombre d'objets affichables)
retourner {1, 2, 4, 30}[carto.niv:selection()]

fonction CARTO_NIV_TEXTE()
retourner {"1 niveau", "2 niveaux", "4 niveaux", "tous niveaux"}[carto.niv:selection()]

fonction CARTO_SENS()
retourner {"tous", "entrants", "sortants"}[carto.sens:selection()]

fonction CARTO_MAX()
  && au-delà, la carte se limite aux objets les plus proches (réglage carto_max)
retourner max(200, entier(sisinon(reglages.carto_max = nul, 2500, reglages.carto_max)))

procedure CARTO_AJUSTER(ev)
  carto.dia:ajuster(5)
retourner

procedure CARTO_DISPOSER(ev)
  && oublie les positions mémorisées de cette vue
  si carto.cle <> ""
    RQ(nul, "delete from carto_positions where vue = ?", {carto.cle})
  finsi
  carto.dia:disposer()
  carto.dia:ajuster(5)
  CARTO_STATUT("Disposition automatique : les positions déplacées de cette vue sont oubliées.")
retourner

procedure CARTO_ZOOM_PLUS(ev)
  carto.dia:zoom(1.25)
retourner

procedure CARTO_ZOOM_MOINS(ev)
  carto.dia:zoom(0.8)
retourner

procedure CARTO_STATUT(m)
  STATUT(m)
retourner

procedure CARTO_VUE(ev)
  locale i = carto.vue:selection()
  si i > 1 et courant = nul
    && sans objet courant, seule la vue globale a un sens
    CARTO_STATUT("Sélectionnez d'abord un objet (explorateur, recherche ou clic sur la carte).")
    carto.vue:selectionner(1)
    si carto.niveau = nul ou carto.niveau.genre <> "GLOBAL"
      CARTO_GLOBALE()
    finsi
    retourner
  finsi
  faire cas
  cas i = 1
    CARTO_GLOBALE()
  cas i = 5 et courant <> nul
    CARTO_OBJET(courant.id)
  cas courant <> nul
    locale niveaux = {nul, {genre = "SERVEUR", serveur = courant.serveur}, {genre = "BASE", serveur = courant.serveur, base = courant.base}, ;
                      {genre = "SCHEMA", serveur = courant.serveur, base = courant.base, sch = courant.sch}}
    CARTO_NIVEAU(niveaux[i])
  fincas
retourner

procedure CARTO_REFAIRE(ev)
  si carto.niveau <> nul
    CARTO_NIVEAU(carto.niveau)
  finsi
retourner

procedure CARTO_VOISINAGE(ev)
  && niveaux ou sens changés : la vue objet est recalculée, l'isolement réappliqué
  si carto.niveau <> nul et carto.niveau.genre = "OBJET"
    CARTO_OBJET(carto.niveau.id)
  sinonsi carto.isole
    CARTO_ISOLER_SELECTION()
  finsi
retourner

procedure CARTO_ISOLER(ev)
  carto.isole = carto.isoler:coche(1)
  si carto.isole
    CARTO_ISOLER_SELECTION()
  sinon
    && toute la vue, avec ses positions mémorisées
    CARTO_REFAIRE(nul)
  finsi
retourner

procedure CARTO_ISOLER_SELECTION
  locale sel = carto.dia:selection()
  si sel = nul ou sel.genre <> "noeud" ou sel.id = ""
    CARTO_STATUT("Isoler : sélectionnez un élément de la carte.")
    retourner
  finsi
  locale n = carto.dia:filtrer(sel.id, CARTO_NIVEAUX(), CARTO_SENS())
  carto.dia:disposer()
  carto.dia:ajuster(5)
  carto.dia:selectionner(sel.id)
  carto.resume.libelle = "Isolé : " + CARTO_TITRE(sel.id) + " · " + n + " éléments (" + CARTO_NIV_TEXTE() + ", " + ;
                         {"entrants et sortants", "entrants", "sortants"}[carto.sens:selection()] + ") · double-clic : isoler un autre élément · décochez « Isoler » pour revoir toute la vue"
retourner

fonction CARTO_TITRE(id)
  locale t = carto.titres[id]
retourner sisinon(t = nul, id, t)

procedure CARTO_NIVEAU(nd)
  && nd : {genre = SERVEUR | BASE | SCHEMA | OBJET, …}
  si nd = nul
    CARTO_GLOBALE()
    retourner
  finsi
  && la carte détachée reste dans sa fenêtre : l'onglet courant ne change pas
  si carto.fen = nul
    vues.valeur = INDEX_VUE("Cartographie")
  finsi
  faire cas
  cas nd.genre = "SERVEUR"
    CARTO_SERVEUR(nd.serveur)
  cas nd.genre = "BASE"
    CARTO_BASE(nd.serveur, nd.base)
  cas nd.genre = "SCHEMA"
    CARTO_SCHEMA(nd.serveur, nd.base, nd.sch)
  cas nd.genre = "OBJET"
    CARTO_OBJET(nd.id)
  cas nd.genre = "GLOBAL"
    CARTO_GLOBALE()
  fincas
retourner

procedure RECENTRER(ev)
  si courant <> nul
    si carto.fen = nul
      vues.valeur = INDEX_VUE("Cartographie")
    finsi
    CARTO_OBJET(courant.id)
  finsi
retourner

&& Construction d'une vue : CARTO_DEBUT vide la carte (sans dessin intermédiaire),
&& CARTO_FIN dispose, rétablit les positions déplacées à la main et cadre.

procedure CARTO_DEBUT(niveau, cle, ivue)
  carto.niveau = niveau
  carto.cle = cle
  carto.vue:selectionner(ivue)
  carto.t0 = systeme.horloge()
  carto.titres = {}
  carto.lotn = {}
  carto.lotl = {}
  carto.trouves = nul
  carto.trouve = 0
  si carto.isole
    carto.isole = faux
    carto.isoler:cocher(1, faux)
  finsi
  carto.dia:suspendre(vrai)
  carto.dia:vider()
retourner

procedure CARTO_NOEUD(d, nd)
  && nœud (ajouté au lot, envoyé d'un coup par CARTO_FIN) + titre pour « Trouver sur la carte »
  inserer(carto.lotn, nd)
  carto.titres[nd.id] = nd.titre
retourner

procedure CARTO_LIEN(l)
  inserer(carto.lotl, l)
retourner

fonction CARTO_FIN(direction, marge)
  && renvoie le nombre de positions rétablies
  locale d = carto.dia
  && tout le graphe en deux appels : les milliers de nœuds et de liens passent d'un bloc
  && graphe de taille moyenne : zoom lisible (au moins 35 %), cadré sur son début s'il déborde ;
  && très grand graphe : tout dans la vue (vue d'ensemble), puis molette ou « Trouver »
  si #carto.lotn <= 200
    marge = max(marge, 35)
  finsi
  d:noeuds(carto.lotn)
  d:liens(carto.lotl)
  carto.lotn = {}
  carto.lotl = {}
  d:disposer(direction)
  locale n = 0
  pour chaque p dans RQ(nul, "select noeud, x, y from carto_positions where vue = ?", {carto.cle})
    d:position(p.noeud, p.x, p.y)
    n += 1
  suivant
  d:suspendre(faux)
  d:ajuster(marge)
retourner n

fonction CARTO_MESURE(nnoeuds, nliens, nposes)
  locale ms = entier((systeme.horloge() - carto.t0) * 1000)
retourner NB(nnoeuds) + " éléments · " + NB(nliens) + " liens · " + ms + " ms" + ;
          sisinon(nposes > 0, " · " + nposes + sisinon(nposes > 1, " positions retrouvées", " position retrouvée") + " (Disposer : oublier)", "")

procedure CARTO_DEPLACE(ev)
  && un nœud déplacé à la souris : sa position est mémorisée pour cette vue
  si ev.texte <> "deplace" ou carto.cle = "" ou carto.isole
    retourner
  finsi
  locale a = carto.dia:action()
  si a = nul ou a.id = "" ou a.x = nul
    retourner
  finsi
  RQ(nul, "delete from carto_positions where vue = ? and noeud = ?", {carto.cle, a.id})
  RQ(nul, "insert into carto_positions values (?, ?, ?, ?)", {carto.cle, a.id, a.x, a.y})
retourner

procedure CARTO_GLOBALE
  CARTO_DEBUT({genre = "GLOBAL"}, "G", 1)
  locale d = carto.dia
  locale srvs = RQ(nul, "select serveur, base, count(*) as n, sum(case when genre = 'TABLE' then 1 else 0 end) as t, " + ;
                        "sum(case when genre in ('PROCEDURE', 'FONCTION', 'VUE', 'DECLENCHEUR') then 1 else 0 end) as c " + ;
                        "from objets where base <> '' and genre <> 'JOB' group by serveur, base order by serveur, base", nul)
  locale parsrv = {}
  pour chaque r dans srvs
    si parsrv[r.serveur] = nul
      parsrv[r.serveur] = {}
    finsi
    inserer(parsrv[r.serveur], {texte = "🗄 " + r.base, detail = NB(r.t) + " tables · " + NB(r.c) + " modules"})
  suivant
  locale jobs = {}
  pour chaque r dans RQ(nul, "select serveur, count(*) as n from objets where genre = 'JOB' group by serveur", nul)
    jobs[r.serveur] = r.n
  suivant
  locale nn = 0
  pour chaque k, lignes dans parsrv
    locale nj = sisinon(jobs[k] = nul, 0, jobs[k])
    CARTO_NOEUD(d, {id = "S:" + k, titre = "🖥 " + k, soustitre = sisinon(nj > 0, nj + " jobs SQL Agent", "serveur"), lignes = lignes, ;
                    couleur = "#0EA5E9"})
    nn += 1
  suivant
  && serveurs connus seulement par un serveur lié
  pour chaque r dans RQ(nul, "select distinct cible from objets where genre = 'SERVEUR_LIE' and cible not in (select serveur from objets)", nul)
    CARTO_NOEUD(d, {id = "S:" + r.cible, titre = "🖥 " + r.cible, soustitre = "non analysé", lignes = {}, couleur = "#6B7280"})
    nn += 1
  suivant
  && liens inter-serveurs
  locale nl = 0
  pour chaque r dans RQ(nul, "select a.serveur as s1, coalesce(b.serveur, split_part(d.vers_nom, '.', 1)) as s2, count(*) as n, " + ;
                             "string_agg(distinct d.nature, ', ') as natures from dependances d join objets a on a.id = d.de_id " + ;
                             "left join objets b on b.id = d.vers_id where d.interserveur group by all", nul)
    si r.s1 <> r.s2
      nl += 1
      CARTO_LIEN({de = "S:" + r.s1, a = "S:" + r.s2, libelle = NB(r.n) + " · " + COURT(r.natures, 26), couleur = "#F97316", epaisseur = min(6, 1 + r.n / 2), fleche = vrai})
    finsi
  suivant
  pour chaque r dans RQ(nul, "select serveur, nom, cible from objets where genre = 'SERVEUR_LIE'", nul)
    nl += 1
    CARTO_LIEN({id = "LS:" + r.serveur + ">" + r.nom, de = "S:" + r.serveur, a = "S:" + r.cible, libelle = "⇄ " + r.nom, pointille = vrai, couleur = "#94A3B8", fleche = vrai})
  suivant
  locale np = CARTO_FIN("droite", 40)
  carto.resume.libelle = "Vue globale · liens inter-serveurs en orange, serveurs liés en pointillé · double-clic : descendre · " + CARTO_MESURE(nn, nl, np)
retourner

procedure CARTO_SERVEUR(serveur)
  CARTO_DEBUT({genre = "SERVEUR", serveur = serveur}, "S|" + serveur, 2)
  locale d = carto.dia
  locale parbase = {}
  pour chaque r dans RQ(nul, "select base, sch, count(*) as n from objets where serveur = ? and base <> '' and genre in " + ;
                             "('TABLE', 'VUE', 'PROCEDURE', 'FONCTION', 'DECLENCHEUR', 'SYNONYME') group by base, sch order by base, sch", {serveur})
    locale id = "B:" + serveur + "|" + r.base
    si parbase[id] = nul
      parbase[id] = {}
    finsi
    inserer(parbase[id], {texte = r.sch, detail = NB(r.n) + " objets"})
  suivant
  locale nn = 0
  pour chaque k, lignes dans parbase
    && au-delà de 12 schémas, le détail reste dans la fiche (clic) : nœuds compacts
    locale l = lignes
    si #l > 12
      l = {}
      pour i = 1 a 11
        inserer(l, lignes[i])
      suivant
      inserer(l, {texte = "… " + (#lignes - 11) + " autres schémas", detail = ""})
    finsi
    CARTO_NOEUD(d, {id = k, titre = "🗄 " + decouper(k, "|")[2], soustitre = serveur, lignes = l, couleur = "#2563EB"})
    nn += 1
  suivant
  && dépendances entre bases (et vers d'autres serveurs)
  locale nl = 0
  pour chaque r dans RQ(nul, "select a.base as b1, coalesce(b.serveur, '?') as s2, coalesce(b.base, split_part(d.vers_nom, '.', 2)) as b2, count(*) as n, " + ;
                             "string_agg(distinct d.nature, ', ') as natures from dependances d join objets a on a.id = d.de_id " + ;
                             "left join objets b on b.id = d.vers_id where a.serveur = ? and (d.interbase or d.interserveur) group by all", {serveur})
    locale dst = "B:" + r.s2 + "|" + r.b2
    si r.s2 <> serveur et carto.titres[dst] = nul
      CARTO_NOEUD(d, {id = dst, titre = "🗄 " + r.b2, soustitre = "🖥 " + r.s2 + " (autre serveur)", lignes = {}, couleur = "#6B7280"})
      nn += 1
    finsi
    nl += 1
    CARTO_LIEN({de = "B:" + serveur + "|" + r.b1, a = dst, libelle = NB(r.n) + " · " + COURT(r.natures, 26), ;
           couleur = sisinon(r.s2 <> serveur, "#F97316", "#EF4444"), pointille = r.s2 <> serveur, epaisseur = min(6, 1 + r.n / 3), fleche = vrai})
  suivant
  locale np = CARTO_FIN("droite", 30)
  carto.resume.libelle = "Serveur " + serveur + " · liens inter-bases (rouge) et inter-serveurs (orange) · " + CARTO_MESURE(nn, nl, np)
retourner

procedure CARTO_BASE(serveur, base)
  CARTO_DEBUT({genre = "BASE", serveur = serveur, base = base}, "B|" + serveur + "|" + base, 3)
  locale d = carto.dia
  && contenu des schémas (une requête)
  locale contenu = {}
  pour chaque r dans RQ(nul, "select sch, genre, count(*) as n from objets where serveur = ? and base = ? and genre in " + ;
                             "('TABLE', 'VUE', 'PROCEDURE', 'FONCTION', 'DECLENCHEUR', 'SYNONYME', 'SEQUENCE', 'TYPE') group by sch, genre order by sch, genre", ;
                             {serveur, base})
    si contenu[r.sch] = nul
      contenu[r.sch] = {}
    finsi
    inserer(contenu[r.sch], {texte = ICONE_GENRE(r.genre) + " " + LIBELLE_GENRE(r.genre), detail = NB(r.n)})
  suivant
  locale nn = 0
  pour chaque k, l dans contenu
    CARTO_NOEUD(d, {id = "C:" + serveur + "|" + base + "|" + k, titre = k, soustitre = "schéma de " + base, lignes = l, couleur = "#7C3AED"})
    nn += 1
  suivant
  locale nl = 0
  pour chaque r dans RQ(nul, "select a.sch as s1, coalesce(b.serveur, '') as srv2, coalesce(b.base, '') as b2, coalesce(b.sch, split_part(d.vers_nom, '.', 3)) as s2, " + ;
                             "count(*) as n from dependances d join objets a on a.id = d.de_id left join objets b on b.id = d.vers_id " + ;
                             "where a.serveur = ? and a.base = ? and (b.sch is null or b.sch <> a.sch or b.base <> a.base) group by all", {serveur, base})
    locale dst = "C:" + sisinon(r.srv2 = "", serveur, r.srv2) + "|" + sisinon(r.b2 = "", base, r.b2) + "|" + r.s2
    si r.b2 <> "" et (r.b2 <> base ou r.srv2 <> serveur) et carto.titres[dst] = nul
      CARTO_NOEUD(d, {id = dst, titre = r.b2 + "." + r.s2, soustitre = sisinon(r.srv2 <> serveur, "🖥 " + r.srv2, "autre base"), couleur = "#6B7280"})
      nn += 1
    finsi
    nl += 1
    CARTO_LIEN({de = "C:" + serveur + "|" + base + "|" + r.s1, a = dst, libelle = NB(r.n), fleche = vrai, ;
           couleur = sisinon(r.b2 <> base et r.b2 <> "", "#EF4444", "#94A3B8"), pointille = r.b2 <> base et r.b2 <> "", ;
           epaisseur = min(6, 1 + r.n / 20)})
  suivant
  locale np = CARTO_FIN("droite", 30)
  carto.resume.libelle = "Base " + serveur + " › " + base + " : schémas et dépendances · " + CARTO_MESURE(nn, nl, np)
retourner

fonction COULEUR_NATURE(n)
  faire cas
  cas n = "SELECT"
    retourner "#3B82F6"
  cas n = "INSERT" ou n = "MERGE"
    retourner "#22C55E"
  cas n = "UPDATE"
    retourner "#F59E0B"
  cas n = "DELETE"
    retourner "#EF4444"
  cas n = "EXEC" ou n = "APPEL"
    retourner "#A855F7"
  cas n = "FK"
    retourner "#64748B"
  cas n = "OPENQUERY" ou n = "SYNONYME"
    retourner "#F97316"
  fincas
retourner "#94A3B8"

fonction GENRES_CARTO()
  locale g = {}
  si CARTO_OPTION(1)
    inserer(g, "'TABLE'")
  finsi
  si CARTO_OPTION(2)
    inserer(g, "'VUE'")
  finsi
  si CARTO_OPTION(3)
    inserer(g, "'PROCEDURE'")
    inserer(g, "'FONCTION'")
    inserer(g, "'DECLENCHEUR'")
    inserer(g, "'JOB'")
    inserer(g, "'SYNONYME'")
    inserer(g, "'SERVEUR_LIE'")
  finsi
  si #g = 0
    inserer(g, "'TABLE'")
  finsi
retourner "(" + joindre(g, ", ") + ")"

fonction COLONNES_DE(ids)
  && colonnes (12 premières) de toutes les tables et vues affichées, en une requête :
  && {"<id>" = {lignes du nœud}}
  locale r = {}
  si #ids = 0
    retourner r
  finsi
  pour chaque c dans RQ(nul, "select objet_id, nom, type_sql, pk, fk_vers from (select *, row_number() over (partition by objet_id order by ordre) as rn " + ;
                             "from colonnes where objet_id in (select unnest(string_split(?, ',')::integer[]))) where rn <= 12 order by objet_id, rn", ;
                             {joindre(ids, ",")})
    locale k = chaine(c.objet_id)
    si r[k] = nul
      r[k] = {}
    finsi
    inserer(r[k], {texte = c.nom, detail = c.type_sql, marque = sisinon(c.pk, "PK", sisinon(c.fk_vers = nul, "", "FK"))})
  suivant
retourner r

procedure NOEUD_OBJET(d, o, centre, cols)
  && cols : colonnes préchargées (COLONNES_DE), ou nul pour un nœud compact
  locale lignes = {}
  locale meta = ""
  si o.genre = "TABLE" ou o.genre = "VUE"
    si cols <> nul et cols[chaine(o.id)] <> nul
      lignes = cols[chaine(o.id)]
    finsi
    meta = sisinon(o.lignes = nul, "", NB(o.lignes) + " lignes")
  finsi
  CARTO_NOEUD(d, {id = "O:" + o.id, titre = ICONE_GENRE(o.genre) + " " + o.nom, ;
                  soustitre = o.base + "." + o.sch + sisinon(meta = "", "", " · " + meta), lignes = lignes, ;
                  couleur = sisinon(centre, "#F59E0B", COULEUR_GENRE(o.genre)), forme = sisinon(#lignes > 0, "table", "boite"), ;
                  pastille = sisinon(o.classe = nul ou o.classe = "", "", sisinon("Critique" $ o.classe, "◆", "") + sisinon("Sensible" $ o.classe, "🔒", ""))})
retourner

fonction CARTO_OBJETS(d, objs, centre_id)
  && nœuds des objets (colonnes détaillées tant que la carte reste lisible) ; renvoie les ids
  locale ids = {}
  pour chaque o dans objs
    inserer(ids, o.id)
  suivant
  locale cols = nul
  si #objs <= 300
    cols = COLONNES_DE(ids)
  finsi
  pour chaque o dans objs
    NOEUD_OBJET(d, o, o.id = centre_id, cols)
  suivant
retourner ids

procedure LIENS_OBJETS(d, sql_ids, p)
  && liens entre objets affichés ; sql_ids : sous-requête des ids (paramètres p)
  locale l = RQ(nul, "with v as (" + sql_ids + ") select d.de_id, d.vers_id, string_agg(distinct d.nature, ', ') as natures, " + ;
                     "bool_or(d.interbase) as ib, bool_or(d.interserveur) as isv, max(d.frequence) as f from dependances d " + ;
                     "where d.de_id in (select id from v) and d.vers_id in (select id from v) and d.de_id <> d.vers_id group by all", p)
  pour chaque r dans l
    CARTO_LIEN({de = "O:" + r.de_id, a = "O:" + r.vers_id, libelle = COURT(r.natures, 24) + sisinon(r.f = nul, "", " · " + NB(r.f) + "×"), fleche = vrai, ;
           couleur = COULEUR_NATURE(decouper(r.natures, ",")[1]), pointille = r.ib ou r.isv, ;
           epaisseur = sisinon(r.f = nul, 1.5, min(5, 1 + log(1 + r.f) / 3))})
  suivant
  carto.nliens = #l
retourner

procedure CARTO_SCHEMA(serveur, base, sch)
  CARTO_DEBUT({genre = "SCHEMA", serveur = serveur, base = base, sch = sch}, "C|" + serveur + "|" + base + "|" + sch + "|" + GENRES_CARTO(), 4)
  locale d = carto.dia
  locale lim = CARTO_MAX()
  locale filtre = "where o.serveur = ? and o.base = ? and o.sch = ? and o.genre in " + GENRES_CARTO()
  locale total = RV(nul, "select count(*) from objets o " + filtre, {serveur, base, sch})
  locale objs = RQ(nul, "select o.id, o.nom, o.genre, o.base, o.sch, o.lignes, m.classe from objets o left join metriques m on m.objet_id = o.id " + ;
                        filtre + " order by o.genre, o.nom limit " + lim, {serveur, base, sch})
  CARTO_OBJETS(d, objs, nul)
  LIENS_OBJETS(d, "select o.id from objets o " + filtre + " order by o.genre, o.nom limit " + lim, {serveur, base, sch})
  locale np = CARTO_FIN("droite", 5)
  carto.resume.libelle = "Schéma " + base + "." + sch + sisinon(total > #objs, " · limité à " + NB(#objs) + " objets sur " + NB(total), "") + ;
                         " · liens : lecture bleu, écriture vert/orange, suppression rouge, appel violet · " + CARTO_MESURE(#objs, carto.nliens, np)
retourner

procedure CARTO_OBJET(id)
  locale o = OBJET(id)
  si o = nul
    retourner
  finsi
  locale prof = CARTO_NIVEAUX()
  locale sens = CARTO_SENS()
  CARTO_DEBUT({genre = "OBJET", id = id}, "O|" + id + "|" + prof + "|" + sens + "|" + GENRES_CARTO(), 5)
  locale d = carto.dia
  locale lim = CARTO_MAX()
  locale g = GENRES_CARTO()
  && voisinage orienté en une requête récursive : amont (ce qui utilise l'objet) et aval
  && (ce qu'il utilise) parcourus séparément, à travers les genres affichés seulement
  locale amont = "select ?::integer as id, 0 as niv union select d.de_id, a.niv + 1 from amont a join dependances d on d.vers_id = a.id " + ;
                 "join objets x on x.id = d.de_id where a.niv < ? and x.genre in " + g
  locale aval = "select ?::integer as id, 0 as niv union select d.vers_id, a.niv + 1 from aval a join dependances d on d.de_id = a.id " + ;
                "join objets x on x.id = d.vers_id where a.niv < ? and d.vers_id is not null and x.genre in " + g
  locale parts = {}
  locale p = {}
  si sens <> "sortants"
    inserer(parts, "select id, niv from amont")
  finsi
  si sens <> "entrants"
    inserer(parts, "select id, niv from aval")
  finsi
  locale sql_v = "with recursive amont(id, niv) as (" + amont + "), aval(id, niv) as (" + aval + "), " + ;
                 "v0 as (" + joindre(parts, " union all ") + "), v as (select id, min(niv) as niv from v0 group by id order by niv, id limit " + lim + ")"
  p = {id, prof, id, prof}
  locale objs = RQ(nul, sql_v + " select o.*, m.classe, v.niv from v join objets o on o.id = v.id left join metriques m on m.objet_id = o.id " + ;
                        "order by v.niv, o.genre, o.nom", p)
  CARTO_OBJETS(d, objs, id)
  && liens : seulement dans le sens parcouru (amont : vers l'objet ; aval : depuis l'objet)
  LIENS_OBJETS(d, sql_v + " select id from v", p)
  locale np = CARTO_FIN("droite", 5)
  d:selectionner("O:" + id)
  locale lib = {"entrants et sortants", "entrants (ce qui l'utilise)", "sortants (ce qu'il utilise)"}[carto.sens:selection()]
  carto.resume.libelle = o.nom + " · " + CARTO_NIV_TEXTE() + ", " + lib + ;
                         sisinon(#objs >= lim, " · limité aux " + NB(lim) + " plus proches", "") + ;
                         " · pointillé : inter-base ou inter-serveur ; épaisseur : fréquence · " + CARTO_MESURE(#objs, carto.nliens, np)
retourner

procedure CARTO_CHOIX(ev)
  locale t = ev.texte
  si t = nul ou t = "" ou commencepar(t, "lien:")
    retourner
  finsi
  si commencepar(t, "O:")
    locale id = nombre(souschaine(t, 3))
    && sans recentrer la carte : l'objet devient courant (propriétés, fil d'Ariane)
    ALLER_OBJET(id, "carto")
  sinonsi commencepar(t, "S:")
    FICHE_CONTENEUR({genre = "SERVEUR", serveur = souschaine(t, 3)})
  sinonsi commencepar(t, "B:")
    locale p = decouper(souschaine(t, 3), "|")
    FICHE_CONTENEUR({genre = "BASE", serveur = p[1], base = p[2]})
  sinonsi commencepar(t, "C:")
    locale p2 = decouper(souschaine(t, 3), "|")
    FICHE_CONTENEUR({genre = "SCHEMA", serveur = p2[1], base = p2[2], sch = p2[3]})
  finsi
retourner

procedure CARTO_DOUBLE(ev)
  locale sel = carto.dia:selection()
  si sel = nul ou sel.genre <> "noeud"
    retourner
  finsi
  si carto.isole
    && isolement : le double-clic déplace le voisinage sur l'élément
    CARTO_ISOLER_SELECTION()
    retourner
  finsi
  locale t = sel.id
  faire cas
  cas commencepar(t, "S:")
    CARTO_SERVEUR(souschaine(t, 3))
  cas commencepar(t, "B:")
    locale p = decouper(souschaine(t, 3), "|")
    CARTO_BASE(p[1], p[2])
  cas commencepar(t, "C:")
    locale p2 = decouper(souschaine(t, 3), "|")
    CARTO_SCHEMA(p2[1], p2[2], p2[3])
  cas commencepar(t, "O:")
    CARTO_OBJET(nombre(souschaine(t, 3)))
  fincas
retourner

&& Trouver sur la carte : les éléments affichés dont le nom contient le texte

procedure CARTO_CHERCHER(ev)
  locale q = minuscule(rogner(chaine(sisinon(carto.cherche.valeur = nul, "", carto.cherche.valeur))))
  carto.trouves = {}
  carto.trouve = 0
  si #q < 2
    retourner
  finsi
  pour chaque id, titre dans carto.titres
    si q $ minuscule(titre)
      inserer(carto.trouves, {t = minuscule(titre), id = id})
    finsi
  suivant
  trier(carto.trouves, @CARTO_AVANT)
  CARTO_TROUVE_SUIVANT()
retourner

fonction CARTO_AVANT(a, b)
retourner a.t < b.t
retourner

procedure CARTO_CHERCHE_CHANGE(ev)
  && texte modifié : la prochaine Entrée relance la recherche (rien à chaque frappe :
  && une carte de milliers d'éléments ne doit pas être recentrée à chaque lettre)
  carto.trouves = nul
retourner

procedure CARTO_CHERCHER_TOUCHE(ev)
  si ev.touche = 13 ou ev.touche = 1073741912
    si carto.trouves = nul
      CARTO_CHERCHER(nul)
    sinon
      CARTO_TROUVE_SUIVANT()
    finsi
  sinonsi ev.touche = 27
    carto.cherche.valeur = ""
  finsi
retourner

procedure CARTO_TROUVE_SUIVANT
  si carto.trouves = nul ou #carto.trouves = 0
    si carto.cherche.valeur <> nul et #rogner(chaine(carto.cherche.valeur)) >= 2
      CARTO_STATUT("Aucun élément affiché ne correspond à « " + carto.cherche.valeur + " ».")
    finsi
    retourner
  finsi
  carto.trouve = carto.trouve % #carto.trouves + 1
  locale id = carto.trouves[carto.trouve].id
  && au centre, assez grand pour être lu ; l'objet devient courant (propriétés)
  carto.dia:centrer(id, 80)
  CARTO_STATUT("Trouvé " + carto.trouve + "/" + #carto.trouves + " : " + CARTO_TITRE(id) + " (Entrée : suivant)")
  CARTO_CHOIX({texte = id})
retourner

&& Carte dans sa propre fenêtre (second écran) : le contenu de la page y est déplacé,
&& tout reste actif (sélection, propriétés, recentrage) ; fermer la fenêtre le ramène.

procedure CARTO_FENETRE(ev)
  si carto.fen <> nul
    CARTO_RATTACHER()
    retourner
  finsi
  locale w = ui.fenetre{titre = "Atlas SQL — Cartographie", largeur = 1280, hauteur = 860, ;
                        disposition = "bordure", sombre = reglages.sombre, densite = "compacte"}
  w.marge = 0
  w.surfermeture = @CARTO_FENETRE_FERMEE
  w.surtouchebas = @TOUCHE
  carto.fen = w
  w:ajouter(carto.contenu)
  carto.contenu.ancrage = "centre"
  carto.attente.visible = vrai
  carto.bfen.libelle = "⧈ Ramener"
  carto.bfen.infobulle = "Remettre la cartographie dans la fenêtre principale"
  si carto.niveau = nul
    CARTO_GLOBALE()
  finsi
  carto.dia:ajuster(5)
  STATUT("Cartographie dans sa fenêtre : elle suit l'objet courant ; fermez-la (ou ⧈ Ramener) pour la remettre dans l'onglet Carte.")
retourner

procedure CARTO_REPLACER
  carto.page:ajouter(carto.contenu)
  carto.contenu.ancrage = "centre"
  carto.attente.visible = faux
  carto.bfen.libelle = "⧉ Fenêtre"
  carto.bfen.infobulle = "Afficher la cartographie dans sa propre fenêtre (second écran) ; la fermer la ramène ici"
retourner

procedure CARTO_RATTACHER
  locale w = carto.fen
  carto.fen = nul
  CARTO_REPLACER()
  si w <> nul
    essayer
      w:fermer()
    capturer e
    finessayer
  finsi
  vues.valeur = INDEX_VUE("Cartographie")
  STATUT("Cartographie remise dans l'onglet Carte.")
retourner

procedure CARTO_FENETRE_FERMEE(ev)
  si carto.fen <> nul
    carto.fen = nul
    CARTO_REPLACER()
  finsi
retourner

&&
&& Dépendances (module 3)
&&

procedure CONSTRUIRE_DEPENDANCES(page)
  globale dep
  dep = {}
  locale haut = page:ajouter(ui.rangee())
  haut.marge = 2
  haut.ancrage = "haut"
  dep.titre = haut:ajouter(ui.etiquette("Sélectionnez un objet"))
  dep.titre.largeurfixe = 360
  dep.question = haut:ajouter(ui.combo("Toutes les relations", "Qui lit ?", "Qui écrit ?", "Qui supprime ?", "Qui met à jour ?", ;
                                       "Qui insère ?", "Qui appelle ?"))
  dep.question:selectionner(1)
  dep.question.surselection = @DEP_QUESTION
  dep.question.largeurfixe = 180
  OUTIL(haut, "Impact transitif", @IMPACT_COURANT, "Tous les objets touchés si celui-ci change (dépendances en cascade)")
  dep.resume = haut:ajouter(ui.etiquette(""))
  dep.resume.poids = 1
  dep.resume.couleur = "#9CA3AF"
  locale s1 = page:ajouter(ui.separateur{vertical = vrai, position = 0.5})
  s1.ancrage = "centre"
  locale g = s1:ajouter(ui.colonne())
  locale lg = g:ajouter(ui.etiquette("➜ UTILISE (ce dont l'objet dépend)"))
  lg.couleur = "#60A5FA"
  dep.sortant = GRILLE(g, COLONNES_DEP())
  dep.sortant.poids = 1
  dep.sortant.surdoubleclic = @DEP_ALLER_SORTANT
  locale dr = s1:ajouter(ui.separateur{vertical = faux, position = 0.55})
  locale dd = dr:ajouter(ui.colonne())
  locale ld = dd:ajouter(ui.etiquette("⬅ UTILISÉ PAR (qui dépend de l'objet)"))
  ld.couleur = "#34D399"
  dep.entrant = GRILLE(dd, COLONNES_DEP())
  dep.entrant.poids = 1
  dep.entrant.surdoubleclic = @DEP_ALLER_ENTRANT
  locale di = dr:ajouter(ui.colonne())
  dep.limpact = di:ajouter(ui.etiquette("IMPACT TRANSITIF"))
  dep.limpact.couleur = "#F59E0B"
  dep.impact = GRILLE(di, {{"niveau", "Niv.", 40, "nombre"}, {"objet", "Objet", 300}, {"genre", "Genre", 100}, {"base", "Serveur › base", 180}})
  dep.impact.poids = 1
  dep.impact.surdoubleclic = @DEP_ALLER_IMPACT
  dep.ids_s = {}
  dep.ids_e = {}
  dep.ids_i = {}
retourner

fonction COLONNES_DEP()
retourner {{"nature", "Nature", 80}, {"objet", "Objet", 270}, {"genre", "Genre", 90}, {"frequence", "Fréquence", 80, "nombre"}, ;
           {"vmoy", "Vol. moyen", 80, "nombre"}, {"vmax", "Vol. max", 80, "nombre"}, {"cx", "Complexité", 70, "nombre"}, ;
           {"portee", "Portée", 90}, {"origine", "Origine", 90}, {"ligne", "Ligne", 50, "nombre"}}

fonction QUESTION_DEP()
retourner {"", "lit", "ecrit", "supprime", "metajour", "insere", "appelle"}[max(1, dep.question:selection())]

procedure DEP_QUESTION(ev)
  REMPLIR_DEPENDANCES()
retourner

procedure REMPLIR_DEP_GRILLE(g, lignes, ids)
  g:vider()
  pour chaque r dans lignes
    g:ajouterligne(r.nature, sisinon(r.nom = nul, "?", r.nom), LIBELLE_GENRE(r.genre), r.frequence, ;
                   sisinon(r.volume_moy = nul, nul, arrondi(r.volume_moy)), sisinon(r.volume_max = nul, nul, arrondi(r.volume_max)), ;
                   r.complexite, sisinon(r.interserveur, "serveurs", sisinon(r.interbase, "bases", "locale")), r.origine, r.ligne)
    inserer(ids, r.id)
  suivant
retourner

procedure REMPLIR_DEPENDANCES
  si courant = nul
    retourner
  finsi
  dep.titre.libelle = ICONE_GENRE(courant.genre) + " " + courant.base + "." + courant.sch + "." + courant.nom
  locale q = QUESTION_DEP()
  dep.ids_s = {}
  dep.ids_e = {}
  locale ls = RELATIONS(courant.id, "sortant", q)
  locale le = RELATIONS(courant.id, "entrant", q)
  REMPLIR_DEP_GRILLE(dep.sortant, ls, dep.ids_s)
  REMPLIR_DEP_GRILLE(dep.entrant, le, dep.ids_e)
  locale txt = #ls + " relation(s) sortante(s), " + #le + " entrante(s)"
  si q <> ""
    txt = txt + " — question : " + dep.question.valeur
  finsi
  dep.resume.libelle = txt
retourner

procedure DEP_ALLER(g, ids)
  locale i = g:selection()
  si i <> nul et i >= 1 et i <= #ids et ids[i] <> nul
    ALLER_OBJET(ids[i], "dependances")
  finsi
retourner

procedure DEP_ALLER_SORTANT(ev)
  DEP_ALLER(dep.sortant, dep.ids_s)
retourner

procedure DEP_ALLER_ENTRANT(ev)
  DEP_ALLER(dep.entrant, dep.ids_e)
retourner

procedure DEP_ALLER_IMPACT(ev)
  DEP_ALLER(dep.impact, dep.ids_i)
retourner

procedure IMPACT_COURANT(ev)
  si courant = nul
    STATUT("Sélectionnez d'abord un objet.")
    retourner
  finsi
  vues.valeur = INDEX_VUE("Dépendances")
  REMPLIR_DEPENDANCES()
  locale l = IMPACT_TRANSITIF(courant.id, 6)
  dep.impact:vider()
  dep.ids_i = {}
  locale parg = {}
  pour chaque r dans l
    dep.impact:ajouterligne(r.niveau, r.sch + "." + r.nom, LIBELLE_GENRE(r.genre), r.serveur + " › " + r.base)
    inserer(dep.ids_i, r.id)
    parg[r.genre] = sisinon(parg[r.genre] = nul, 0, parg[r.genre]) + 1
  suivant
  locale t = {}
  pour chaque k, v dans parg
    inserer(t, v + " " + minuscule(LIBELLE_GENRE(k)) + sisinon(v > 1, "s", ""))
  suivant
  dep.limpact.libelle = "IMPACT TRANSITIF de " + courant.nom + " : " + sisinon(#t = 0, "aucun objet", joindre(t, ", "))
retourner

&&
&& Dictionnaire (module 4)
&&

procedure CONSTRUIRE_DICO(page)
  globale dico
  dico = {ids = {}}
  locale haut = page:ajouter(ui.rangee())
  haut.marge = 2
  haut.ancrage = "haut"
  dico.famille = haut:ajouter(ui.combo("Toutes les familles"))
  dico.famille.largeurfixe = 190
  dico.famille.surselection = @DICO_FILTRE
  dico.nature = haut:ajouter(ui.combo("Toutes les natures"))
  dico.nature.largeurfixe = 190
  dico.nature.surselection = @DICO_FILTRE
  dico.rgpd = haut:ajouter(ui.cases("Données personnelles seulement"))
  dico.rgpd.surchangement = @DICO_FILTRE
  dico.filtre = haut:ajouter(ui.saisie{indication = "filtrer (table, objet métier…)"})
  dico.filtre.largeurfixe = 200
  dico.filtre.surchangement = @DICO_FILTRE
  OUTIL(haut, "Exporter (Markdown)…", @DICO_EXPORTER, "Documentation complète du dictionnaire dans un fichier .md")
  dico.resume = haut:ajouter(ui.etiquette(""))
  dico.resume.poids = 1
  locale s1 = page:ajouter(ui.separateur{vertical = vrai, position = 0.46})
  s1.ancrage = "centre"
  dico.tables = GRILLE(s1, {{"base", "Serveur › base", 150}, {"table", "Table", 190}, {"objet", "Objet métier", 140}, ;
                            {"famille", "Famille", 120}, {"nature", "Nature", 140}, {"sens", "Sensibilité", 90}, ;
                            {"lignes", "Lignes", 80, "nombre"}})
  dico.tables:ajouterformat("sens", "=", "très élevée", {texte = "#FCA5A5", ligneentiere = vrai})
  dico.tables:ajouterformat("sens", "=", "élevée", {texte = "#FDBA74"})
  dico.tables.surselection = @DICO_TABLE
  dico.colonnes = GRILLE(s1, {{"colonne", "Colonne", 150}, {"description", "Description", 260}, {"type", "Type SQL", 110}, ;
                              {"metier", "Type métier", 160}, {"null", "Null", 40}, {"card", "Cardinalité", 170}, ;
                              {"sens", "Sensibilité", 90}, {"rgpd", "Catégorie RGPD", 190}, {"ex", "Exemples", 220}})
  dico.colonnes:ajouterformat("sens", "=", "très élevée", {texte = "#FCA5A5", ligneentiere = vrai})
  dico.colonnes:ajouterformat("sens", "=", "élevée", {texte = "#FDBA74", ligneentiere = vrai})
retourner

procedure REMPLIR_DICO
  dico.famille:vider()
  dico.famille:ajouter("Toutes les familles")
  pour chaque r dans RQ(nul, "select distinct famille from dico_tables order by 1", nul)
    dico.famille:ajouter(r.famille)
  suivant
  dico.famille:selectionner(1)
  dico.nature:vider()
  dico.nature:ajouter("Toutes les natures")
  pour chaque r dans RQ(nul, "select distinct nature from dico_tables order by 1", nul)
    dico.nature:ajouter(r.nature)
  suivant
  dico.nature:selectionner(1)
  DICO_FILTRE(nul)
retourner

procedure DICO_FILTRE(ev)
  locale cond = {}
  locale p = {}
  si dico.famille:selection() > 1
    inserer(cond, "d.famille = ?")
    inserer(p, dico.famille.valeur)
  finsi
  si dico.nature:selection() > 1
    inserer(cond, "d.nature = ?")
    inserer(p, dico.nature.valeur)
  finsi
  si dico.rgpd:coche(1)
    inserer(cond, "d.rgpd")
  finsi
  locale f = rogner(sisinon(dico.filtre.valeur = nul, "", dico.filtre.valeur))
  si f <> ""
    inserer(cond, "(o.nom ilike ? or d.objet_metier ilike ? or d.description ilike ?)")
    inserer(p, "%" + f + "%")
    inserer(p, "%" + f + "%")
    inserer(p, "%" + f + "%")
  finsi
  locale w = sisinon(#cond = 0, "", " where " + joindre(cond, " and "))
  dico.tables:vider()
  dico.ids = {}
  pour chaque r dans RQ(nul, "select o.id, o.serveur || ' › ' || o.base as b, o.sch || '.' || o.nom as t, d.objet_metier, d.famille, d.nature, " + ;
                             "d.sensibilite, o.lignes from dico_tables d join objets o on o.id = d.objet_id" + w + " order by o.serveur, o.base, o.sch, o.nom", p)
    dico.tables:ajouterligne(r.b, r.t, r.objet_metier, r.famille, r.nature, r.sensibilite, r.lignes)
    inserer(dico.ids, r.id)
  suivant
  dico.resume.libelle = #dico.ids + " table(s) / vue(s)"
retourner

procedure DICO_TABLE(ev)
  locale i = dico.tables:selection()
  si i = nul ou i < 1 ou i > #dico.ids
    retourner
  finsi
  locale id = dico.ids[i]
  dico.colonnes:vider()
  pour chaque r dans RQ(nul, "select c.nom, d.description, c.type_sql, d.type_metier, c.nullable, d.cardinalite, d.sensibilite, d.categorie_rgpd, c.exemples " + ;
                             "from colonnes c left join dico_colonnes d on d.objet_id = c.objet_id and d.colonne = c.nom where c.objet_id = ? order by c.ordre", {id})
    dico.colonnes:ajouterligne(r.nom, r.description, r.type_sql, r.type_metier, sisinon(r.nullable, "oui", "non"), r.cardinalite, ;
                               r.sensibilite, r.categorie_rgpd, r.exemples)
  suivant
  ALLER_OBJET(id, "dictionnaire")
retourner

procedure DICO_EXPORTER(ev)
  locale p = ui.enregistrerfichier{nom = "dictionnaire.md", filtre = "Markdown|*.md"}
  si p = nul
    retourner
  finsi
  locale md = {"# Dictionnaire de données", "", "*Généré par Atlas SQL le " + date() + ".*", ""}
  locale tcour = nul
  pour chaque r dans RQ(nul, "select o.id, o.serveur, o.base, o.sch, o.nom, o.lignes, d.objet_metier, d.famille, d.nature, d.sensibilite, d.description " + ;
                             "from dico_tables d join objets o on o.id = d.objet_id order by o.serveur, o.base, o.sch, o.nom", nul)
    inserer(md, "## " + r.serveur + " › " + r.base + " › " + r.sch + "." + r.nom)
    inserer(md, "")
    inserer(md, r.description)
    inserer(md, "")
    inserer(md, "- Objet métier : **" + r.objet_metier + "** (" + r.famille + ") · nature : " + r.nature + " · sensibilité : " + r.sensibilite)
    inserer(md, "")
    inserer(md, "| Colonne | Description | Type SQL | Type métier | Null | Cardinalité | Sensibilité |")
    inserer(md, "|---|---|---|---|---|---|---|")
    pour chaque c dans RQ(nul, "select c.nom, d.description, c.type_sql, d.type_metier, c.nullable, d.cardinalite, d.sensibilite, d.categorie_rgpd " + ;
                               "from colonnes c left join dico_colonnes d on d.objet_id = c.objet_id and d.colonne = c.nom where c.objet_id = ? order by c.ordre", {r.id})
      inserer(md, "| " + c.nom + " | " + MDCELL(c.description) + " | " + MDCELL(c.type_sql) + " | " + MDCELL(c.type_metier) + " | " + ;
                  sisinon(c.nullable, "oui", "non") + " | " + MDCELL(c.cardinalite) + " | " + MDCELL(c.sensibilite) + ;
                  sisinon(c.categorie_rgpd = nul ou c.categorie_rgpd = "", "", " (" + c.categorie_rgpd + ")") + " |")
    suivant
    inserer(md, "")
  suivant
  fichier.ecrire(p, joindre(md, car(10)))
  STATUT("Dictionnaire exporté : " + p)
retourner

&&
&& Types métier (module 5)
&&

procedure CONSTRUIRE_TYPES_VUE(page)
  globale tym
  tym = {}
  locale haut = page:ajouter(ui.rangee())
  haut.marge = 2
  haut.ancrage = "haut"
  tym.resume = haut:ajouter(ui.etiquette(""))
  tym.resume.poids = 1
  OUTIL(haut, "Script des types…", @TYPES_SCRIPT, "CREATE TYPE pour chaque type métier (dans l'éditeur)")
  tym.g = GRILLE(page, {{"code", "Type métier", 220}, {"libelle", "Libellé", 200}, {"type", "Type SQL", 120}, ;
                        {"occ", "Occurrences", 80, "nombre"}, {"util", "Tables", 60, "nombre"}, {"cols", "Colonnes", 330}, ;
                        {"var", "Types SQL rencontrés", 220}})
  tym.g.ancrage = "centre"
  tym.g:ajouterformat("var", "contient", ",", {texte = "#FDBA74", ligneentiere = vrai})
retourner

procedure REMPLIR_TYPES
  tym.g:vider()
  locale n = 0
  pour chaque r dans RQ(nul, "select * from types_metier order by occurrences desc, code", nul)
    tym.g:ajouterligne(r.code, r.libelle, r.type_sql, r.occurrences, r.utilisations, r.colonnes, r.variantes)
    n += 1
  suivant
  locale inc = RV(nul, "select count(*) from types_metier where variantes like '%,%'", nul)
  tym.resume.libelle = n + " types métier réutilisables · " + inc + " avec des types SQL incohérents (orange) · " + ;
                       "exemple : CODE_CLIENT, CLIENT_CODE, CODCLI, CLI_CODE → TYPE_CODE_CLIENT"
retourner

procedure TYPES_SCRIPT(ev)
  locale l = {"-- Types métier proposés par Atlas SQL", ""}
  pour chaque r dans RQ(nul, "select code, type_sql, colonnes from types_metier order by code", nul)
    inserer(l, "-- " + r.colonnes)
    inserer(l, "CREATE TYPE dbo." + r.code + " FROM " + r.type_sql + ";")
  suivant
  NOUVEAU_SCRIPT("types_metier.sql", joindre(l, car(10)))
retourner

&&
&& Flux (module 12) : flux, Sankey, pipeline, chronologie
&&

procedure CONSTRUIRE_FLUX(page)
  globale flux
  flux = {}
  locale haut = page:ajouter(ui.rangee())
  haut.marge = 2
  haut.ancrage = "haut"
  flux.mode = haut:ajouter(ui.combo("Vue flux", "Vue Sankey (volumes)", "Vue pipeline", "Vue temporelle (jobs)"))
  flux.mode:selectionner(1)
  flux.mode.largeurfixe = 200
  flux.mode.surselection = @FLUX_MODE
  flux.base = haut:ajouter(ui.combo("Toutes les bases"))
  flux.base.largeurfixe = 160
  flux.base.surselection = @FLUX_MODE
  OUTIL(haut, "Ajuster", @FLUX_AJUSTER, "Tout dans la vue")
  flux.resume = haut:ajouter(ui.etiquette(""))
  flux.resume.poids = 1
  flux.resume.couleur = "#9CA3AF"
  flux.zone = page:ajouter(ui.colonne())
  flux.zone.ancrage = "centre"
  flux.dia = flux.zone:ajouter(ui.diagramme{modifiable = faux, direction = "droite"})
  flux.dia.poids = 1
  flux.dia.surselection = @FLUX_CHOIX
  flux.gantt = flux.zone:ajouter(ui.gantt())
  flux.gantt.poids = 1
  flux.gantt.visible = faux
retourner

procedure FLUX_AJUSTER(ev)
  flux.dia:ajuster(35)
retourner

procedure FLUX_MODE(ev)
  REMPLIR_FLUX_VUE()
retourner

procedure REMPLIR_FLUX
  flux.base:vider()
  flux.base:ajouter("Toutes les bases")
  pour chaque r dans RQ(nul, "select distinct base from objets where genre = 'TABLE' order by 1", nul)
    flux.base:ajouter(r.base)
  suivant
  flux.base:selectionner(1)
  REMPLIR_FLUX_VUE()
retourner

procedure REMPLIR_FLUX_VUE
  locale m = flux.mode:selection()
  si m = 4
    flux.dia.visible = faux
    flux.gantt.visible = vrai
    FLUX_TEMPOREL()
    retourner
  finsi
  flux.dia.visible = vrai
  flux.gantt.visible = faux
  locale d = flux.dia
  d:vider()
  locale b = sisinon(flux.base:selection() > 1, flux.base.valeur, "")
  locale lignes = FLUX(b)
  locale vmax = 1
  pour chaque r dans lignes
    vmax = max(vmax, sisinon(r.volume = nul, 0, r.volume))
  suivant
  locale vus = {}
  pour chaque r dans lignes
    pour chaque x dans {{r.src_id, r.source}, {r.dst_id, r.destination}}
      si vus[chaine(x[1])] = nul
        vus[chaine(x[1])] = vrai
        locale p = decouper(x[2], ".")
        locale dm = RV(nul, "select objet_metier from dico_tables where objet_id = ?", {x[1]})
        d:noeud{id = "O:" + x[1], titre = "▦ " + p[4], soustitre = p[1] + " › " + p[2] + sisinon(dm = nul, "", " · " + dm), ;
                couleur = sisinon(p[1] = "SRV-DWH" ou p[2] = "DWH", "#0D9488", sisinon(p[2] = "COMPTA", "#CA8A04", "#2563EB")), forme = "boite"}
      finsi
    suivant
    si m = 2
      && Sankey : épaisseur proportionnelle au volume
      d:lien{de = "O:" + r.src_id, a = "O:" + r.dst_id, libelle = r.traitement + " · " + NB(r.volume), fleche = vrai, ;
             couleur = "#38BDF8", epaisseur = 1 + 10 * sisinon(r.volume = nul, 0, r.volume) / vmax}
    sinon
      d:lien{de = "O:" + r.src_id, a = "O:" + r.dst_id, libelle = r.traitement, fleche = vrai, couleur = COULEUR_NATURE(r.nature)}
    finsi
  suivant
  d:disposer(sisinon(m = 3, "bas", "droite"))
  d:ajuster(35)
  flux.resume.libelle = #lignes + " flux table → traitement → table" + sisinon(m = 2, " · épaisseur : volume (lignes × exécutions)", "") + ;
                        sisinon(m = 3, " · pipeline : sources en haut, destinations en bas", "")
retourner

procedure FLUX_CHOIX(ev)
  si commencepar(ev.texte, "O:")
    ALLER_OBJET(nombre(souschaine(ev.texte, 3)), "flux")
  finsi
retourner

procedure FLUX_TEMPOREL
  && jobs SQL Agent : heure de début et durée moyenne de chaque étape (axe en heures)
  locale g = flux.gantt
  g:vider()
  g:horaire(vrai)
  g:largeurlibelles(260)
  locale n = 0
  pour chaque r dans RQ(nul, "select serveur, job, etape, nom_etape, heure_debut, duree_moy_s from ext_jobs order by heure_debut, serveur, job, etape", nul)
    locale h = entier(r.heure_debut / 10000) + (entier(r.heure_debut / 100) % 100) / 60 + (r.heure_debut % 100) / 3600
    n += 1
    g:ajoutertache(r.job + " · " + r.nom_etape, h, max(0.02, sisinon(r.duree_moy_s = nul, 60, r.duree_moy_s) / 3600), 1, ;
                   sisinon(r.serveur = "SRV-DWH", "#14B8A6", sisinon(r.serveur = "SRV-COMPTA", "#EAB308", "#3B82F6")), ;
                   r.serveur + " · " + DUREE_TEXTE(r.duree_moy_s))
  suivant
  flux.resume.libelle = n + " étapes de jobs SQL Agent (durée moyenne observée) : repérez les chevauchements et la chaîne nocturne"
retourner

&&
&& Duplications (module 7)
&&

procedure CONSTRUIRE_DUP(page)
  globale dupv
  dupv = {ids = {}}
  locale haut = page:ajouter(ui.rangee())
  haut.marge = 2
  haut.ancrage = "haut"
  dupv.genre = haut:ajouter(ui.combo("Tout", "Instructions identiques", "Instructions voisines", "Jointures récurrentes", "Règles dupliquées"))
  dupv.genre:selectionner(1)
  dupv.genre.surselection = @DUP_FILTRE
  dupv.genre.largeurfixe = 200
  OUTIL(haut, "Proposer le code mutualisé", @DUP_PROPOSER, "Squelette de vue / fonction pour le groupe sélectionné (dans l'éditeur)")
  dupv.resume = haut:ajouter(ui.etiquette(""))
  dupv.resume.poids = 1
  dupv.g = GRILLE(page, {{"groupe", "Groupe", 60, "nombre"}, {"genre", "Genre", 90}, {"objet", "Objet", 230}, {"ligne", "Ligne", 50, "nombre"}, ;
                         {"sim", "Similarité", 70, "nombre"}, {"extrait", "Extrait", 480}, {"prop", "Proposition", 300}})
  dupv.g.ancrage = "centre"
  dupv.g.surdoubleclic = @DUP_OUVRIR
  dupv.g:fixerrupture("groupe")
retourner

procedure REMPLIR_DUP
  DUP_FILTRE(nul)
retourner

procedure DUP_FILTRE(ev)
  locale genres = {"", "identique", "voisine", "jointure", "regle"}
  locale g = genres[max(1, dupv.genre:selection())]
  dupv.g:vider()
  dupv.ids = {}
  pour chaque r dans RQ(nul, "select u.groupe, u.genre, u.objet_id, o.sch || '.' || o.nom as nom, u.ligne, round(u.similarite * 100) as sim, " + ;
                             "u.extrait, u.proposition from duplications u join objets o on o.id = u.objet_id where ? = '' or u.genre = ? " + ;
                             "order by u.groupe, o.nom limit 2000", {g, g})
    dupv.g:ajouterligne(r.groupe, r.genre, r.nom, r.ligne, r.sim, r.extrait, r.proposition)
    inserer(dupv.ids, {id = r.objet_id, ligne = r.ligne, groupe = r.groupe, extrait = r.extrait, genre = r.genre, prop = r.proposition})
  suivant
  locale pct = RV(nul, "select valeur from meta where cle = 'dup_pct'", nul)
  locale ng = RV(nul, "select count(distinct groupe) from duplications", nul)
  locale ma = RV(nul, "select round(avg(maintenabilite)) from metriques where maintenabilite is not null", nul)
  locale mu = RV(nul, "select round(100.0 * count(distinct groupe) / greatest(count(*), 1)) from duplications", nul)
  dupv.resume.libelle = "Duplication : " + sisinon(pct = nul, "–", pct) + " % des instructions · " + ng + " groupes · indice de maintenance " + ;
                        sisinon(ma = nul, "–", ma) + "/100 · indice de mutualisation " + sisinon(mu = nul, "–", 100 - mu) + " %"
retourner

procedure DUP_OUVRIR(ev)
  locale i = dupv.g:selection()
  si i <> nul et i >= 1 et i <= #dupv.ids
    OUVRIR_CODE(dupv.ids[i].id, dupv.ids[i].ligne)
  finsi
retourner

procedure DUP_PROPOSER(ev)
  locale i = dupv.g:selection()
  si i = nul ou i < 1 ou i > #dupv.ids
    STATUT("Sélectionnez une ligne d'un groupe.")
    retourner
  finsi
  locale x = dupv.ids[i]
  locale objets_ = {}
  pour chaque r dans RQ(nul, "select distinct o.sch || '.' || o.nom as n from duplications u join objets o on o.id = u.objet_id where u.groupe = ?", {x.groupe})
    inserer(objets_, r.n)
  suivant
  locale l = {"-- Groupe " + x.groupe + " (" + x.genre + ") : " + joindre(objets_, ", "), "-- " + x.prop, ""}
  faire cas
  cas x.genre = "jointure"
    locale p = decouper(x.extrait, " ")
    inserer(l, "CREATE VIEW dbo.V_" + p[1] + "_" + p[3] + " AS")
    inserer(l, "SELECT *  -- lister les colonnes utiles")
    inserer(l, "FROM " + p[1] + " JOIN " + p[3] + " " + souschaine(x.extrait, position(" ON ", x.extrait) + 1) + ";")
  cas x.genre = "regle"
    inserer(l, "CREATE FUNCTION dbo.FN_REGLE_" + x.groupe + " (@valeur DECIMAL(15,2))")
    inserer(l, "RETURNS VARCHAR(20)")
    inserer(l, "AS")
    inserer(l, "BEGIN")
    inserer(l, "  RETURN (" + x.extrait + ");  -- remplacer les colonnes par @valeur")
    inserer(l, "END;")
  autrement
    inserer(l, "CREATE PROCEDURE dbo.SP_MUTUALISEE_" + x.groupe)
    inserer(l, "  -- paramètres : les valeurs qui varient entre les copies")
    inserer(l, "AS")
    inserer(l, "BEGIN")
    inserer(l, "  SET NOCOUNT ON;")
    inserer(l, "  " + x.extrait + ";")
    inserer(l, "END;")
  fincas
  NOUVEAU_SCRIPT("mutualisation_" + x.groupe + ".sql", joindre(l, car(10)))
retourner

&&
&& SQL dynamique (module 8)
&&

procedure CONSTRUIRE_DYN(page)
  globale dynv
  dynv = {ids = {}}
  locale s1 = page:ajouter(ui.separateur{vertical = faux, position = 0.55})
  s1.ancrage = "centre"
  dynv.g = GRILLE(s1, {{"objet", "Objet", 220}, {"ligne", "Ligne", 50, "nombre"}, {"mode", "Mode", 100}, ;
                       {"sql", "SQL final reconstitué", 520}, {"params", "Paramètres", 260}, {"types", "Types", 160}})
  dynv.g.surselection = @DYN_CHOIX
  dynv.g.surdoubleclic = @DYN_OUVRIR
  dynv.detail = s1:ajouter(ui.markdown("Sélectionnez un SQL dynamique : variantes retrouvées et valeurs observées (captures)."))
retourner

procedure REMPLIR_DYN
  dynv.g:vider()
  dynv.ids = {}
  pour chaque r dans RQ(nul, "select d.*, o.sch || '.' || o.nom as nom from sql_dynamique d join objets o on o.id = d.objet_id order by o.nom, d.ligne", nul)
    dynv.g:ajouterligne(r.nom, r.ligne, r.mode, r.sql_reconstitue, r.parametres, r.types)
    inserer(dynv.ids, r)
  suivant
retourner

procedure DYN_CHOIX(ev)
  locale i = dynv.g:selection()
  si i = nul ou i < 1 ou i > #dynv.ids
    retourner
  finsi
  locale d = dynv.ids[i]
  locale md = {"### " + d.nom + " · ligne " + d.ligne + " · " + d.mode, "", "```sql", d.sql_reconstitue, "```", ""}
  si d.parametres <> ""
    inserer(md, "**Paramètres** : " + MDCELL(d.parametres))
    inserer(md, "")
  finsi
  && valeurs observées : appels capturés de cet objet
  locale caps = RQ(nul, "select quand, parametres, duree_ms from captures where lower(objet) = lower(?) order by quand desc limit 12", {d.nom})
  si #caps > 0
    inserer(md, "**Valeurs observées** (" + #caps + " derniers appels capturés)")
    inserer(md, "")
    inserer(md, "| Quand | Paramètres | Durée |")
    inserer(md, "|---|---|---:|")
    pour chaque c dans caps
      inserer(md, "| " + gauche(chaine(c.quand), 16) + " | " + MDCELL(c.parametres) + " | " + arrondi(c.duree_ms) + " ms |")
    suivant
    inserer(md, "")
    inserer(md, "**SQL final avec les dernières valeurs**")
    inserer(md, "```sql")
    inserer(md, SQL_AVEC_VALEURS(d.sql_reconstitue, caps[1].parametres))
    inserer(md, "```")
  finsi
  locale vars = RQ(nul, "select sql, premiere, derniere, occurrences, origine from dyn_variantes where objet_id = ? order by derniere desc", {d.objet_id})
  si #vars > 0
    inserer(md, "")
    inserer(md, "**Historique des variantes** (" + #vars + ")")
    pour chaque v dans vars
      inserer(md, "- " + gauche(chaine(v.premiere), 16) + " → " + gauche(chaine(v.derniere), 16) + " · " + v.occurrences + "× · " + v.origine + " : " + ;
                  MDCODE(COURT(v.sql, 140)))
    suivant
  finsi
  dynv.detail.valeur = MD(joindre(md, car(10)))
retourner

fonction SQL_AVEC_VALEURS(sql, params_json)
  && remplace {@Param} par la valeur observée du paramètre de même nom
  locale r = sql
  essayer
    locale p = dejson(params_json)
    pour chaque k, v dans p
      locale val = sisinon(v = nul, "NULL", sisinon(type(v) = "nombre", chaine(v), "'" + remplacertexte(chaine(v), "'", "''") + "'"))
      pour chaque forme dans {"{@" + k + "}", "{@" + minuscule(k) + "}", "{QUOTENAME(@" + k + ")}", "{CAST(@" + k + "ASVARCHAR(4))}"}
        r = remplacertexte(r, forme, val)
      suivant
      && formes mixtes (casse des noms de paramètres)
      r = REMPLACER_CASSE(r, "{@" + k + "}", val)
      r = REMPLACER_CASSE(r, "{QUOTENAME(@" + k + ")}", "[" + chaine(v) + "]")
    suivant
  capturer e
  finessayer
retourner r

fonction REMPLACER_CASSE(texte_, motif, par)
  && remplacement insensible à la casse (petits textes)
  locale u = majuscule(texte_)
  locale m = majuscule(motif)
  locale p = position(m, u)
  tantque p > 0
    texte_ = gauche(texte_, p - 1) + par + souschaine(texte_, p + #motif)
    u = majuscule(texte_)
    p = position(m, u)
  fintantque
retourner texte_

procedure DYN_OUVRIR(ev)
  locale i = dynv.g:selection()
  si i <> nul et i >= 1 et i <= #dynv.ids
    OUVRIR_CODE(dynv.ids[i].objet_id, dynv.ids[i].ligne)
  finsi
retourner

&&
&& Performances (module 10)
&&

procedure CONSTRUIRE_PERF(page)
  globale perf
  perf = {ids = {}, recos = {}}
  locale haut = page:ajouter(ui.rangee())
  haut.marge = 2
  haut.ancrage = "haut"
  perf.resume = haut:ajouter(ui.etiquette(""))
  perf.resume.poids = 1
  OUTIL(haut, "Script des corrections", @PERF_SCRIPT, "Toutes les corrections proposées (CREATE INDEX…) dans un script")
  locale s1 = page:ajouter(ui.separateur{vertical = faux, position = 0.5})
  s1.ancrage = "centre"
  perf.g = GRILLE(s1, {{"objet", "Requête / objet", 230}, {"ex", "Exécutions", 80, "nombre"}, {"cout", "Coût estimé", 80, "nombre"}, ;
                       {"lignes", "Lignes", 80, "nombre"}, {"temps", "Temps (ms)", 80, "nombre"}, {"cpu", "CPU (ms)", 80, "nombre"}, ;
                       {"mem", "Mémoire (Ko)", 90, "nombre"}, {"io", "Lectures (E/S)", 100, "nombre"}, {"ops", "Opérateurs du plan", 300}})
  perf.g:ajouterformat("ops", "contient", "Scan", {texte = "#FDBA74"})
  perf.g.surdoubleclic = @PERF_OBJET
  perf.r = GRILLE(s1, {{"niveau", "Niveau", 110}, {"regle", "Règle", 150}, {"objet", "Objet", 200}, {"message", "Constat", 430}, ;
                       {"suggestion", "Optimisation proposée", 380}, {"correctif", "Correctif SQL", 380}})
  FORMATS_NIVEAU(perf.r, "niveau")
  perf.r.surdoubleclic = @PERF_RECO
retourner

procedure REMPLIR_PERF
  perf.g:vider()
  perf.ids = {}
  pour chaque r dans RQ(nul, "select q.objet_id, coalesce(o.sch || '.' || o.nom, left(q.texte, 60)) as nom, sum(q.executions) as ex, max(q.cout) as cout, " + ;
                             "sum(q.lignes) / greatest(sum(q.executions), 1) as lignes, sum(q.duree_ms) / greatest(sum(q.executions), 1) as temps, " + ;
                             "sum(q.cpu_ms) / greatest(sum(q.executions), 1) as cpu, max(q.memoire_ko) as mem, " + ;
                             "sum(q.lectures) / greatest(sum(q.executions), 1) as io, max(q.operateurs) as ops " + ;
                             "from stats_requetes q left join objets o on o.id = q.objet_id group by all order by sum(q.cpu_ms) desc limit 300", nul)
    perf.g:ajouterligne(r.nom, r.ex, arrondi(sisinon(r.cout = nul, 0, r.cout), 2), arrondi(r.lignes), arrondi(r.temps, 1), ;
                        arrondi(r.cpu, 1), r.mem, arrondi(r.io), r.ops)
    inserer(perf.ids, r.objet_id)
  suivant
  perf.r:vider()
  perf.recos = {}
  pour chaque r dans RQ(nul, "select d.*, o.sch || '.' || o.nom as nom from diagnostics d left join objets o on o.id = d.objet_id " + ;
                             "where d.module = 'performances' order by case d.niveau when 'critique' then 1 when 'important' then 2 else 3 end, d.regle", nul)
    perf.r:ajouterligne(NIVEAU_TEXTE(r.niveau), r.regle, r.nom, r.message, r.suggestion, r.correctif)
    inserer(perf.recos, r)
  suivant
  perf.resume.libelle = #perf.ids + " requêtes / objets mesurés (statistiques SQL Server, plans en cache) · " + #perf.recos + " recommandations"
retourner

procedure PERF_OBJET(ev)
  locale i = perf.g:selection()
  si i <> nul et i >= 1 et i <= #perf.ids et perf.ids[i] <> nul
    ALLER_OBJET(perf.ids[i], "performances")
  finsi
retourner

procedure PERF_RECO(ev)
  locale i = perf.r:selection()
  si i = nul ou i < 1 ou i > #perf.recos
    retourner
  finsi
  locale r = perf.recos[i]
  si r.correctif <> nul et r.correctif <> ""
    NOUVEAU_SCRIPT("correctif.sql", "-- " + r.message + car(10) + "-- " + r.suggestion + car(10) + r.correctif + car(10))
  sinonsi r.objet_id <> nul
    OUVRIR_CODE(r.objet_id, r.ligne)
  finsi
retourner

procedure PERF_SCRIPT(ev)
  locale l = {"-- Corrections proposées par Atlas SQL (à vérifier avant exécution)", ""}
  pour chaque r dans RQ(nul, "select message, correctif from diagnostics where correctif is not null and correctif <> '' order by module", nul)
    inserer(l, "-- " + r.message)
    inserer(l, r.correctif)
    inserer(l, "")
  suivant
  NOUVEAU_SCRIPT("optimisations.sql", joindre(l, car(10)))
retourner

&&
&& Patrimoine (module 16)
&&

procedure CONSTRUIRE_PATRIMOINE(page)
  globale pat
  pat = {ids = {}}
  locale haut = page:ajouter(ui.rangee())
  haut.marge = 2
  haut.ancrage = "haut"
  pat.classe = haut:ajouter(ui.combo("Tous les objets", "Critiques", "Sensibles", "Obsolètes", "Inutilisés", "À refactoriser"))
  pat.classe:selectionner(1)
  pat.classe.largeurfixe = 170
  pat.classe.surselection = @PAT_FILTRE
  pat.resume = haut:ajouter(ui.etiquette(""))
  pat.resume.poids = 1
  locale s1 = page:ajouter(ui.separateur{vertical = vrai, position = 0.34})
  s1.ancrage = "centre"
  pat.zone = s1:ajouter(ui.colonne())
  pat.g = GRILLE(s1, {{"objet", "Objet", 220}, {"genre", "Genre", 80}, {"lignes", "Lignes", 55, "nombre"}, {"cx", "Complexité", 70, "nombre"}, ;
                      {"ent", "Entrant", 55, "nombre"}, {"sor", "Sortant", 55, "nombre"}, {"coh", "Cohésion", 60, "nombre"}, ;
                      {"dette", "Dette (min)", 70, "nombre"}, {"mi", "Maintenab.", 70, "nombre"}, {"reu", "Réutil.", 55, "nombre"}, ;
                      {"classe", "Classement", 250}, {"score", "Risque", 55, "nombre"}})
  pat.g:ajouterformat("classe", "contient", "Critique", {texte = "#FCA5A5"})
  pat.g:ajouterformat("classe", "contient", "Inutilisé", {texte = "#9CA3AF"})
  pat.g.surdoubleclic = @PAT_OBJET
retourner

procedure REMPLIR_PATRIMOINE
  PAT_FILTRE(nul)
  && mosaïque : dette par schéma
  si pat.mos <> nul
    pat.mos:detruire()
    pat.gc:detruire()
  finsi
  pat.gc = pat.zone:ajouter(ui.graphe("colonnes", "Objets par classement"))
  pat.gc.poids = 1
  locale i = 0
  pour chaque c dans {"Critique", "Sensible", "Obsolète", "Inutilisé", "À refactoriser"}
    i += 1
    pat.gc:libellecategorie(i, c)
    pat.gc:ajouterdonnee(1, i, RV(nul, "select count(*) from metriques where classe like ?", {"%" + c + "%"}))
  suivant
  pat.mos = pat.zone:ajouter(ui.mosaique())
  pat.mos.poids = 1
  pat.mos.infobulle = "Dette technique par schéma (minutes)"
  pour chaque r dans RQ(nul, "select o.base || '.' || o.sch as s, sum(m.dette_min) as d from metriques m join objets o on o.id = m.objet_id " + ;
                             "group by 1 having sum(m.dette_min) > 0 order by 2 desc", nul)
    pat.mos:ajouter(r.s + " · " + arrondi(r.d / 60, 1) + " h", r.d)
  suivant
retourner

procedure PAT_FILTRE(ev)
  locale classes = {"", "Critique", "Sensible", "Obsolète", "Inutilisé", "À refactoriser"}
  locale c = classes[max(1, pat.classe:selection())]
  pat.g:vider()
  pat.ids = {}
  pour chaque r dans RQ(nul, "select o.id, o.sch || '.' || o.nom as nom, o.genre, m.* from metriques m join objets o on o.id = m.objet_id " + ;
                             "where ? = '' or m.classe like ? order by m.score desc nulls last limit 1000", {c, "%" + c + "%"})
    pat.g:ajouterligne(r.nom, LIBELLE_GENRE(r.genre), r.lignes_code, r.complexite, r.entrant, r.sortant, ;
                       sisinon(r.cohesion = nul, nul, arrondi(r.cohesion, 2)), sisinon(r.dette_min = nul, nul, arrondi(r.dette_min)), ;
                       sisinon(r.maintenabilite = nul, nul, arrondi(r.maintenabilite)), sisinon(r.reutilisation = nul, nul, arrondi(r.reutilisation, 2)), ;
                       r.classe, sisinon(r.score = nul, nul, arrondi(r.score)))
    inserer(pat.ids, r.id)
  suivant
  locale dette = RV(nul, "select valeur from meta where cle = 'dette_h'", nul)
  pat.resume.libelle = #pat.ids + " objet(s) · dette technique " + sisinon(dette = nul, "–", dette + " h") + ;
                       " · couplage = entrant + sortant · maintenabilité 0-100 (volume, complexité, taille)"
retourner

procedure PAT_OBJET(ev)
  locale i = pat.g:selection()
  si i <> nul et i >= 1 et i <= #pat.ids
    ALLER_OBJET(pat.ids[i], "patrimoine")
  finsi
retourner

&&
&& Diagnostics (tous modules)
&&

procedure CONSTRUIRE_DIAG(page)
  globale diag
  diag = {ids = {}}
  locale haut = page:ajouter(ui.rangee())
  haut.marge = 2
  haut.ancrage = "haut"
  diag.module = haut:ajouter(ui.combo("Tous les modules"))
  diag.module.largeurfixe = 170
  diag.module.surselection = @DIAG_FILTRE
  diag.niveau = haut:ajouter(ui.combo("Tous les niveaux", "Critique", "Important", "Opportunité"))
  diag.niveau:selectionner(1)
  diag.niveau.largeurfixe = 150
  diag.niveau.surselection = @DIAG_FILTRE
  diag.resume = haut:ajouter(ui.etiquette(""))
  diag.resume.poids = 1
  diag.g = GRILLE(page, {{"niveau", "Niveau", 110}, {"module", "Module", 100}, {"regle", "Règle", 160}, {"objet", "Objet", 220}, ;
                         {"ligne", "Ligne", 50, "nombre"}, {"message", "Constat", 460}, {"suggestion", "Suggestion", 420}})
  diag.g.ancrage = "centre"
  FORMATS_NIVEAU(diag.g, "niveau")
  diag.g.surdoubleclic = @DIAG_OUVRIR
retourner

procedure REMPLIR_DIAG
  diag.module:vider()
  diag.module:ajouter("Tous les modules")
  pour chaque r dans RQ(nul, "select distinct module from diagnostics order by 1", nul)
    diag.module:ajouter(r.module)
  suivant
  diag.module:selectionner(1)
  DIAG_FILTRE(nul)
retourner

procedure DIAG_FILTRE(ev)
  locale m = sisinon(diag.module:selection() > 1, diag.module.valeur, "")
  locale n = {"", "critique", "important", "opportunite"}[max(1, diag.niveau:selection())]
  diag.g:vider()
  diag.ids = {}
  pour chaque r dans RQ(nul, "select d.*, o.sch || '.' || o.nom as nom from diagnostics d left join objets o on o.id = d.objet_id " + ;
                             "where (? = '' or d.module = ?) and (? = '' or d.niveau = ?) order by case d.niveau when 'critique' then 1 " + ;
                             "when 'important' then 2 else 3 end, d.module, nom limit 3000", {m, m, n, n})
    diag.g:ajouterligne(NIVEAU_TEXTE(r.niveau), r.module, r.regle, r.nom, r.ligne, r.message, r.suggestion)
    inserer(diag.ids, r)
  suivant
  diag.resume.libelle = #diag.ids + " constat(s)"
retourner

procedure DIAG_OUVRIR(ev)
  locale i = diag.g:selection()
  si i <> nul et i >= 1 et i <= #diag.ids et diag.ids[i].objet_id <> nul
    OUVRIR_CODE(diag.ids[i].objet_id, diag.ids[i].ligne)
  finsi
retourner
