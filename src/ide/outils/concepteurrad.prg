&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Concepteur RAD de wdlexis+ (Conception > Concepteur RAD…).
&&
&& À partir d'une base DuckDB : analyse de ses objets (tables, vues, champs, clés,
&& relations), choix des tables et vues à traiter, et pour chacune des options
&& saisir (fenêtre de saisie), voir (fiche de consultation), trouver (formulaire de
&& recherche) et éditer (état imprimé), avec les champs retenus pour chaque option.
&& Une table mère d'une relation 1.n amène ses tables filles, chacune avec ses quatre
&& options : leur grille s'affiche sous les champs de la fenêtre de saisie (et de la
&& fiche) de la mère.
&&
&& [Générer] écrit dans le dossier RAD/ du projet les fichiers
&&   rad-<table>-<option>-<form|etat|code>.prg   (option : saisir, voir, trouver, editer)
&&   rad-<table>-crud-code.prg                   (accès aux données de la table)
&&   rad-<mère>-<fille>-<option>-….prg            (options d'une table fille)
&&   rad-menu-form.prg, rad-menu-code.prg, rad-commun-code.prg
&& RAD_OUVRE() ou RAD_OUVRE(chemin de la base) affiche la fenêtre principale (un menu
&& par table). Les choix sont gardés dans RAD/rad-config.json.
&&
&& Même fichier pour l'atelier Lexis+ et pour wdlexis+ (où il est embarqué et tourne
&& dans son propre interpréteur). Entrée : CR_OUVRIR(chemin, sombre, dossier, @rappel).

procedure CR_OUVRIR(chemin, sombre, dossier, rappel)
  globale crad, crui
  si crui = nul
    crui = paquet("interface")
  finsi
  si crad = nul ou crad.fen = nul
    CR_FENETRE(sombre = vrai, sisinon(dossier = nul, "", dossier))
  sinon
    si dossier <> nul et dossier <> ""
      crad.dossier = dossier
    finsi
  finsi
  si rappel <> nul
    crad.rappel = rappel
  finsi
  si chemin = nul ou chemin = ""
    CR_CHOISIR_BASE(nul)
  sinon
    CR_ANALYSER_BASE(chemin)
  finsi
  si crad <> nul et crad.fen <> nul
    crad.fen:premierplan()
  finsi
retourner

fonction CR_OPTIONS()
retourner {"saisir", "voir", "trouver", "editer"}

fonction CR_OPTION_LIBELLE(o)
  faire cas
  cas o = "saisir"
    retourner "Saisir"
  cas o = "voir"
    retourner "Voir"
  cas o = "trouver"
    retourner "Trouver"
  fincas
retourner "Éditer"

&& ------------------------------------------------------------------ fenêtre

procedure CR_FENETRE(sombre, dossier)
  globale crad
  crad = {fen = nul, dossier = dossier, sombre = sombre, chemin = "", alias = "", n = 0, objets = {}, ;
          parnom = {}, noeuds = {}, lignes = {}, modifie = faux, rappel = nul, selecteur = nul, choix = nul}
  locale ui = crui
  locale f = ui.fenetre{titre = "Concepteur RAD", largeur = 1280, hauteur = 800, disposition = "bordure", ;
                        sombre = sombre, densite = "compacte"}
  crad.fen = f
  f.surfermeture = @CR_FERMETURE
  && barre d'outils
  locale b = f:ajouter(ui.rangee())
  b.ancrage = "haut"
  b.espacement = 2
  CR_OUTIL(b, "ouvrir", "Base…", "Choisir la base DuckDB à analyser", @CR_CHOISIR_BASE)
  CR_OUTIL(b, "actualiser", "Analyser", "Analyser de nouveau la base", @CR_REANALYSER)
  CR_ESPACE(b, 12)
  CR_OUTIL(b, "", "Ajouter ›", "Ajouter la table ou la vue sélectionnée dans l'analyse (double-clic)", @CR_AJOUTER)
  CR_OUTIL(b, "", "Tout ajouter", "Ajouter toutes les tables (avec leurs tables filles)", @CR_TOUT_AJOUTER)
  CR_OUTIL(b, "", "Retirer", "Retirer la ligne sélectionnée de la grille", @CR_RETIRER)
  CR_ESPACE(b, nul)
  crad.lblbase = b:ajouter(ui.etiquette(""))
  crad.lblbase.couleur = "#9CA3AF"
  && pied : état, Annuler, Générer
  locale p = f:ajouter(ui.rangee())
  p.ancrage = "bas"
  crad.etat = p:ajouter(ui.etiquette("Choisissez une base DuckDB."))
  crad.etat.poids = 1
  locale ba = p:ajouter(ui.bouton("Annuler", {annuler = vrai}))
  ba.infobulle = "Abandonne les modifications et ferme le concepteur"
  ba.surclic = @CR_ANNULER
  crad.btngen = p:ajouter(ui.bouton("Générer", {defaut = vrai}))
  crad.btngen.infobulle = "Génère les formulaires, les états et le code dans le dossier RAD du projet"
  crad.btngen.surclic = @CR_GENERER
  && gauche : analyse ; droite : objets retenus et options
  locale sep = f:ajouter(ui.separateur{vertical = vrai, position = 0.34})
  sep.ancrage = "centre"
  locale g = sep:ajouter(ui.conteneur("bordure"))
  crad.resume = g:ajouter(ui.etiquette(""))
  crad.resume.ancrage = "haut"
  locale sg = g:ajouter(ui.separateur{vertical = faux, position = 0.68})
  sg.ancrage = "centre"
  crad.arbre = sg:ajouter(ui.arbre())
  crad.arbre.surselection = @CR_ARBRE_CHOIX
  crad.arbre.surdoubleclic = @CR_AJOUTER
  crad.fiche = sg:ajouter(ui.markdown("Choisissez une base DuckDB (**Base…**)."))
  locale d = sep:ajouter(ui.conteneur("bordure"))
  locale t = d:ajouter(ui.etiquette("Objets retenus : cochez les options ; « * » choisit les champs de chaque option " + ;
                                    "(une table mère amène ses tables filles, affichées sous ses champs)."))
  t.ancrage = "haut"
  locale gr = d:ajouter(ui.grille())
  gr.ancrage = "centre"
  crad.grille = gr
  locale co = gr:ajoutercolonne{nom = "id", titre = "id", largeur = 10}
  co.visible = faux
  gr:ajoutercolonne{nom = "objet", titre = "Table / vue", largeur = 230}
  pour chaque o dans CR_OPTIONS()
    gr:ajoutercolonne{nom = o, titre = CR_OPTION_LIBELLE(o), largeur = 74, genre = "case"}
    gr:ajoutercolonne{nom = o + "_champs", titre = "*", largeur = 56, genre = "bouton"}
  suivant
  gr:fixermodifiable(vrai)
  gr:fixermodecolonne("id", "lecture")
  gr:fixermodecolonne("objet", "lecture")
  gr.surchangement = @CR_GRILLE_COCHE
  gr.surclic = @CR_GRILLE_CLIC
retourner

fonction CR_OUTIL(barre, icone, libelle, bulle, proc)
  locale bt = nul
  si icone = ""
    bt = barre:ajouter(crui.bouton(libelle, {plat = vrai}))
    bt.infobulle = bulle
  sinon
    bt = barre:ajouter(crui.bouton(libelle, {icone = icone, bulle = bulle}))
  finsi
  bt.surclic = proc
retourner bt

procedure CR_ESPACE(barre, largeur)
  locale e = barre:ajouter(crui.etiquette(""))
  si largeur = nul
    e.poids = 1
  sinon
    e.largeurfixe = largeur
  finsi
retourner

procedure CR_STATUT(t)
  si crad <> nul et crad.etat <> nul
    crad.etat.libelle = t
  finsi
retourner

procedure CR_FERMETURE(ev)
  globale crad
  CR_DETACHER()
  si crad <> nul
    crad.fen = nul
    si crad.selecteur <> nul
      essayer
        crad.selecteur.fen:fermer()
      capturer e
      finessayer
    finsi
  finsi
retourner

procedure CR_ANNULER(ev)
  && abandonne les choix (rien n'est enregistré) et ferme
  si crad.modifie
    si non crui.confirmer("Abandonner les modifications du concepteur RAD ?", "question")
      retourner
    finsi
  finsi
  locale f = crad.fen
  CR_FERMETURE(nul)
  f:fermer()
retourner

&& ------------------------------------------------------------------ base et analyse

procedure CR_CHOISIR_BASE(ev)
  locale p = crui.ouvrirfichier{titre = "Base DuckDB pour le concepteur RAD", dossier = crad.dossier, ;
                                filtre = "Bases DuckDB|*.duckdb;*.db;*.ddb|Tous les fichiers|*"}
  si p <> nul
    si crad.modifie et crad.chemin <> "" et p <> crad.chemin
      si non crui.confirmer("Abandonner les choix faits pour « " + fichier.nom(crad.chemin) + " » ?", "question")
        retourner
      finsi
    finsi
    CR_ANALYSER_BASE(p)
  finsi
  si crad.fen <> nul
    crad.fen:premierplan()
  finsi
retourner

procedure CR_REANALYSER(ev)
  si crad.chemin = ""
    CR_CHOISIR_BASE(nul)
    retourner
  finsi
  CR_ANALYSER_BASE(crad.chemin)
retourner

fonction CR_LIT(v)
retourner "'" + remplacertexte(chaine(v), "'", "''") + "'"

fonction CR_ID(n)
retourner car(34) + remplacertexte(chaine(n), car(34), car(34) + car(34)) + car(34)

procedure CR_DETACHER
  si crad = nul ou crad.alias = ""
    retourner
  finsi
  essayer
    requete("DETACH " + crad.alias)
  capturer e
  finessayer
  crad.alias = ""
retourner

procedure CR_ANALYSER_BASE(chemin)
  && la base est attachée en lecture seule à une base DuckDB en mémoire
  locale garder = crad.chemin = chemin
  CR_DETACHER()
  si base() = ""
    ouvrirbase(":memoire:")
  finsi
  crad.n += 1
  locale al = "rad" + entier(systeme.horloge() * 10) % 100000 + "_" + crad.n
  essayer
    requete("ATTACH " + CR_LIT(chemin) + " AS " + al + " (READ_ONLY)")
  capturer e
    crui.alerte("Ouverture impossible de « " + fichier.nom(chemin) + " » :" + car(10) + e, "stop", "Concepteur RAD")
    retourner
  finessayer
  crad.alias = al
  crad.chemin = chemin
  crad.fen.titre = "Concepteur RAD - " + fichier.nom(chemin)
  crad.lblbase.libelle = chemin
  locale t0 = systeme.horloge()
  CR_CATALOGUE()
  CR_ARBRE()
  si non garder
    crad.lignes = {}
    crad.modifie = faux
    CR_CONFIG_LIRE()
  sinon
    CR_LIGNES_RELIER()
  finsi
  CR_GRILLE_REMPLIR()
  CR_STATUT("Analyse terminée en " + arrondi((systeme.horloge() - t0) * 1000) + " ms : ajoutez des tables ou des vues " + ;
            "(double-clic dans l'arbre, Ajouter ›, Tout ajouter), puis Générer.")
retourner

fonction CR_CLE_SQL(nom)
  && clef d'une colonne dans les lignes renvoyées par requete() (majuscules, sans accents)
  pour chaque k, v dans requete("select 1 as " + CR_ID(nom))[1]
    retourner k
  suivant
retourner majuscule(nom)

fonction CR_GENRE(ty)
  && genre de saisie d'un type DuckDB
  locale t = majuscule(ty)
  si "[]" $ t ou commencepar(t, "STRUCT") ou commencepar(t, "MAP") ou commencepar(t, "UNION") ou t = "BLOB" ;
     ou commencepar(t, "LIST")
    retourner "complexe"
  finsi
  si t = "BOOLEAN"
    retourner "logique"
  finsi
  si contient({"TINYINT", "SMALLINT", "INTEGER", "BIGINT", "HUGEINT", "UTINYINT", "USMALLINT", "UINTEGER", ;
               "UBIGINT", "UHUGEINT"}, t)
    retourner "entier"
  finsi
  si commencepar(t, "DECIMAL") ou contient({"DOUBLE", "FLOAT", "REAL"}, t)
    retourner "decimal"
  finsi
  si t = "DATE"
    retourner "date"
  finsi
  si commencepar(t, "TIMESTAMP") ou commencepar(t, "TIME")
    retourner "horodatage"
  finsi
retourner "texte"

fonction CR_LISTE(t)
  si t = nul ou t = ""
    retourner {}
  finsi
retourner decouper(t, "|")

procedure CR_CATALOGUE
  && tables, vues, colonnes, clés primaires et étrangères ; relations 1.n
  locale a = CR_LIT(crad.alias)
  crad.objets = {}
  crad.parnom = {}
  pour chaque r dans requete("select schema_name as s, table_name as t, estimated_size as n, coalesce(comment, '') as c " + ;
                             "from duckdb_tables() where database_name = " + a + " and not internal and not temporary order by 1, 2")
    locale o = {schema = r.S, nom = r.T, genre = "table", lignes = r.N, commentaire = r.C, colonnes = {}, pk = {}, ;
                fks = {}, enfants = {}}
    inserer(crad.objets, o)
    crad.parnom[r.S + "." + r.T] = o
  suivant
  pour chaque r dans requete("select schema_name as s, view_name as v, coalesce(comment, '') as c from duckdb_views() " + ;
                             "where database_name = " + a + " and not internal and not temporary order by 1, 2")
    locale o = {schema = r.S, nom = r.V, genre = "vue", lignes = nul, commentaire = r.C, colonnes = {}, pk = {}, ;
                fks = {}, enfants = {}}
    inserer(crad.objets, o)
    crad.parnom[r.S + "." + r.V] = o
  suivant
  pour chaque r dans requete("select schema_name as s, table_name as t, column_name as c, data_type as ty, is_nullable as nl, " + ;
                             "column_default as d, coalesce(comment, '') as cm from duckdb_columns() where database_name = " + a + ;
                             " and not internal order by schema_name, table_name, column_index")
    locale o = crad.parnom[r.S + "." + r.T]
    si o <> nul
      inserer(o.colonnes, {nom = r.C, cle = CR_CLE_SQL(r.C), type = r.TY, genre = CR_GENRE(r.TY), ;
                           requis = non r.NL, auto = r.D <> nul, pk = faux, commentaire = r.CM, fk = nul})
    finsi
  suivant
  pour chaque r dans requete("select schema_name as s, table_name as t, constraint_type as ty, " + ;
                             "array_to_string(constraint_column_names, '|') as cols, coalesce(referenced_table, '') as rt, " + ;
                             "array_to_string(referenced_column_names, '|') as rc from duckdb_constraints() " + ;
                             "where database_name = " + a + " and constraint_type in ('PRIMARY KEY', 'FOREIGN KEY')")
    locale o = crad.parnom[r.S + "." + r.T]
    si o = nul
      boucler
    finsi
    locale cols = CR_LISTE(r.COLS)
    si r.TY = "PRIMARY KEY"
      o.pk = cols
      pour chaque c dans o.colonnes
        si contient(cols, c.nom)
          c.pk = vrai
        finsi
      suivant
    sinon
      inserer(o.fks, {colonnes = cols, schema = r.S, table = r.RT, refs = CR_LISTE(r.RC)})
    finsi
  suivant
  && relations : chaque clé étrangère fait de la table une fille de la table référencée
  crad.relations = 0
  pour chaque o dans crad.objets
    pour chaque fk dans o.fks
      locale m = crad.parnom[fk.schema + "." + fk.table]
      si m = nul
        pour chaque x dans crad.objets
          si x.nom = fk.table et x.genre = "table"
            m = x
          finsi
        suivant
      finsi
      si m <> nul
        si #fk.refs = 0
          fk.refs = m.pk
        finsi
        fk.mere = m
        inserer(m.enfants, {table = o, colonnes = fk.colonnes, refs = fk.refs})
        crad.relations += 1
        si #fk.colonnes = 1
          pour chaque c dans o.colonnes
            si c.nom = fk.colonnes[1]
              c.fk = fk
            finsi
          suivant
        finsi
      finsi
    suivant
  suivant
retourner

fonction CR_NOM_AFFICHE(o)
  si o.schema = "main"
    retourner o.nom
  finsi
retourner o.schema + "." + o.nom

fonction CR_FK_TEXTE(o, fk)
retourner CR_NOM_AFFICHE(o) + " (" + joindre(fk.colonnes, ", ") + ") → " + CR_NOM_AFFICHE(fk.mere) + ;
       " (" + joindre(fk.refs, ", ") + ")"

procedure CR_NOEUD(chemin, info, icone, couleur)
  crad.arbre:ajouter(chemin)
  crad.noeuds[joindre(chemin, crui.sep)] = info
  si icone <> nul
    crad.arbre:icone(chemin, icone, couleur)
  finsi
retourner

procedure CR_ARBRE
  crad.arbre:vider()
  crad.noeuds = {}
  locale nt = 0, nv = 0, nc = 0
  pour chaque o dans crad.objets
    si o.genre = "table"
      nt += 1
    sinon
      nv += 1
    finsi
    nc += #o.colonnes
  suivant
  locale gt = "Tables (" + nt + ")"
  CR_NOEUD({gt}, {genre = "groupe"}, "sql", "#3B82F6")
  locale gv = "Vues (" + nv + ")"
  CR_NOEUD({gv}, {genre = "groupe"}, "sql", "#14B8A6")
  locale gr = "Relations 1.n (" + crad.relations + ")"
  CR_NOEUD({gr}, {genre = "groupe"}, "sql", "#A855F7")
  pour chaque o dans crad.objets
    locale g = sisinon(o.genre = "table", gt, gv)
    locale lib = CR_NOM_AFFICHE(o) + "  (" + #o.colonnes + " champs" + ;
                 sisinon(o.lignes = nul, "", ", ~" + o.lignes + " lignes") + ")"
    CR_NOEUD({g, lib}, o, sisinon(o.genre = "table", "texte", "code"), sisinon(o.genre = "table", "#3B82F6", "#14B8A6"))
    locale gc = "Champs"
    CR_NOEUD({g, lib, gc}, o, nul, nul)
    pour chaque c dans o.colonnes
      locale m = ""
      si c.pk
        m = m + "  · clé"
      finsi
      si c.requis et non c.pk
        m = m + "  · requis"
      finsi
      si c.auto
        m = m + "  · défaut"
      finsi
      si c.fk <> nul
        m = m + "  → " + CR_NOM_AFFICHE(c.fk.mere)
      finsi
      CR_NOEUD({g, lib, gc, c.nom + "  " + minuscule(c.type) + m}, o, nul, nul)
    suivant
    si #o.fks > 0 ou #o.enfants > 0
      locale grl = "Relations"
      CR_NOEUD({g, lib, grl}, o, nul, nul)
      pour chaque fk dans o.fks
        si fk.mere <> nul
          CR_NOEUD({g, lib, grl, "mère : " + CR_NOM_AFFICHE(fk.mere) + " (" + joindre(fk.colonnes, ", ") + ")"}, ;
                   fk.mere, nul, nul)
        finsi
      suivant
      pour chaque e dans o.enfants
        CR_NOEUD({g, lib, grl, "fille (1.n) : " + CR_NOM_AFFICHE(e.table) + " (" + joindre(e.colonnes, ", ") + ")"}, ;
                 e.table, nul, nul)
      suivant
    finsi
  suivant
  pour chaque o dans crad.objets
    pour chaque fk dans o.fks
      si fk.mere <> nul
        CR_NOEUD({gr, CR_FK_TEXTE(o, fk)}, fk.mere, "suivant", "#A855F7")
      finsi
    suivant
  suivant
  crad.arbre:deplier(gt)
  crad.resume.libelle = fichier.nom(crad.chemin) + " : " + nt + " table(s), " + nv + " vue(s), " + nc + ;
                        " champ(s), " + crad.relations + " relation(s)"
  crad.fiche.valeur = CR_FICHE_BASE()
retourner

fonction CR_FICHE_BASE()
  locale l = {"**" + fichier.nom(crad.chemin) + "**", "", crad.resume.libelle, "", ;
              "Double-clic sur une table ou une vue : elle est ajoutée à la grille, avec ses tables filles " + ;
              "(relations 1.n). **Tout ajouter** reprend toutes les tables."}
retourner joindre(l, car(10))

procedure CR_ARBRE_CHOIX(ev)
  si ev = nul ou ev.texte = nul
    retourner
  finsi
  locale o = crad.noeuds[ev.texte]
  si o = nul ou o.genre = "groupe"
    crad.choix = nul
    crad.fiche.valeur = CR_FICHE_BASE()
    retourner
  finsi
  crad.choix = o
  crad.fiche.valeur = CR_FICHE_OBJET(o)
retourner

fonction CR_FICHE_OBJET(o)
  locale l = {"**" + CR_NOM_AFFICHE(o) + "** (" + sisinon(o.genre = "table", "table", "vue") + ")", ""}
  si o.commentaire <> ""
    inserer(l, o.commentaire)
    inserer(l, "")
  finsi
  si o.genre = "table"
    inserer(l, "Clé : " + sisinon(#o.pk = 0, "aucune (rowid)", joindre(o.pk, ", ")))
    inserer(l, "")
  finsi
  pour chaque fk dans o.fks
    si fk.mere <> nul
      inserer(l, "- mère : " + CR_NOM_AFFICHE(fk.mere) + " par " + joindre(fk.colonnes, ", "))
    finsi
  suivant
  pour chaque e dans o.enfants
    inserer(l, "- fille (1.n) : " + CR_NOM_AFFICHE(e.table) + " par " + joindre(e.colonnes, ", "))
  suivant
  si o.genre = "vue"
    inserer(l, "Une vue se consulte, se recherche et s'édite (pas de saisie).")
  finsi
retourner joindre(l, car(10))

fonction CR_OBJET_CHOISI()
retourner crad.choix

&& ------------------------------------------------------------------ objets retenus

fonction CR_NOUVELLE_LIGNE(o, mere, relation)
  locale l = {objet = o, mere = mere, relation = relation, options = {}, champs = {}, enfants = {}}
  pour chaque op dans CR_OPTIONS()
    l.options[majuscule(op)] = non (op = "saisir" et o.genre = "vue")
    locale noms = {}
    pour chaque c dans o.colonnes
      inserer(noms, c.nom)
    suivant
    l.champs[majuscule(op)] = noms
  suivant
retourner l

fonction CR_LIGNE_DE(o)
  pour chaque l dans crad.lignes
    si l.objet = o
      retourner l
    finsi
  suivant
retourner nul

fonction CR_AJOUTER_OBJET(o)
  && ligne de l'objet (et de ses filles) ; faux s'il y est déjà
  si CR_LIGNE_DE(o) <> nul
    retourner faux
  finsi
  locale l = CR_NOUVELLE_LIGNE(o, nul, nul)
  pour chaque e dans o.enfants
    inserer(l.enfants, CR_NOUVELLE_LIGNE(e.table, l, e))
  suivant
  inserer(crad.lignes, l)
  crad.modifie = vrai
retourner vrai

procedure CR_AJOUTER(ev)
  si ev <> nul et ev.texte <> nul et ev.texte <> "" et crad.noeuds[ev.texte] <> nul
    CR_ARBRE_CHOIX(ev)               && double-clic dans l'arbre
  finsi
  locale o = CR_OBJET_CHOISI()
  si o = nul
    CR_STATUT("Sélectionnez une table ou une vue dans l'analyse.")
    retourner
  finsi
  si non CR_AJOUTER_OBJET(o)
    CR_STATUT("« " + CR_NOM_AFFICHE(o) + " » est déjà dans la grille.")
    retourner
  finsi
  CR_GRILLE_REMPLIR()
  CR_STATUT("« " + CR_NOM_AFFICHE(o) + " » ajoutée" + sisinon(#o.enfants > 0, " avec " + #o.enfants + " table(s) fille(s)", "") + ".")
retourner

procedure CR_TOUT_AJOUTER(ev)
  locale n = 0
  pour chaque o dans crad.objets
    si o.genre = "table" et CR_AJOUTER_OBJET(o)
      n += 1
    finsi
  suivant
  CR_GRILLE_REMPLIR()
  CR_STATUT(n + " table(s) ajoutée(s).")
retourner

fonction CR_LIGNES_PLATES()
  && lignes de la grille : chaque table puis ses filles
  locale t = {}
  pour chaque l dans crad.lignes
    inserer(t, l)
    pour chaque e dans l.enfants
      inserer(t, e)
    suivant
  suivant
retourner t

procedure CR_RETIRER(ev)
  locale i = crad.grille:selection()
  locale t = CR_LIGNES_PLATES()
  si i = nul ou i < 1 ou i > #t
    CR_STATUT("Sélectionnez une ligne de la grille.")
    retourner
  finsi
  locale l = t[i]
  si l.mere = nul
    pour k = 1 a #crad.lignes
      si crad.lignes[k] = l
        retirer(crad.lignes, k)
        sortir
      finsi
    suivant
  sinon
    pour k = 1 a #l.mere.enfants
      si l.mere.enfants[k] = l
        retirer(l.mere.enfants, k)
        sortir
      finsi
    suivant
  finsi
  crad.modifie = vrai
  CR_GRILLE_REMPLIR()
  CR_STATUT("« " + CR_NOM_AFFICHE(l.objet) + " » retirée.")
retourner

fonction CR_BOUTON_CHAMPS(l, op)
  && « * » : tous les champs ; sinon « retenus/total »
  si #l.champs[majuscule(op)] = #l.objet.colonnes
    retourner "*"
  finsi
retourner #l.champs[majuscule(op)] + "/" + #l.objet.colonnes

procedure CR_GRILLE_REMPLIR
  locale rangs = {}
  locale n = 0
  pour chaque l dans CR_LIGNES_PLATES()
    n += 1
    locale nom = CR_NOM_AFFICHE(l.objet)
    si l.mere <> nul
      nom = "      ↳ " + nom + "  (" + joindre(l.relation.colonnes, ", ") + ")"
    sinonsi l.objet.genre = "vue"
      nom = nom + "  (vue)"
    finsi
    locale r = {chaine(n), nom}
    pour chaque op dans CR_OPTIONS()
      inserer(r, sisinon(l.options[majuscule(op)], "1", "0"))
      inserer(r, CR_BOUTON_CHAMPS(l, op))
    suivant
    inserer(rangs, r)
  suivant
  crad.grille:remplacerlignes(rangs)
retourner

fonction CR_COLONNE_OPTION(col)
  && colonne de la grille (2 + 2 par option) -> {option, bouton}
  pour k = 1 a 4
    si col = 1 + 2 * k
      retourner {option = CR_OPTIONS()[k], bouton = faux}
    finsi
    si col = 2 + 2 * k
      retourner {option = CR_OPTIONS()[k], bouton = vrai}
    finsi
  suivant
retourner nul

procedure CR_GRILLE_COCHE(ev)
  && case d'une option cochée ou décochée
  si ev.index = nul ou ev.index < 1 ou ev.colonne = nul
    retourner
  finsi
  locale t = CR_LIGNES_PLATES()
  si ev.index > #t
    retourner
  finsi
  locale l = t[ev.index]
  locale c = CR_COLONNE_OPTION(ev.colonne)
  si c = nul ou c.bouton
    retourner
  finsi
  locale v = ev.texte = "1"
  si v et c.option = "saisir" et l.objet.genre = "vue"
    crad.grille:fixercellule(ev.index, ev.colonne, "0")
    CR_STATUT("Une vue ne se saisit pas : consultation, recherche et édition seulement.")
    retourner
  finsi
  l.options[majuscule(c.option)] = v
  crad.modifie = vrai
retourner

procedure CR_GRILLE_CLIC(ev)
  && bouton « * » : sélecteur des champs de l'option
  si ev.index = nul ou ev.index < 1 ou ev.colonne = nul
    retourner
  finsi
  locale c = CR_COLONNE_OPTION(ev.colonne)
  si c = nul ou non c.bouton
    retourner
  finsi
  locale t = CR_LIGNES_PLATES()
  si ev.index > #t
    retourner
  finsi
  CR_SELECTEUR(t[ev.index], c.option, ev.index, ev.colonne)
retourner

&& ------------------------------------------------------------------ sélecteur de champs

procedure CR_SELECTEUR(l, op, ligne, colonne)
  globale crad
  si crad.selecteur <> nul
    essayer
      crad.selecteur.fen:fermer()
    capturer e
    finessayer
  finsi
  locale ui = crui
  locale noms = {}
  pour chaque c dans l.objet.colonnes
    inserer(noms, c.nom + "   (" + minuscule(c.type) + sisinon(c.pk, ", clé", "") + ;
                  sisinon(c.requis et non c.auto et non c.pk, ", requis", "") + ")")
  suivant
  locale h = min(720, 190 + 30 * #noms)
  locale f = ui.fenetre{titre = "Champs - " + CR_NOM_AFFICHE(l.objet) + " - " + CR_OPTION_LIBELLE(op), largeur = 460, ;
                        hauteur = h, disposition = "bordure", sombre = crad.sombre, densite = "compacte", ;
                        parent = crad.fen, modale = vrai}
  locale s = {fen = f, ligne = l, option = op, gl = ligne, gc = colonne}
  crad.selecteur = s
  locale t = f:ajouter(ui.etiquette("Champs de « " + CR_NOM_AFFICHE(l.objet) + " » retenus pour « " + ;
                                    CR_OPTION_LIBELLE(op) + " » :"))
  t.ancrage = "haut"
  locale pn = f:ajouter(ui.panneau{disposition = "vertical", defilement = "automatique"})
  pn.ancrage = "centre"
  s.cases = pn:ajouter(ui.cases(noms))
  pour k = 1 a #l.objet.colonnes
    s.cases:cocher(k, contient(l.champs[majuscule(op)], l.objet.colonnes[k].nom))
  suivant
  locale p = f:ajouter(ui.rangee())
  p.ancrage = "bas"
  locale b1 = p:ajouter(ui.bouton("Tout"))
  b1.surclic = @CR_SEL_TOUT
  locale b2 = p:ajouter(ui.bouton("Aucun"))
  b2.surclic = @CR_SEL_AUCUN
  s.etat = p:ajouter(ui.etiquette(""))
  s.etat.poids = 1
  locale b3 = p:ajouter(ui.bouton("Annuler", {annuler = vrai}))
  b3.surclic = @CR_SEL_FERMER
  locale b4 = p:ajouter(ui.bouton("OK", {defaut = vrai}))
  b4.surclic = @CR_SEL_OK
  f.surfermeture = @CR_SEL_FERMETURE
  f:premierplan()
retourner

procedure CR_SEL_COCHER(v)
  locale s = crad.selecteur
  pour k = 1 a #s.ligne.objet.colonnes
    s.cases:cocher(k, v)
  suivant
retourner

procedure CR_SEL_TOUT(ev)
  CR_SEL_COCHER(vrai)
retourner

procedure CR_SEL_AUCUN(ev)
  CR_SEL_COCHER(faux)
retourner

procedure CR_SEL_OK(ev)
  locale s = crad.selecteur
  locale noms = {}
  pour k = 1 a #s.ligne.objet.colonnes
    si s.cases:coche(k)
      inserer(noms, s.ligne.objet.colonnes[k].nom)
    finsi
  suivant
  si #noms = 0
    s.etat.libelle = "Cochez au moins un champ."
    retourner
  finsi
  s.ligne.champs[majuscule(s.option)] = noms
  crad.modifie = vrai
  crad.grille:fixercellule(s.gl, s.gc, CR_BOUTON_CHAMPS(s.ligne, s.option))
  CR_SEL_FERMER(nul)
retourner

procedure CR_SEL_FERMER(ev)
  locale s = crad.selecteur
  crad.selecteur = nul
  si s <> nul
    s.fen:fermer()
  finsi
retourner

procedure CR_SEL_FERMETURE(ev)
  crad.selecteur = nul
retourner

&& ------------------------------------------------------------------ choix enregistrés

fonction CR_DOSSIER_RAD()
retourner fichier.joindre(sisinon(crad.dossier = "", fichier.dossier(crad.chemin), crad.dossier), "RAD")

fonction CR_FICHIER_CONFIG()
retourner fichier.joindre(CR_DOSSIER_RAD(), "rad-config.json")

procedure CR_CONFIG_ECRIRE
  locale t = {base = crad.chemin, lignes = {}}
  pour chaque l dans CR_LIGNES_PLATES()
    locale r = {objet = l.objet.schema + "." + l.objet.nom, mere = "", colonnes = "", options = {}, champs = {}}
    si l.mere <> nul
      r.mere = l.mere.objet.schema + "." + l.mere.objet.nom
      r.colonnes = joindre(l.relation.colonnes, "|")
    finsi
    pour chaque op dans CR_OPTIONS()
      r.options[majuscule(op)] = l.options[majuscule(op)]
      r.champs[majuscule(op)] = l.champs[majuscule(op)]
    suivant
    inserer(t.lignes, r)
  suivant
  fichier.ecrire(CR_FICHIER_CONFIG(), json(t))
retourner

procedure CR_CONFIG_LIRE
  && reprend les choix de la dernière génération pour cette base
  locale p = CR_FICHIER_CONFIG()
  si non fichier.existe(p)
    retourner
  finsi
  locale t = nul
  essayer
    t = dejson(fichier.lire(p))
  capturer e
    retourner
  finessayer
  si t = nul ou t.lignes = nul
    retourner
  finsi
  pour chaque r dans t.lignes
    locale o = crad.parnom[r.objet]
    si o = nul
      boucler
    finsi
    locale l = nul
    si r.mere = ""
      CR_AJOUTER_OBJET(o)
      l = CR_LIGNE_DE(o)
    sinon
      locale m = CR_LIGNE_DE(crad.parnom[r.mere])
      si m <> nul
        pour chaque e dans m.enfants
          si e.objet = o et joindre(e.relation.colonnes, "|") = r.colonnes
            l = e
          finsi
        suivant
      finsi
    finsi
    si l = nul
      boucler
    finsi
    pour chaque op dans CR_OPTIONS()
      && clefs relues en majuscules (dejson)
      l.options[majuscule(op)] = r.options[majuscule(op)] = vrai et non (op = "saisir" et o.genre = "vue")
      locale noms = {}
      locale lus = r.champs[majuscule(op)]
      pour chaque c dans o.colonnes
        si lus <> nul et contient(lus, c.nom)
          inserer(noms, c.nom)
        finsi
      suivant
      si #noms > 0
        l.champs[majuscule(op)] = noms
      finsi
    suivant
  suivant
  crad.modifie = faux
  CR_STATUT("Choix de la dernière génération repris (RAD/rad-config.json).")
retourner

procedure CR_LIGNES_RELIER
  && nouvelle analyse de la même base : les lignes retrouvent leurs objets
  locale garde = crad.lignes
  locale etaitmodifie = crad.modifie
  crad.lignes = {}
  pour chaque l dans garde
    locale o = crad.parnom[l.objet.schema + "." + l.objet.nom]
    si o <> nul et CR_AJOUTER_OBJET(o)
      locale n = CR_LIGNE_DE(o)
      CR_LIGNE_REPRENDRE(n, l)
      pour chaque e dans n.enfants
        pour chaque x dans l.enfants
          si x.objet.nom = e.objet.nom et joindre(x.relation.colonnes, "|") = joindre(e.relation.colonnes, "|")
            CR_LIGNE_REPRENDRE(e, x)
          finsi
        suivant
      suivant
    finsi
  suivant
  crad.modifie = etaitmodifie
retourner

procedure CR_LIGNE_REPRENDRE(n, l)
  pour chaque op dans CR_OPTIONS()
    n.options[majuscule(op)] = l.options[majuscule(op)]
    locale noms = {}
    pour chaque c dans n.objet.colonnes
      si contient(l.champs[majuscule(op)], c.nom)
        inserer(noms, c.nom)
      finsi
    suivant
    si #noms > 0
      n.champs[majuscule(op)] = noms
    finsi
  suivant
retourner

&& ================================================================== génération
&&
&& Contextes : une table (ou vue) retenue, ou une table fille vue depuis sa mère
&& (identifiant MERE_FILLE, fichiers rad-mere-fille-…). Pour chaque contexte et chaque
&& option cochée : formulaire (form) et code, ou état (etat) et code. Pour chaque table :
&& le code d'accès aux données (crud). Puis le menu et le moteur commun.

fonction CR_SANS_ACCENTS(s)
  locale de = "àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæÀÂÄÁÃÅÇÉÈÊËÍÌÎÏÑÓÒÔÖÕÚÙÛÜÝŒÆ"
  locale en = {"a", "a", "a", "a", "a", "a", "c", "e", "e", "e", "e", "i", "i", "i", "i", "n", "o", "o", "o", "o", ;
               "o", "u", "u", "u", "u", "y", "y", "oe", "ae", "A", "A", "A", "A", "A", "A", "C", "E", "E", "E", "E", ;
               "I", "I", "I", "I", "N", "O", "O", "O", "O", "O", "U", "U", "U", "U", "Y", "OE", "AE"}
  locale lettres = caracteres(de)
  locale r = ""
  pour chaque ch dans caracteres(s)
    locale k = 0
    pour j = 1 a #lettres
      si lettres[j] = ch
        k = j
        sortir
      finsi
    suivant
    r = r + sisinon(k > 0, en[k], ch)
  suivant
retourner r

fonction CR_SLUG(s)
  && partie de nom de fichier : minuscules, chiffres et « _ »
  locale r = ""
  pour chaque ch dans caracteres(minuscule(CR_SANS_ACCENTS(s)))
    si ch $ "abcdefghijklmnopqrstuvwxyz0123456789_"
      r = r + ch
    sinon
      r = r + "_"
    finsi
  suivant
  si r = ""
    r = "x"
  finsi
retourner r

fonction CR_SLUG_OBJET(o)
  si o.schema = "main"
    retourner CR_SLUG(o.nom)
  finsi
retourner CR_SLUG(o.schema) + "_" + CR_SLUG(o.nom)

fonction CR_IDENT_OBJET(o)
  locale i = majuscule(CR_SLUG_OBJET(o))
  si gauche(i, 1) $ "0123456789"
    i = "T" + i
  finsi
retourner i

fonction CR_LIBELLE(nom)
  locale t = remplacertexte(nom, "_", " ")
retourner majuscule(gauche(t, 1)) + souschaine(t, 2)

fonction CR_Q(s)
  && littéral Lexis entre apostrophes
retourner "'" + remplacertexte(remplacertexte(chaine(s), "\\", "\\\\"), "'", "\\'") + "'"

fonction CR_SQLQ(o)
retourner CR_ID(o.schema) + "." + CR_ID(o.nom)

fonction CR_BOOL(b)
retourner sisinon(b = vrai, "vrai", "faux")

fonction CR_COLONNE(o, nom)
  pour chaque c dans o.colonnes
    si c.nom = nom
      retourner c
    finsi
  suivant
retourner nul

fonction CR_CLE(o)
  && colonnes de la clé (table sans clé primaire : rowid ; vue : aucune)
  si o.genre = "vue"
    retourner {}
  finsi
  si #o.pk > 0
    locale t = {}
    pour chaque n dans o.pk
      locale c = CR_COLONNE(o, n)
      inserer(t, {nom = n, cle = c.cle, sql = CR_ID(n)})
    suivant
    retourner t
  finsi
retourner {{nom = "rowid", cle = "ROWID", sql = "rowid"}}

fonction CR_CLE_SQL_LISTE(o)
  locale t = {}
  pour chaque k dans CR_CLE(o)
    inserer(t, k.sql)
  suivant
retourner joindre(t, ", ")

fonction CR_CLE_OU(o)
  locale t = {}
  pour chaque k dans CR_CLE(o)
    inserer(t, k.sql + " = ?")
  suivant
retourner joindre(t, " and ")

fonction CR_CLE_LISTE_ENR(o, v)
  && « {v['ID'], v['NUM']} »
  locale t = {}
  pour chaque k dans CR_CLE(o)
    inserer(t, v + "[" + CR_Q(k.cle) + "]")
  suivant
retourner "{" + joindre(t, ", ") + "}"

fonction CR_ENTETE(o, fichier_, quoi)
retourner {"&& " + fichier_ + " - " + quoi, ;
           "&& Généré par le concepteur RAD de wdlexis+ (base « " + fichier.nom(crad.chemin) + " ») : " + ;
           "régénéré par [Générer], vos modifications seraient alors perdues.", ""}

procedure CR_AJOUTE(o, txt)
  pour chaque l dans txt
    inserer(o, l)
  suivant
retourner

&& ------------------------------------------------------------------ contextes

fonction CR_CONTEXTES()
  && contextes de génération : tables et vues retenues, puis leurs filles
  locale t = {}
  pour chaque l dans crad.lignes
    locale c = {ligne = l, obj = l.objet, ident = CR_IDENT_OBJET(l.objet), slug = CR_SLUG_OBJET(l.objet), ;
                titre = CR_LIBELLE(l.objet.nom), mere = nul, relation = nul, enfants = {}}
    inserer(t, c)
    pour chaque e dans l.enfants
      locale x = {ligne = e, obj = e.objet, ident = c.ident + "_" + CR_IDENT_OBJET(e.objet), ;
                  slug = c.slug + "-" + CR_SLUG_OBJET(e.objet), titre = CR_LIBELLE(e.objet.nom), mere = c, ;
                  relation = e.relation, enfants = {}}
      si CR_UNE_OPTION(e)
        inserer(c.enfants, x)
      finsi
      inserer(t, x)
    suivant
  suivant
retourner t

fonction CR_UNE_OPTION(l)
  pour chaque op dans CR_OPTIONS()
    si l.options[majuscule(op)]
      retourner vrai
    finsi
  suivant
retourner faux

fonction CR_PROC(ctx, op)
  && procédure d'ouverture d'une option d'un contexte, ou « nul » si non retenue
  si non ctx.ligne.options[majuscule(op)]
    retourner "nul"
  finsi
retourner "@RAD_" + ctx.ident + "_" + majuscule(op)

fonction CR_CHAMPS_OPTION(ctx, op)
  && colonnes retenues pour l'option, dans l'ordre de la table
  locale t = {}
  pour chaque c dans ctx.obj.colonnes
    si contient(ctx.ligne.champs[majuscule(op)], c.nom)
      inserer(t, c)
    finsi
  suivant
retourner t

fonction CR_INDICATION(c)
  faire cas
  cas c.genre = "entier"
    retourner "nombre entier"
  cas c.genre = "decimal"
    retourner "nombre"
  cas c.genre = "date"
    retourner "AAAA-MM-JJ"
  cas c.genre = "horodatage"
    retourner "AAAA-MM-JJ HH:MM:SS"
  cas c.genre = "complexe"
    retourner minuscule(c.type)
  fincas
retourner ""

fonction CR_DESC(ctx, champs, listes)
  && description des champs (table Lexis) pour le moteur commun
  locale t = {}
  pour k = 1 a #champs
    locale c = champs[k]
    locale l = "  {nom = " + CR_Q(c.nom) + ", cle = " + CR_Q(c.cle) + ", libelle = " + CR_Q(CR_LIBELLE(c.nom)) + ;
               ", genre = " + CR_Q(c.genre) + ", requis = " + CR_BOOL(c.requis) + ", auto = " + CR_BOOL(c.auto) + ;
               ", pk = " + CR_BOOL(c.pk)
    si listes et c.fk <> nul et ctx.obj.genre = "table"
      l = l + ", liste = @RAD_" + CR_IDENT_OBJET(ctx.obj) + "_CHOIX_" + majuscule(CR_SLUG(c.nom))
    finsi
    inserer(t, l + "}" + sisinon(k < #champs, ",", ""))
  suivant
retourner t

&& ------------------------------------------------------------------ génération

procedure CR_GENERER(ev)
  si crad.chemin = ""
    CR_STATUT("Choisissez d'abord une base DuckDB.")
    retourner
  finsi
  locale ctxs = CR_CONTEXTES()
  locale n = 0
  locale alertes = {}
  pour chaque c dans ctxs
    pour chaque op dans CR_OPTIONS()
      si c.ligne.options[majuscule(op)]
        n += 2
      finsi
    suivant
    && saisie : colonnes obligatoires sans valeur par défaut non retenues
    si c.ligne.options.saisir
      locale manque = {}
      pour chaque col dans c.obj.colonnes
        si col.requis et non col.auto et non contient(c.ligne.champs.saisir, col.nom)
          si c.relation = nul ou non contient(c.relation.colonnes, col.nom)
            inserer(manque, col.nom)
          finsi
        finsi
      suivant
      si #manque > 0
        inserer(alertes, "- saisie de « " + c.slug + " » : champs obligatoires non retenus (" + joindre(manque, ", ") + ")")
      finsi
    finsi
    si c.mere <> nul et CR_UNE_OPTION(c.ligne) et non c.mere.ligne.options.saisir et non c.mere.ligne.options.voir
      inserer(alertes, "- « " + c.slug + " » : la grille des filles s'affiche dans la saisie ou la fiche de « " + ;
                       c.mere.slug + " », qui ne sont pas retenues")
    finsi
  suivant
  si n = 0
    CR_STATUT("Ajoutez au moins une table et cochez au moins une option.")
    retourner
  finsi
  locale msg = "Générer " + n + " formulaires, états et fichiers de code, plus l'accès aux données, le menu et " + ;
               "le moteur commun, dans " + CR_DOSSIER_RAD() + " ?" + car(10) + car(10) + ;
               "Les fichiers rad-*.prg de ce dossier seront remplacés."
  si #alertes > 0
    msg = msg + car(10) + car(10) + "À noter :" + car(10) + joindre(alertes, car(10))
  finsi
  si non crui.confirmer(msg, "question")
    retourner
  finsi
  locale fichiers = nul
  essayer
    fichiers = CR_ECRIRE_TOUT(ctxs)
  capturer e
    crui.alerte("Génération impossible :" + car(10) + e, "stop", "Concepteur RAD")
    CR_STATUT("Génération impossible : " + e)
    retourner
  finessayer
  CR_CONFIG_ECRIRE()
  crad.modifie = faux
  CR_STATUT(#fichiers + " fichiers générés dans RAD/ : appelez RAD_OUVRE() (ou RAD_OUVRE(chemin)) pour ouvrir l'application.")
  ?? "§rafraichir" + car(10)
  si crad.rappel <> nul
    appeler(crad.rappel)
  finsi
  crui.alerte(#fichiers + " fichiers générés dans " + CR_DOSSIER_RAD() + "." + car(10) + car(10) + ;
              "RAD_OUVRE() affiche la fenêtre principale (un menu par table) sur cette base ; " + ;
              "RAD_OUVRE(chemin) sur une autre base de même structure.", "information", "Concepteur RAD")
retourner

fonction CR_ECRIRE_TOUT(ctxs)
  locale d = CR_DOSSIER_RAD()
  fichier.creerdossier(d)
  && anciens fichiers générés
  pour chaque nom dans fichier.liste(d)
    si commencepar(minuscule(nom), "rad-") et finitpar(minuscule(nom), ".prg")
      fichier.supprimer(fichier.joindre(d, nom))
    finsi
  suivant
  locale ecrits = {}
  locale tables = {}
  pour chaque c dans ctxs
    si non contient(tables, c.obj)
      inserer(tables, c.obj)
    finsi
    si c.ligne.options.saisir
      CR_FICHIER(ecrits, "rad-" + c.slug + "-saisir-form.prg", CR_GEN_FORME(c, "saisir"))
      CR_FICHIER(ecrits, "rad-" + c.slug + "-saisir-code.prg", CR_GEN_FORME_CODE(c, "saisir"))
    finsi
    si c.ligne.options.voir
      CR_FICHIER(ecrits, "rad-" + c.slug + "-voir-form.prg", CR_GEN_FORME(c, "voir"))
      CR_FICHIER(ecrits, "rad-" + c.slug + "-voir-code.prg", CR_GEN_FORME_CODE(c, "voir"))
    finsi
    si c.ligne.options.trouver
      CR_FICHIER(ecrits, "rad-" + c.slug + "-trouver-form.prg", CR_GEN_TROUVER(c))
      CR_FICHIER(ecrits, "rad-" + c.slug + "-trouver-code.prg", CR_GEN_TROUVER_CODE(c))
    finsi
    si c.ligne.options.editer
      CR_FICHIER(ecrits, "rad-" + c.slug + "-editer-etat.prg", CR_GEN_ETAT(c))
      CR_FICHIER(ecrits, "rad-" + c.slug + "-editer-code.prg", CR_GEN_EDITER_CODE(c))
    finsi
  suivant
  pour chaque o dans tables
    CR_FICHIER(ecrits, "rad-" + CR_SLUG_OBJET(o) + "-crud-code.prg", CR_GEN_CRUD(o))
  suivant
  CR_FICHIER(ecrits, "rad-menu-form.prg", CR_GEN_MENU(ctxs))
  CR_FICHIER(ecrits, "rad-menu-code.prg", CR_GEN_MENU_CODE(ctxs))
  CR_FICHIER(ecrits, "rad-commun-code.prg", CR_GEN_COMMUN())
retourner ecrits

procedure CR_FICHIER(ecrits, nom, txt)
  fichier.ecrire(fichier.joindre(CR_DOSSIER_RAD(), nom), joindre(txt, car(10)) + car(10))
  inserer(ecrits, nom)
retourner

&& ------------------------------------------------------------------ accès aux données

fonction CR_GEN_CRUD(o)
  locale id = "RAD_" + CR_IDENT_OBJET(o)
  locale q = CR_SQLQ(o)
  locale f = "rad-" + CR_SLUG_OBJET(o) + "-crud-code.prg"
  locale t = CR_ENTETE(o, f, "accès aux données de " + sisinon(o.genre = "vue", "la vue", "la table") + ;
                     " « " + CR_NOM_AFFICHE(o) + " » (CRUD)")
  locale vue = o.genre = "vue"
  locale rowid = non vue et #o.pk = 0
  locale sel = "select *" + sisinon(rowid, ", rowid", "") + " from " + q
  locale ordre = sisinon(vue, "", " order by " + CR_CLE_SQL_LISTE(o))
  si vue
    CR_AJOUTE(t, {"&& Vue : en lecture seule ; une « clé » est l'enregistrement lui-même.", ""})
  sinon
    CR_AJOUTE(t, {"&& Clé : " + sisinon(rowid, "rowid (la table n'a pas de clé primaire)", joindre(o.pk, ", ")) + ;
                  ". Une clé est la liste de ses valeurs ({12}) ; un filtre", ;
                  "&& {{col=, cle=, val=}, …} restreint aux enregistrements d'une table mère.", ""})
  finsi
  && clés
  CR_AJOUTE(t, {"fonction " + id + "_CLES(filtre)", ;
                "  && clés des enregistrements, dans l'ordre" + sisinon(vue, "", " de la clé"), ;
                "  locale p = {}"})
  si vue
    CR_AJOUTE(t, {"retourner requete(" + CR_Q(sel) + " + RAD_OU(filtre, p, nul), p)", ""})
  sinon
    CR_AJOUTE(t, {"  locale cles = {}", ;
                  "  pour chaque r dans requete(" + CR_Q("select " + CR_CLE_SQL_LISTE(o) + " from " + q) + ;
                  " + RAD_OU(filtre, p, nul) + " + CR_Q(ordre) + ", p)", ;
                  "    inserer(cles, " + CR_CLE_LISTE_ENR(o, "r") + ")", ;
                  "  suivant", "retourner cles", ""})
  finsi
  && lire
  CR_AJOUTE(t, {"fonction " + id + "_LIRE(cle)", "  && enregistrement d'après sa clé (nul s'il n'existe plus)"})
  si vue
    CR_AJOUTE(t, {"retourner cle", ""})
  sinon
    CR_AJOUTE(t, {"  locale l = requete(" + CR_Q(sel + " where " + CR_CLE_OU(o)) + ", cle)", ;
                  "  si #l = 0", "    retourner nul", "  finsi", "retourner l[1]", ""})
  finsi
  && liste
  CR_AJOUTE(t, {"fonction " + id + "_LISTE(filtre, criteres, limite)", ;
                "  && enregistrements : filtre d'une table mère, critères de recherche {{col=, genre=, texte=}},", ;
                "  && limite (0 ou nul : tous)", ;
                "  locale p = {}", ;
                "  locale sql = " + CR_Q(sel) + " + RAD_OU(filtre, p, criteres) + " + CR_Q(ordre), ;
                "  si limite <> nul et limite > 0", ;
                "    sql = sql + " + CR_Q(" limit ") + " + limite", ;
                "  finsi", ;
                "retourner requete(sql, p)", ""})
  && clé d'un enregistrement
  CR_AJOUTE(t, {"fonction " + id + "_CLE_DE(enr)", "  && clé d'un enregistrement lu par " + id + "_LISTE"})
  si vue
    CR_AJOUTE(t, {"retourner enr", ""})
  sinon
    CR_AJOUTE(t, {"retourner " + CR_CLE_LISTE_ENR(o, "enr"), ""})
  finsi
  si rowid
    && « returning rowid » n'existe pas : la nouvelle ligne est la dernière (nul)
    CR_AJOUTE(t, {"fonction " + id + "_CREER(vals)", ;
                  "  && insère ; valeurs {{col=, val=}, …} (colonne absente : sa valeur par défaut) ;", ;
                  "  && renvoie nul : sans clé primaire, la nouvelle ligne est la dernière (rowid)", ;
                  "  RAD_INSERER(" + CR_Q(q) + ", vals, " + CR_Q("*") + ")", ;
                  "retourner nul", ""})
  finsi
  si non vue
    si non rowid
      CR_AJOUTE(t, {"fonction " + id + "_CREER(vals)", ;
                    "  && insère ; valeurs {{col=, val=}, …} (colonne absente : sa valeur par défaut) ; renvoie la clé", ;
                    "  locale r = RAD_INSERER(" + CR_Q(q) + ", vals, " + CR_Q(CR_CLE_SQL_LISTE(o)) + ")", ;
                    "  si r = nul", "    retourner nul", "  finsi", ;
                    "retourner " + CR_CLE_LISTE_ENR(o, "r"), ""})
    finsi
    CR_AJOUTE(t, {
                  "procedure " + id + "_MODIFIER(cle, vals)", ;
                  "  && met à jour les colonnes données de l'enregistrement", ;
                  "  RAD_METTRE_A_JOUR(" + CR_Q(q) + ", vals, " + CR_Q(CR_CLE_OU(o)) + ", cle)", ;
                  "retourner", "", ;
                  "procedure " + id + "_SUPPRIMER(cle)", ;
                  "  requete(" + CR_Q("delete from " + q + " where " + CR_CLE_OU(o)) + ", cle)", ;
                  "retourner", ""})
    && listes déroulantes des clés étrangères
    pour chaque c dans o.colonnes
      si c.fk <> nul
        locale m = c.fk.mere
        locale ref = c.fk.refs[1]
        locale lib = nul
        pour chaque x dans m.colonnes
          si lib = nul et x.genre = "texte" et non x.pk
            lib = x.nom
          finsi
        suivant
        locale sqlc = "select " + CR_ID(ref) + " as v, " + sisinon(lib = nul, "null", "cast(" + CR_ID(lib) + " as varchar)") + ;
                      " as t from " + CR_SQLQ(m) + " order by " + sisinon(lib = nul, "1", "2, 1") + " limit 5000"
        CR_AJOUTE(t, {"fonction " + id + "_CHOIX_" + majuscule(CR_SLUG(c.nom)) + "()", ;
                      "  && valeurs possibles de « " + c.nom + " » (table " + CR_NOM_AFFICHE(m) + ") : liste déroulante", ;
                      "  locale t = {}", ;
                      "  pour chaque r dans requete(" + CR_Q(sqlc) + ")", ;
                      "    inserer(t, {val = r.V, texte = sisinon(r.T = nul, chaine(r.V), chaine(r.V) + " + ;
                      CR_Q(" · ") + " + r.T)})", ;
                      "  suivant", "retourner t", ""})
      finsi
    suivant
  finsi
retourner t

&& ------------------------------------------------------------------ saisie et fiche

fonction CR_GRILLE_ENFANT_CHAMPS(x, op)
  && colonnes de la grille d'une fille dans la saisie (op saisir) ou la fiche (voir) de sa mère :
  && champs de cette option de la fille (sinon d'une autre), sans ceux de la relation
  locale champs = nul
  pour chaque o dans {op, "saisir", "voir", "trouver", "editer"}
    si champs = nul et x.ligne.options[majuscule(o)]
      champs = CR_CHAMPS_OPTION(x, o)
    finsi
  suivant
  si champs = nul
    champs = CR_CHAMPS_OPTION(x, "voir")
  finsi
  locale t = {}
  pour chaque c dans champs
    si non contient(x.relation.colonnes, c.nom)
      inserer(t, c)
    finsi
  suivant
  si #t = 0
    retourner champs
  finsi
retourner t

fonction CR_ENFANTS_OPTION(c, op)
  && filles affichées dans la saisie (ou la fiche) de c
  locale t = {}
  pour chaque x dans c.enfants
    si op = "saisir" ou x.ligne.options.voir ou x.ligne.options.trouver ou x.ligne.options.editer
      inserer(t, x)
    finsi
  suivant
retourner t

fonction CR_BOUTONS_ENFANT(x, op)
  && boutons sous la grille d'une fille : {{clef, libellé, quoi}}
  locale t = {}
  si op = "saisir" et x.ligne.options.saisir
    inserer(t, {cle = "ajouter", libelle = "Ajouter", quoi = "ajouter"})
    inserer(t, {cle = "saisir", libelle = "Saisir", quoi = "saisir"})
  finsi
  si x.ligne.options.voir
    inserer(t, {cle = "voir", libelle = "Voir", quoi = "voir"})
  finsi
  si x.ligne.options.trouver
    inserer(t, {cle = "trouver", libelle = "Trouver", quoi = "trouver"})
  finsi
  si x.ligne.options.editer
    inserer(t, {cle = "editer", libelle = "Éditer", quoi = "editer"})
  finsi
retourner t

fonction CR_GEN_FORME(c, op)
  locale saisie = op = "saisir"
  locale p = "RAD_" + c.ident + "_" + majuscule(op)
  locale f = "rad-" + c.slug + "-" + op + "-form.prg"
  locale champs = CR_CHAMPS_OPTION(c, op)
  locale enfants = CR_ENFANTS_OPTION(c, op)
  locale titre = c.titre + sisinon(c.mere = nul, "", " de " + minuscule(c.mere.titre)) + sisinon(saisie, " - saisie", " - fiche")
  locale t = CR_ENTETE(c.obj, f, sisinon(saisie, "fenêtre de saisie", "fiche de consultation") + " de « " + ;
                     CR_NOM_AFFICHE(c.obj) + " »" + sisinon(c.mere = nul, "", " (fille de « " + CR_NOM_AFFICHE(c.mere.obj) + " »)"))
  locale h = min(920, 170 + 46 * #champs + 300 * #enfants)
  CR_AJOUTE(t, {"&& Le code de la fenêtre est dans rad-" + c.slug + "-" + op + "-code.prg.", "", ;
                "fonction " + p + "_FORM()", ;
                "  && contrôles de la fenêtre (f.champs[clef du champ], f.enfants[n] : grilles des tables filles)", ;
                "  locale ui = radui", ;
                "  locale f = {champs = {}, enfants = {}}", ;
                "  f.fenetre = ui.fenetre{titre = " + CR_Q(titre) + ", largeur = 900, hauteur = " + h + ;
                ", disposition = " + CR_Q("bordure") + ", densite = " + CR_Q("compacte") + "}", ;
                "  && barre : navigation" + sisinon(saisie, " et actions", ""), ;
                "  locale b = f.fenetre:ajouter(ui.rangee())", ;
                "  b.ancrage = " + CR_Q("haut"), ;
                "  f.premier = b:ajouter(ui.bouton(" + CR_Q("<<") + "))", ;
                "  f.premier.infobulle = " + CR_Q("Premier enregistrement"), ;
                "  f.premier.largeurfixe = 44", ;
                "  f.precedent = b:ajouter(ui.bouton(" + CR_Q("<") + "))", ;
                "  f.precedent.infobulle = " + CR_Q("Enregistrement précédent"), ;
                "  f.precedent.largeurfixe = 44", ;
                "  f.position = b:ajouter(ui.etiquette(" + CR_Q("") + ", " + CR_Q("centre") + "))", ;
                "  f.position.largeurfixe = 90", ;
                "  f.suivant = b:ajouter(ui.bouton(" + CR_Q(">") + "))", ;
                "  f.suivant.infobulle = " + CR_Q("Enregistrement suivant"), ;
                "  f.suivant.largeurfixe = 44", ;
                "  f.dernier = b:ajouter(ui.bouton(" + CR_Q(">>") + "))", ;
                "  f.dernier.infobulle = " + CR_Q("Dernier enregistrement"), ;
                "  f.dernier.largeurfixe = 44"})
  si saisie
    CR_AJOUTE(t, {"  locale e1 = b:ajouter(ui.etiquette(" + CR_Q("") + "))", "  e1.largeurfixe = 16", ;
                  "  f.ajouter = b:ajouter(ui.bouton(" + CR_Q("Ajouter") + "))", ;
                  "  f.modifier = b:ajouter(ui.bouton(" + CR_Q("Modifier") + "))", ;
                  "  f.supprimer = b:ajouter(ui.bouton(" + CR_Q("Supprimer") + "))", ;
                  "  locale e2 = b:ajouter(ui.etiquette(" + CR_Q("") + "))", "  e2.poids = 1", ;
                  "  f.annuler = b:ajouter(ui.bouton(" + CR_Q("Annuler") + "))", ;
                  "  f.enregistrer = b:ajouter(ui.bouton(" + CR_Q("Enregistrer") + ", {defaut = vrai}))"})
  finsi
  CR_AJOUTE(t, {"  && pied : messages", ;
                "  f.etat = f.fenetre:ajouter(ui.etiquette(" + CR_Q("") + "))", ;
                "  f.etat.ancrage = " + CR_Q("bas"), ;
                "  && champs retenus", ;
                "  locale c = f.fenetre:ajouter(ui.panneau{disposition = " + CR_Q("vertical") + ", defilement = " + ;
                CR_Q("automatique") + "})", ;
                "  c.ancrage = " + CR_Q("centre"), ;
                "  locale r = nul", ;
                "  locale l = nul"})
  pour chaque col dans champs
    && une rangée par champ : libellé (largeur fixe) puis contrôle
    CR_AJOUTE(t, {"  r = c:ajouter(ui.rangee())", ;
                  "  l = r:ajouter(ui.etiquette(" + CR_Q(CR_LIBELLE(col.nom) + sisinon(saisie et col.requis et non col.auto, " *", "")) + "))", ;
                  "  l.largeurfixe = 170"})
    faire cas
    cas col.genre = "logique"
      CR_AJOUTE(t, {"  f.champs[" + CR_Q(col.cle) + "] = r:ajouter(ui.cases(" + CR_Q("") + "))"})
    cas col.fk <> nul et c.obj.genre = "table"
      CR_AJOUTE(t, {"  f.champs[" + CR_Q(col.cle) + "] = r:ajouter(ui.combo())"})
    autrement
      CR_AJOUTE(t, {"  f.champs[" + CR_Q(col.cle) + "] = r:ajouter(ui.saisie{indication = " + CR_Q(CR_INDICATION(col)) + "})"})
    fincas
    CR_AJOUTE(t, {"  f.champs[" + CR_Q(col.cle) + "].poids = 1"})
  suivant
  && tables filles
  locale n = 0
  pour chaque x dans enfants
    n += 1
    locale v = "f.enfants[" + n + "]"
    CR_AJOUTE(t, {"  && table fille « " + CR_NOM_AFFICHE(x.obj) + " » (" + joindre(x.relation.colonnes, ", ") + ")", ;
                  "  locale cf" + n + " = c:ajouter(ui.cadre(" + CR_Q(x.titre) + ", " + CR_Q("vertical") + "))", ;
                  "  " + v + " = {cadre = cf" + n + "}", ;
                  "  " + v + ".grille = cf" + n + ":ajouter(ui.grille())", ;
                  "  " + v + ".grille.hauteurfixe = 200"})
    locale k = 0
    pour chaque col dans CR_GRILLE_ENFANT_CHAMPS(x, op)
      k += 1
      CR_AJOUTE(t, {"  " + v + ".grille:ajoutercolonne{nom = " + CR_Q("c" + k) + ", titre = " + CR_Q(CR_LIBELLE(col.nom)) + ;
                    ", largeur = " + sisinon(col.genre = "texte", 160, 100) + "}"})
    suivant
    CR_AJOUTE(t, {"  locale rf" + n + " = cf" + n + ":ajouter(ui.rangee())"})
    pour chaque bt dans CR_BOUTONS_ENFANT(x, op)
      CR_AJOUTE(t, {"  " + v + "." + bt.cle + " = rf" + n + ":ajouter(ui.bouton(" + CR_Q(bt.libelle) + "))"})
    suivant
  suivant
  CR_AJOUTE(t, {"retourner f", ""})
retourner t

fonction CR_GEN_FORME_CODE(c, op)
  locale saisie = op = "saisir"
  locale p = "RAD_" + c.ident + "_" + majuscule(op)
  locale nf = c.ident + "_" + majuscule(op)
  locale crud = "RAD_" + CR_IDENT_OBJET(c.obj)
  locale f = "rad-" + c.slug + "-" + op + "-code.prg"
  locale enfants = CR_ENFANTS_OPTION(c, op)
  locale t = CR_ENTETE(c.obj, f, "code de la " + sisinon(saisie, "fenêtre de saisie", "fiche de consultation") + ;
                     " de « " + CR_NOM_AFFICHE(c.obj) + " »")
  locale fs = "rad.formes[" + CR_Q(nf) + "]"
  CR_AJOUTE(t, {"fonction " + p + "(cle, filtre" + sisinon(saisie, ", nouveau", "") + ")", ;
                "  && ouvre (ou ramène au premier plan) la " + sisinon(saisie, "fenêtre de saisie", "fiche") + ;
                " ; cle : enregistrement affiché (nul : le premier) ;", ;
                "  && filtre : enregistrements d'une table mère" + sisinon(saisie, ", repris à l'ajout ; nouveau = vrai : ajout", ""), ;
                "  RAD_INIT()", ;
                "  locale s = " + fs, ;
                "  si s = nul", ;
                "    locale crud = {cles = @" + crud + "_CLES, lire = @" + crud + "_LIRE" + ;
                sisinon(saisie, ", creer = @" + crud + "_CREER, modifier = @" + crud + "_MODIFIER, supprimer = @" + ;
                        crud + "_SUPPRIMER", "") + "}", ;
                "    s = RAD_FORME_NOUVELLE(" + CR_Q(nf) + ", " + p + "_FORM(), " + p + "_CHAMPS(), crud)", ;
                "    locale f = s.ctl", ;
                "    f.fenetre.surfermeture = @" + p + "_FERMETURE"})
  locale evs = {{"premier", "PREMIER"}, {"precedent", "PRECEDENT"}, {"suivant", "SUIVANT"}, {"dernier", "DERNIER"}}
  si saisie
    CR_AJOUTE(evs, {{"ajouter", "AJOUTER"}, {"modifier", "MODIFIER"}, {"supprimer", "SUPPRIMER"}, ;
                    {"annuler", "ANNULER"}, {"enregistrer", "ENREGISTRER"}})
  finsi
  pour chaque e dans evs
    CR_AJOUTE(t, {"    f." + e[1] + ".surclic = @" + p + "_" + e[2]})
  suivant
  locale n = 0
  pour chaque x dans enfants
    n += 1
    locale v = "f.enfants[" + n + "]"
    locale m = c.obj
    locale clescol = {}
    locale refs = {}
    pour k = 1 a #x.relation.colonnes
      inserer(clescol, CR_Q(CR_COLONNE(x.obj, x.relation.colonnes[k]).cle))
      locale rc = CR_COLONNE(m, x.relation.refs[k])
      inserer(refs, CR_Q(sisinon(rc = nul, majuscule(x.relation.refs[k]), rc.cle)))
    suivant
    locale cols = {}
    pour chaque nomc dans x.relation.colonnes
      inserer(cols, CR_Q(nomc))
    suivant
    locale crx = "RAD_" + CR_IDENT_OBJET(x.obj)
    CR_AJOUTE(t, {"    && table fille « " + CR_NOM_AFFICHE(x.obj) + " » : colonnes, clefs, clefs de la mère, données, fenêtres", ;
                  "    inserer(s.enfants, RAD_ENFANT(" + v + ", " + CR_Q(x.titre) + ", " + p + "_E" + n + "_CHAMPS(), {" + ;
                  joindre(cols, ", ") + "}, {" + joindre(clescol, ", ") + "}, {" + joindre(refs, ", ") + "},", ;
                  "                                 @" + crx + "_LISTE, @" + crx + "_CLE_DE, {saisir = " + ;
                  sisinon(saisie, CR_PROC(x, "saisir"), "nul") + ", voir = " + CR_PROC(x, "voir") + ", trouver = " + ;
                  CR_PROC(x, "trouver") + ", editer = " + CR_PROC(x, "editer") + "}))", ;
                  "    " + v + ".grille.surdoubleclic = @" + p + "_E" + n + "_DOUBLE"})
    pour chaque bt dans CR_BOUTONS_ENFANT(x, op)
      CR_AJOUTE(t, {"    " + v + "." + bt.cle + ".surclic = @" + p + "_E" + n + "_" + majuscule(bt.cle)})
    suivant
  suivant
  CR_AJOUTE(t, {"  finsi", ;
                "  RAD_OUVRIR_FORME(s, cle, filtre, " + sisinon(saisie, "nouveau", "faux") + ")", ;
                "retourner s.ctl", "", ;
                "fonction " + p + "_CHAMPS()", ;
                "  && champs : nom SQL, clef dans les lignes lues, libellé, genre de saisie, contraintes", ;
                "retourner {"})
  CR_AJOUTE(t, CR_DESC(c, CR_CHAMPS_OPTION(c, op), vrai))
  CR_AJOUTE(t, {"}", ""})
  n = 0
  pour chaque x dans enfants
    n += 1
    CR_AJOUTE(t, {"fonction " + p + "_E" + n + "_CHAMPS()", ;
                  "  && colonnes de la grille de « " + CR_NOM_AFFICHE(x.obj) + " »", "retourner {"})
    CR_AJOUTE(t, CR_DESC(x, CR_GRILLE_ENFANT_CHAMPS(x, op), faux))
    CR_AJOUTE(t, {"}", ""})
  suivant
  && gestionnaires
  pour chaque e dans evs
    locale appel = ""
    si contient({"premier", "precedent", "suivant", "dernier"}, e[1])
      appel = "RAD_NAVIGUER(" + fs + ", " + CR_Q(e[1]) + ")"
    sinon
      appel = "RAD_" + e[2] + "(" + fs + ")"
    finsi
    CR_AJOUTE(t, {"procedure " + p + "_" + e[2] + "(ev)", "  " + appel, "retourner", ""})
  suivant
  n = 0
  pour chaque x dans enfants
    n += 1
    pour chaque bt dans CR_BOUTONS_ENFANT(x, op)
      CR_AJOUTE(t, {"procedure " + p + "_E" + n + "_" + majuscule(bt.cle) + "(ev)", ;
                    "  RAD_ENFANT_OUVRIR(" + fs + ", " + n + ", " + CR_Q(bt.quoi) + ")", "retourner", ""})
    suivant
    CR_AJOUTE(t, {"procedure " + p + "_E" + n + "_DOUBLE(ev)", ;
                  "  RAD_ENFANT_OUVRIR(" + fs + ", " + n + ", " + CR_Q("double") + ")", "retourner", ""})
  suivant
  CR_AJOUTE(t, {"procedure " + p + "_FERMETURE(ev)", "  RAD_FORME_FERMEE(" + CR_Q(nf) + ")", "retourner"})
retourner t

&& ------------------------------------------------------------------ recherche

fonction CR_GEN_TROUVER(c)
  locale p = "RAD_" + c.ident + "_TROUVER"
  locale f = "rad-" + c.slug + "-trouver-form.prg"
  locale champs = CR_CHAMPS_OPTION(c, "trouver")
  locale t = CR_ENTETE(c.obj, f, "formulaire de recherche de « " + CR_NOM_AFFICHE(c.obj) + " »")
  locale titre = c.titre + sisinon(c.mere = nul, "", " de " + minuscule(c.mere.titre)) + " - recherche"
  CR_AJOUTE(t, {"&& Le code du formulaire est dans rad-" + c.slug + "-trouver-code.prg.", "", ;
                "fonction " + p + "_FORM()", ;
                "  && contrôles (f.criteres[clef du champ], f.resultats : grille des enregistrements trouvés)", ;
                "  locale ui = radui", ;
                "  locale f = {criteres = {}}", ;
                "  f.fenetre = ui.fenetre{titre = " + CR_Q(titre) + ", largeur = 900, hauteur = 720, disposition = " + ;
                CR_Q("bordure") + ", densite = " + CR_Q("compacte") + "}", ;
                "  && critères", ;
                "  locale h = f.fenetre:ajouter(ui.colonne())", ;
                "  h.ancrage = " + CR_Q("haut"), ;
                "  locale cr = h:ajouter(ui.cadre(" + CR_Q("Critères (texte : contient ; autres : commence par)") + ", " + ;
                CR_Q("vertical") + "))", ;
                "  locale g = cr:ajouter(ui.conteneur(" + CR_Q("grille") + ", 4))"})
  pour chaque col dans champs
    CR_AJOUTE(t, {"  g:ajouter(ui.etiquette(" + CR_Q(CR_LIBELLE(col.nom)) + "))"})
    si col.genre = "logique"
      CR_AJOUTE(t, {"  f.criteres[" + CR_Q(col.cle) + "] = g:ajouter(ui.combo(" + CR_Q("") + ", " + CR_Q("oui") + ", " + ;
                    CR_Q("non") + "))"})
    sinon
      CR_AJOUTE(t, {"  f.criteres[" + CR_Q(col.cle) + "] = g:ajouter(ui.saisie{indication = " + CR_Q(CR_INDICATION(col)) + "})"})
    finsi
  suivant
  CR_AJOUTE(t, {"  locale rb = h:ajouter(ui.rangee())", ;
                "  f.chercher = rb:ajouter(ui.bouton(" + CR_Q("Chercher") + ", {defaut = vrai}))", ;
                "  f.effacer = rb:ajouter(ui.bouton(" + CR_Q("Effacer") + "))", ;
                "  && pied : messages et ouverture de l'enregistrement choisi", ;
                "  locale pb = f.fenetre:ajouter(ui.rangee())", ;
                "  pb.ancrage = " + CR_Q("bas"), ;
                "  f.etat = pb:ajouter(ui.etiquette(" + CR_Q("") + "))", ;
                "  f.etat.poids = 1"})
  si c.ligne.options.saisir
    CR_AJOUTE(t, {"  f.saisir = pb:ajouter(ui.bouton(" + CR_Q("Saisir") + "))"})
  finsi
  si c.ligne.options.voir
    CR_AJOUTE(t, {"  f.voir = pb:ajouter(ui.bouton(" + CR_Q("Voir") + "))"})
  finsi
  si c.ligne.options.editer
    CR_AJOUTE(t, {"  f.editer = pb:ajouter(ui.bouton(" + CR_Q("Éditer la liste") + "))"})
  finsi
  CR_AJOUTE(t, {"  && résultats", ;
                "  f.resultats = f.fenetre:ajouter(ui.grille())", ;
                "  f.resultats.ancrage = " + CR_Q("centre")})
  locale k = 0
  pour chaque col dans champs
    k += 1
    CR_AJOUTE(t, {"  f.resultats:ajoutercolonne{nom = " + CR_Q("c" + k) + ", titre = " + CR_Q(CR_LIBELLE(col.nom)) + ;
                  ", largeur = " + sisinon(col.genre = "texte", 180, 110) + "}"})
  suivant
  CR_AJOUTE(t, {"retourner f", ""})
retourner t

fonction CR_GEN_TROUVER_CODE(c)
  locale p = "RAD_" + c.ident + "_TROUVER"
  locale nf = c.ident + "_TROUVER"
  locale crud = "RAD_" + CR_IDENT_OBJET(c.obj)
  locale f = "rad-" + c.slug + "-trouver-code.prg"
  locale fs = "rad.formes[" + CR_Q(nf) + "]"
  locale t = CR_ENTETE(c.obj, f, "code du formulaire de recherche de « " + CR_NOM_AFFICHE(c.obj) + " »")
  CR_AJOUTE(t, {"fonction " + p + "(filtre)", ;
                "  && ouvre (ou ramène) le formulaire de recherche ; filtre : enregistrements d'une table mère", ;
                "  RAD_INIT()", ;
                "  locale s = " + fs, ;
                "  si s = nul", ;
                "    s = RAD_RECHERCHE_NOUVELLE(" + CR_Q(nf) + ", " + p + "_FORM(), " + p + "_CHAMPS(), " + ;
                "{liste = @" + crud + "_LISTE, clede = @" + crud + "_CLE_DE},", ;
                "                               {saisir = " + CR_PROC(c, "saisir") + ", voir = " + CR_PROC(c, "voir") + ;
                ", editer = " + CR_PROC(c, "editer") + "})", ;
                "    locale f = s.ctl", ;
                "    f.fenetre.surfermeture = @" + p + "_FERMETURE", ;
                "    f.chercher.surclic = @" + p + "_CHERCHER", ;
                "    f.effacer.surclic = @" + p + "_EFFACER", ;
                "    f.resultats.surdoubleclic = @" + p + "_DOUBLE"})
  pour chaque o dans {"saisir", "voir", "editer"}
    si c.ligne.options[majuscule(o)]
      CR_AJOUTE(t, {"    f." + o + ".surclic = @" + p + "_" + majuscule(o)})
    finsi
  suivant
  CR_AJOUTE(t, {"  finsi", ;
                "  s.filtre = filtre", ;
                "  RAD_CHERCHER(s)", ;
                "  s.ctl.fenetre:premierplan()", ;
                "retourner s.ctl", "", ;
                "fonction " + p + "_CHAMPS()", ;
                "  && critères et colonnes des résultats", ;
                "retourner {"})
  CR_AJOUTE(t, CR_DESC(c, CR_CHAMPS_OPTION(c, "trouver"), faux))
  CR_AJOUTE(t, {"}", "", ;
                "procedure " + p + "_CHERCHER(ev)", "  RAD_CHERCHER(" + fs + ")", "retourner", "", ;
                "procedure " + p + "_EFFACER(ev)", "  RAD_EFFACER(" + fs + ")", "retourner", "", ;
                "procedure " + p + "_DOUBLE(ev)", "  RAD_TROUVE_OUVRIR(" + fs + ", " + CR_Q("double") + ")", "retourner", ""})
  pour chaque o dans {"saisir", "voir", "editer"}
    si c.ligne.options[majuscule(o)]
      CR_AJOUTE(t, {"procedure " + p + "_" + majuscule(o) + "(ev)", ;
                    "  RAD_TROUVE_OUVRIR(" + fs + ", " + CR_Q(o) + ")", "retourner", ""})
    finsi
  suivant
  CR_AJOUTE(t, {"procedure " + p + "_FERMETURE(ev)", "  RAD_FORME_FERMEE(" + CR_Q(nf) + ")", "retourner"})
retourner t

&& ------------------------------------------------------------------ état imprimé

fonction CR_JSTR(s)
  locale r = remplacertexte(chaine(s), "\\", "\\\\")
  r = remplacertexte(r, car(34), "\\" + car(34))
  r = remplacertexte(r, car(10), "\\n")
retourner car(34) + r + car(34)

fonction CR_JPROPS(props)
  && {{clef, valeur}, …} -> objet JSON (valeurs texte)
  locale t = {}
  pour chaque p dans props
    inserer(t, CR_JSTR(p[1]) + ": " + CR_JSTR(p[2]))
  suivant
retourner "{" + joindre(t, ", ") + "}"

fonction CR_JITEM(genre, nom, x, y, w, h, props)
retourner "{" + CR_JSTR("kind") + ": " + CR_JSTR(genre) + ", " + CR_JSTR("name") + ": " + CR_JSTR(nom) + ", " + ;
       CR_JSTR("x") + ": " + arrondi(x, 2) + ", " + CR_JSTR("y") + ": " + arrondi(y, 2) + ", " + ;
       CR_JSTR("w") + ": " + arrondi(w, 2) + ", " + CR_JSTR("h") + ": " + arrondi(h, 2) + ", " + ;
       CR_JSTR("props") + ": " + CR_JPROPS(props) + "}"

fonction CR_JZONE(nom, h, props, items)
retourner "    {" + CR_JSTR("name") + ": " + CR_JSTR(nom) + ", " + CR_JSTR("height") + ": " + h + ", " + ;
       CR_JSTR("props") + ": " + CR_JPROPS(props) + ", " + CR_JSTR("items") + ": [" + car(10) + "      " + ;
       joindre(items, "," + car(10) + "      ") + "]}"

fonction CR_POIDS(col)
  faire cas
  cas col.genre = "texte"
    retourner 3
  cas col.genre = "date"
    retourner 1.6
  cas col.genre = "horodatage"
    retourner 2.4
  cas col.genre = "entier"
    retourner 1.2
  cas col.genre = "decimal"
    retourner 1.6
  cas col.genre = "logique"
    retourner 1
  fincas
retourner 2.5

fonction CR_GEN_ETAT(c)
  locale nom = "rad_" + minuscule(c.ident) + "_editer"
  locale f = "rad-" + c.slug + "-editer-etat.prg"
  locale champs = CR_CHAMPS_OPTION(c, "editer")
  locale paysage = #champs > 6
  locale w = sisinon(paysage, 267, 180)
  locale total = 0
  pour chaque col dans champs
    total += CR_POIDS(col)
  suivant
  locale ecart = 1.5
  locale unite = (w - ecart * (#champs - 1)) / total
  && en-tête : titre, date, nombre, titres des colonnes, trait
  locale ent = {CR_JITEM("texte", "titre", 0, 1, w * 0.72, 9, {{"texte", "{titre}"}, {"taille", "14"}, {"gras", "true"}, ;
                                                             {"retour", "false"}}), ;
                CR_JITEM("texte", "date", w * 0.72, 2, w * 0.28, 5, {{"texte", "Le {date}"}, {"taille", "8"}, ;
                                                                   {"alignement", "droite"}}), ;
                CR_JITEM("texte", "nombre", w * 0.72, 7, w * 0.28, 4, {{"texte", "{nombre} enregistrement(s)"}, ;
                                                                     {"taille", "7"}, {"alignement", "droite"}, ;
                                                                     {"couleur", "#666666"}})}
  locale lig = {}
  locale x = 0
  locale k = 0
  pour chaque col dans champs
    k += 1
    locale cw = CR_POIDS(col) * unite
    locale al = sisinon(col.genre = "entier" ou col.genre = "decimal", "droite", sisinon(col.genre = "logique", "centre", "gauche"))
    inserer(ent, CR_JITEM("texte", "t" + k, x, 14, cw, 5, {{"texte", CR_LIBELLE(col.nom)}, {"taille", "8"}, {"gras", "true"}, ;
                                                         {"alignement", al}, {"retour", "false"}}))
    inserer(lig, CR_JITEM("texte", "c" + k, x, 0.8, cw, 4.4, {{"texte", "{c" + k + "}"}, {"taille", "8.5"}, ;
                                                            {"alignement", al}}))
    x += cw + ecart
  suivant
  inserer(ent, CR_JITEM("ligne", "trait", 0, 20, w, 0, {{"epaisseur", "0.8"}}))
  locale zvide = {CR_JITEM("texte", "aucun", 0, 2, w, 5, {{"texte", "Aucun enregistrement."}, {"italique", "true"}, ;
                                                         {"couleur", "#666666"}})}
  locale pied = {CR_JITEM("ligne", "trait", 0, 1, w, 0, {{"couleur", "#888888"}}), ;
                 CR_JITEM("texte", "page", w * 0.5, 3, w * 0.5, 5, {{"texte", "Page {page} / {nombre de page}"}, ;
                                                                   {"alignement", "droite"}, {"taille", "8"}})}
  locale js = "{" + car(10) + "  " + CR_JSTR("etat") + ": " + CR_JSTR(nom) + "," + car(10) + "  " + CR_JSTR("props") + ": " + ;
              CR_JPROPS({{"format", "A4"}, {"orientation", sisinon(paysage, "paysage", "portrait")}, ;
                         {"margehaut", "12"}, {"margebas", "12"}, {"margegauche", "15"}, {"margedroite", "15"}}) + ;
              "," + car(10) + "  " + CR_JSTR("zones") + ": [" + car(10) + ;
              CR_JZONE("entete", 23, {}, ent) + "," + car(10) + ;
              CR_JZONE("ligne", 6, {{"extensible", "true"}}, lig) + "," + car(10) + ;
              CR_JZONE("vide", 9, {}, zvide) + "," + car(10) + ;
              CR_JZONE("pied", 10, {}, pied) + car(10) + "  ]" + car(10) + "}"
  js = remplacertexte(js, "]" + "]", "]\\u005D")
  locale t = CR_ENTETE(c.obj, f, "état imprimé de « " + CR_NOM_AFFICHE(c.obj) + " » (paquet rapport)")
  CR_AJOUTE(t, {"&& Zones : entete (variables {titre}, {nombre}), ligne ({c1}, {c2}… : champs retenus), vide, pied.", ;
                "&& Utilisé par RAD_" + c.ident + "_EDITER (rad-" + c.slug + "-editer-code.prg) : rapport.debut(pdf, " + ;
                car(34) + nom + car(34) + ").", "", ;
                "fonction ETAT_" + majuscule(nom) + "()", ;
                "retourner [" + "[", js, "]" + "]", ""})
retourner t

fonction CR_GEN_EDITER_CODE(c)
  locale p = "RAD_" + c.ident + "_EDITER"
  locale nom = "rad_" + minuscule(c.ident) + "_editer"
  locale crud = "RAD_" + CR_IDENT_OBJET(c.obj)
  locale f = "rad-" + c.slug + "-editer-code.prg"
  locale titre = c.titre + sisinon(c.mere = nul, "", " de " + minuscule(c.mere.titre))
  locale t = CR_ENTETE(c.obj, f, "code de l'état imprimé de « " + CR_NOM_AFFICHE(c.obj) + " »")
  CR_AJOUTE(t, {"fonction " + p + "(filtre, lignes)", ;
                "  && état PDF (rad-" + c.slug + "-editer-etat.prg) affiché dans une fenêtre ; lignes : enregistrements", ;
                "  && à imprimer (ceux d'une recherche) ; sinon tous, ou ceux de la table mère (filtre)", ;
                "  RAD_INIT()", ;
                "  si lignes = nul", ;
                "    essayer", ;
                "      lignes = " + crud + "_LISTE(filtre, nul, 0)", ;
                "    capturer e", ;
                "      radui.alerte(chaine(e), " + CR_Q("stop") + ", " + CR_Q(titre) + ")", ;
                "      retourner nul", ;
                "    finessayer", ;
                "  finsi", ;
                "retourner RAD_EDITER(" + CR_Q(nom) + ", " + CR_Q(titre) + ", " + p + "_CHAMPS(), lignes, filtre)", "", ;
                "fonction " + p + "_CHAMPS()", ;
                "  && colonnes de l'état ({c1}, {c2}… dans la zone « ligne »)", ;
                "retourner {"})
  CR_AJOUTE(t, CR_DESC(c, CR_CHAMPS_OPTION(c, "editer"), faux))
  CR_AJOUTE(t, {"}"})
retourner t

&& ------------------------------------------------------------------ menu

fonction CR_MENU_OPTIONS(c)
  locale t = {}
  pour chaque op dans CR_OPTIONS()
    si c.ligne.options[majuscule(op)]
      locale lib = {saisir = "Saisir…", voir = "Consulter…", trouver = "Rechercher…", editer = "Éditer…"}
      inserer(t, {op = op, libelle = lib[majuscule(op)], proc = "RAD_" + c.ident + "_" + majuscule(op)})
    finsi
  suivant
retourner t

fonction CR_RACINES(ctxs)
  locale t = {}
  pour chaque c dans ctxs
    si c.mere = nul et CR_UNE_OPTION(c.ligne)
      inserer(t, c)
    finsi
  suivant
retourner t

fonction CR_GEN_MENU(ctxs)
  locale t = CR_ENTETE(nul, "rad-menu-form.prg", "fenêtre principale de l'application RAD (un menu par table)")
  locale racines = CR_RACINES(ctxs)
  CR_AJOUTE(t, {"&& Le code de la fenêtre est dans rad-menu-code.prg ; RAD_OUVRE() l'ouvre.", "", ;
                "fonction RAD_MENU_FORM()", ;
                "  locale ui = radui", ;
                "  locale f = {boutons = {}}", ;
                "  f.fenetre = ui.fenetre{titre = " + CR_Q("Application - " + fichier.nom(crad.chemin)) + ;
                ", largeur = 760, hauteur = " + min(820, 170 + 44 * #racines) + ", disposition = " + CR_Q("bordure") + ;
                ", densite = " + CR_Q("compacte") + "}", ;
                "  f.menu = f.fenetre:ajouter(ui.barremenu())", ;
                "  f.menu:ajouter(" + CR_Q("Fichier") + ", " + CR_Q("Ouvrir une autre base…") + ")", ;
                "  f.menu:ajouter(" + CR_Q("Fichier") + ", " + CR_Q("Quitter") + ")"})
  pour chaque c dans racines
    pour chaque m dans CR_MENU_OPTIONS(c)
      CR_AJOUTE(t, {"  f.menu:ajouter(" + CR_Q(c.titre) + ", " + CR_Q(m.libelle) + ")"})
    suivant
  suivant
  CR_AJOUTE(t, {"  f.etat = f.fenetre:ajouter(ui.etiquette(" + CR_Q("") + "))", ;
                "  f.etat.ancrage = " + CR_Q("bas"), ;
                "  f.etat.couleur = " + CR_Q("#9CA3AF"), ;
                "  locale c = f.fenetre:ajouter(ui.panneau{disposition = " + CR_Q("vertical") + ", defilement = " + ;
                CR_Q("automatique") + "})", ;
                "  c.ancrage = " + CR_Q("centre")})
  locale n = 0
  pour chaque c dans racines
    n += 1
    CR_AJOUTE(t, {"  locale r" + n + " = c:ajouter(ui.rangee())", ;
                  "  locale l" + n + " = r" + n + ":ajouter(ui.etiquette(" + CR_Q(c.titre + sisinon(c.obj.genre = "vue", " (vue)", "")) + "))", ;
                  "  l" + n + ".largeurfixe = 240"})
    pour chaque m dans CR_MENU_OPTIONS(c)
      CR_AJOUTE(t, {"  f.boutons[" + CR_Q(c.ident + "_" + majuscule(m.op)) + "] = r" + n + ":ajouter(ui.bouton(" + ;
                    CR_Q(remplacertexte(m.libelle, "…", "")) + "))"})
    suivant
  suivant
  CR_AJOUTE(t, {"retourner f", ""})
retourner t

fonction CR_GEN_MENU_CODE(ctxs)
  locale t = CR_ENTETE(nul, "rad-menu-code.prg", "code de la fenêtre principale de l'application RAD")
  locale racines = CR_RACINES(ctxs)
  CR_AJOUTE(t, {"fonction RAD_MENU()", ;
                "  && ouvre (ou ramène) la fenêtre principale", ;
                "  RAD_INIT()", ;
                "  si rad.menu = nul", ;
                "    locale f = RAD_MENU_FORM()", ;
                "    rad.menu = f", ;
                "    f.menu.surselection = @RAD_MENU_CHOIX", ;
                "    f.fenetre.surfermeture = @RAD_MENU_FERMETURE"})
  pour chaque c dans racines
    pour chaque m dans CR_MENU_OPTIONS(c)
      CR_AJOUTE(t, {"    f.boutons[" + CR_Q(c.ident + "_" + majuscule(m.op)) + "].surclic = @RAD_MENU_" + c.ident + "_" + majuscule(m.op)})
    suivant
  suivant
  CR_AJOUTE(t, {"  finsi", ;
                "  rad.menu.etat.libelle = " + CR_Q("Base : ") + " + rad.base", ;
                "  rad.menu.fenetre:premierplan()", ;
                "retourner rad.menu", "", ;
                "procedure RAD_MENU_CHOIX(ev)", ;
                "  locale choix = joindre(ev.chemin, " + CR_Q(" > ") + ")", ;
                "  faire cas", ;
                "  cas choix = " + CR_Q("Fichier > Ouvrir une autre base…"), ;
                "    RAD_MENU_BASE()", ;
                "  cas choix = " + CR_Q("Fichier > Quitter"), ;
                "    RAD_QUITTER()"})
  pour chaque c dans racines
    pour chaque m dans CR_MENU_OPTIONS(c)
      CR_AJOUTE(t, {"  cas choix = " + CR_Q(c.titre + " > " + m.libelle), "    " + m.proc + "()"})
    suivant
  suivant
  CR_AJOUTE(t, {"  fincas", "retourner", ""})
  pour chaque c dans racines
    pour chaque m dans CR_MENU_OPTIONS(c)
      CR_AJOUTE(t, {"procedure RAD_MENU_" + c.ident + "_" + majuscule(m.op) + "(ev)", "  " + m.proc + "()", "retourner", ""})
    suivant
  suivant
  CR_AJOUTE(t, {"procedure RAD_MENU_BASE", ;
                "  && autre base DuckDB de même structure", ;
                "  locale p = radui.ouvrirfichier{titre = " + CR_Q("Base DuckDB") + ", filtre = " + ;
                CR_Q("Bases DuckDB|*.duckdb;*.db;*.ddb|Tous les fichiers|*") + "}", ;
                "  si p = nul", "    retourner", "  finsi", ;
                "  RAD_FERMER_FORMES()", ;
                "  ouvrirbase(p)", ;
                "  rad.base = p", ;
                "  rad.menu.etat.libelle = " + CR_Q("Base : ") + " + p", ;
                "retourner", "", ;
                "procedure RAD_QUITTER", ;
                "  RAD_FERMER_FORMES()", ;
                "  si rad.menu <> nul", ;
                "    locale f = rad.menu.fenetre", ;
                "    rad.menu = nul", ;
                "    f:fermer()", ;
                "  finsi", ;
                "retourner", "", ;
                "procedure RAD_MENU_FERMETURE(ev)", ;
                "  rad.menu = nul", ;
                "  RAD_FERMER_FORMES()", ;
                "retourner"})
retourner t

&& ------------------------------------------------------------------ moteur commun

fonction CR_GEN_COMMUN()
  locale rel = ""
  locale d = crad.dossier
  si d <> "" et commencepar(crad.chemin, d)
    rel = souschaine(crad.chemin, #d + 2)
  finsi
  locale t = CR_ENTETE(nul, "rad-commun-code.prg", "moteur commun de l'application RAD")
  locale src = CR_COMMUN_SOURCE()
  src = remplacertexte(src, "«BASE_REL»", CR_Q(rel))
  src = remplacertexte(src, "«BASE_ABS»", CR_Q(crad.chemin))
  CR_AJOUTE(t, decouper(src, car(10)))
retourner t

fonction CR_COMMUN_SOURCE()
retourner [[&&   RAD_OUVRE()            fenêtre principale (un menu par table) sur la base analysée
&&   RAD_OUVRE(chemin)      même chose sur une autre base DuckDB de même structure
&&
&& Chaque table a ses fichiers rad-<table>-<option>-<form|etat|code>.prg (option : saisir,
&& voir, trouver, editer) et son accès aux données rad-<table>-crud-code.prg ; une table
&& fille vue depuis sa mère a les siens (rad-<mère>-<fille>-…). Ce fichier est le moteur
&& commun : navigation, champs, grilles des tables filles, recherche, états.
&&
&& Une fenêtre (saisie, fiche, recherche) a un état s = rad.formes[nom] : s.ctl ses
&& contrôles, s.champs la description de ses champs, s.crud les procédures d'accès aux
&& données, s.cles les clés parcourues, s.i la position, s.enr l'enregistrement affiché,
&& s.mode (lecture, ajout, modif), s.filtre les enregistrements d'une table mère.

fonction RAD_OUVRE(chemin)
  RAD_INIT()
  si chemin = nul ou chemin = ""
    chemin = RAD_BASE_DEFAUT()
  finsi
  si base() <> chemin
    ouvrirbase(chemin)
  finsi
  rad.base = chemin
retourner RAD_MENU()

procedure RAD_INIT
  globale rad, radui
  si radui = nul
    radui = paquet("interface")
  finsi
  si rad = nul
    rad = {formes = {}, base = "", menu = nul}
  finsi
retourner

fonction RAD_BASE_DEFAUT()
  && la base analysée par le concepteur : dans le dossier du programme, sinon son chemin d'origine
  locale rel = «BASE_REL»
  si rel <> ""
    locale p = fichier.joindre(systeme.dossierprogramme(), rel)
    si fichier.existe(p)
      retourner p
    finsi
  finsi
retourner «BASE_ABS»

&& ---------------------------------------------------------------- SQL

fonction RAD_ID(nom)
  && identifiant SQL entre guillemets
retourner car(34) + remplacertexte(nom, car(34), car(34) + car(34)) + car(34)

fonction RAD_OU(filtre, p, criteres)
  && clause « where » : filtre exact {{col=, val=}, …} (enregistrements d'une table mère) et
  && critères de recherche {{col=, genre=, texte=}, …} ; les valeurs vont dans p (paramètres « ? »)
  locale c = {}
  si filtre <> nul
    pour chaque x dans filtre
      si x.val = nul
        inserer(c, RAD_ID(x.col) + " is null")
      sinon
        inserer(c, RAD_ID(x.col) + " = ?")
        inserer(p, x.val)
      finsi
    suivant
  finsi
  si criteres <> nul
    pour chaque x dans criteres
      faire cas
      cas x.genre = "logique"
        inserer(c, RAD_ID(x.col) + " = ?")
        inserer(p, x.texte = "oui")
      cas x.genre = "texte"
        inserer(c, "cast(" + RAD_ID(x.col) + " as varchar) ilike ?")
        inserer(p, "%" + x.texte + "%")
      autrement
        inserer(c, "cast(" + RAD_ID(x.col) + " as varchar) ilike ?")
        inserer(p, remplacertexte(x.texte, ",", ".") + "%")
      fincas
    suivant
  finsi
  si #c = 0
    retourner ""
  finsi
retourner " where " + joindre(c, " and ")

fonction RAD_INSERER(table, vals, retour)
  && insert into table (colonnes) values (…) returning retour ; renvoie la ligne renvoyée
  locale cols = {}
  locale marques = {}
  locale p = {}
  pour chaque v dans vals
    inserer(cols, RAD_ID(v.col))
    si v.val = nul
      inserer(marques, "null")
    sinon
      inserer(marques, "?")
      inserer(p, v.val)
    finsi
  suivant
  locale sql = "insert into " + table
  si #cols = 0
    sql = sql + " default values"
  sinon
    sql = sql + " (" + joindre(cols, ", ") + ") values (" + joindre(marques, ", ") + ")"
  finsi
  locale l = requete(sql + " returning " + retour, p)
  si #l = 0
    retourner nul
  finsi
retourner l[1]

procedure RAD_METTRE_A_JOUR(table, vals, ou, cle)
  && update table set colonne = ? … where ou (paramètres de la clé : cle)
  locale s = {}
  locale p = {}
  pour chaque v dans vals
    si v.val = nul
      inserer(s, RAD_ID(v.col) + " = null")
    sinon
      inserer(s, RAD_ID(v.col) + " = ?")
      inserer(p, v.val)
    finsi
  suivant
  si #s = 0
    retourner
  finsi
  pour chaque v dans cle
    inserer(p, v)
  suivant
  requete("update " + table + " set " + joindre(s, ", ") + " where " + ou, p)
retourner

&& ---------------------------------------------------------------- textes et messages

fonction RAD_TEXTE(v, genre)
  && valeur -> texte affiché
  si v = nul
    retourner ""
  finsi
  si type(v) = "logique"
    retourner sisinon(v, "oui", "non")
  finsi
  si genre = "decimal" et type(v) = "nombre"
    retourner remplacertexte(chaine(v), ".", ",")
  finsi
retourner chaine(v)

procedure RAD_MESSAGE(s, t)
  si s <> nul et s.ctl <> nul et s.ctl.etat <> nul
    s.ctl.etat.libelle = t
  finsi
retourner

procedure RAD_ERREUR(s, e)
  locale m = chaine(e)
  si "still referenced by a foreign key" $ m
    m = m + chaine(car(10)) + chaine(car(10)) + "L'enregistrement est référencé par une table fille : DuckDB ne permet " + ;
        "ni de le supprimer ni de modifier ses colonnes indexées (clé, clé étrangère, unique) tant que des " + ;
        "lignes filles s'y rattachent."
  finsi
  RAD_MESSAGE(s, "Erreur : " + e)
  radui.alerte(m, "stop", "Application")
retourner

procedure RAD_ACTIF(c, b)
  si c <> nul
    c.actif = b = vrai
  finsi
retourner

&& ---------------------------------------------------------------- saisie et fiche

fonction RAD_FORME_NOUVELLE(nom, f, champs, crud)
  locale s = {nom = nom, ctl = f, champs = champs, crud = crud, mode = "lecture", i = 0, cles = {}, ;
              filtre = nul, enr = nul, listes = {}, enfants = {}}
  rad.formes[nom] = s
retourner s

procedure RAD_FORME_FERMEE(nom)
  rad.formes[nom] = nul
retourner

procedure RAD_FERMER_FORMES
  && ferme toutes les fenêtres de l'application (sauf la fenêtre principale)
  locale l = {}
  pour chaque nom, s dans rad.formes
    inserer(l, s)
  suivant
  rad.formes = {}
  pour chaque s dans l
    essayer
      s.ctl.fenetre:fermer()
    capturer e
    finessayer
  suivant
retourner

procedure RAD_LISTES(s)
  && listes déroulantes des clés étrangères (valeurs de la table mère)
  pour chaque d dans s.champs
    si d.liste <> nul
      locale opts = {{val = nul, texte = ""}}
      locale textes = {""}
      pour chaque o dans appeler(d.liste)
        inserer(opts, o)
        inserer(textes, o.texte)
      suivant
      s.listes[d.cle] = opts
      locale c = s.ctl.champs[d.cle]
      c:vider()
      c:ajouter(textes)
    finsi
  suivant
retourner

procedure RAD_OUVRIR_FORME(s, cle, filtre, nouveau)
  s.filtre = filtre
  s.mode = "lecture"
  essayer
    RAD_LISTES(s)
    RAD_POSITIONNER(s, cle)
  capturer e
    RAD_ERREUR(s, e)
  finessayer
  si nouveau = vrai
    RAD_AFFICHER(s)
    RAD_AJOUTER(s)
  sinon
    RAD_AFFICHER(s)
  finsi
  s.ctl.fenetre:premierplan()
retourner

procedure RAD_POSITIONNER(s, cle)
  s.cles = appeler(s.crud.cles, s.filtre)
  s.i = sisinon(#s.cles > 0, 1, 0)
  si cle = "dernier"
    s.i = #s.cles
  sinonsi cle <> nul
    locale j = json(cle)
    pour k = 1 a #s.cles
      si json(s.cles[k]) = j
        s.i = k
        sortir
      finsi
    suivant
  finsi
retourner

procedure RAD_AFFICHER(s)
  s.enr = nul
  si s.i > 0 et s.i <= #s.cles
    essayer
      s.enr = appeler(s.crud.lire, s.cles[s.i])
    capturer e
      RAD_ERREUR(s, e)
    finessayer
  finsi
  RAD_CHAMPS_AFFICHER(s, s.enr)
  s.ctl.position.libelle = sisinon(#s.cles = 0, "aucun", chaine(s.i) + " / " + chaine(#s.cles))
  RAD_CHAMPS_ETAT(s)
  RAD_BOUTONS(s)
  RAD_ENFANTS_AFFICHER(s)
retourner

procedure RAD_NAVIGUER(s, ou)
  si s = nul ou s.mode <> "lecture" ou #s.cles = 0
    retourner
  finsi
  faire cas
  cas ou = "premier"
    s.i = 1
  cas ou = "precedent"
    s.i = max(1, s.i - 1)
  cas ou = "suivant"
    s.i = min(#s.cles, s.i + 1)
  autrement
    s.i = #s.cles
  fincas
  RAD_AFFICHER(s)
  RAD_MESSAGE(s, "")
retourner

procedure RAD_BOUTONS(s)
  locale f = s.ctl
  locale lecture = s.mode = "lecture"
  locale n = #s.cles
  RAD_ACTIF(f.premier, lecture et s.i > 1)
  RAD_ACTIF(f.precedent, lecture et s.i > 1)
  RAD_ACTIF(f.suivant, lecture et s.i < n)
  RAD_ACTIF(f.dernier, lecture et s.i < n)
  RAD_ACTIF(f.ajouter, lecture)
  RAD_ACTIF(f.modifier, lecture et s.enr <> nul)
  RAD_ACTIF(f.supprimer, lecture et s.enr <> nul)
  RAD_ACTIF(f.enregistrer, non lecture)
  RAD_ACTIF(f.annuler, non lecture)
retourner

fonction RAD_DANS_FILTRE(s, nom)
  si s.filtre <> nul
    pour chaque x dans s.filtre
      si x.col = nom
        retourner vrai
      finsi
    suivant
  finsi
retourner faux

procedure RAD_CHAMPS_ETAT(s)
  && champs modifiables selon le mode (clé, colonnes de la table mère : en lecture)
  pour chaque d dans s.champs
    locale c = s.ctl.champs[d.cle]
    locale ecrit = s.mode <> "lecture" et d.genre <> "complexe" et non RAD_DANS_FILTRE(s, d.nom)
    si d.pk et (s.mode = "modif" ou d.auto)
      ecrit = faux
    finsi
    si d.genre = "logique" ou d.liste <> nul
      c.actif = ecrit = vrai
    sinon
      c.etat = sisinon(ecrit = vrai, "actif", "lecture")
    finsi
  suivant
retourner

procedure RAD_CHAMPS_AFFICHER(s, enr)
  pour chaque d dans s.champs
    locale v = nul
    si enr <> nul
      v = enr[d.cle]
    finsi
    locale c = s.ctl.champs[d.cle]
    faire cas
    cas d.genre = "logique"
      c:cocher(1, v = vrai)
    cas d.liste <> nul
      locale opts = s.listes[d.cle]
      locale k = 1
      si v <> nul
        pour j = 2 a #opts
          si chaine(opts[j].val) = chaine(v)
            k = j
            sortir
          finsi
        suivant
        si k = 1
          && valeur absente de la liste (liste limitée) : ajoutée
          inserer(opts, {val = v, texte = chaine(v)})
          c:ajouter(chaine(v))
          k = #opts
        finsi
      finsi
      c:selectionner(k)
    autrement
      c.valeur = RAD_TEXTE(v, d.genre)
    fincas
  suivant
retourner

fonction RAD_CHAMPS_LIRE(s)
  && valeurs saisies {{col=, val=}, …} ; nul (et message) si l'une est invalide
  locale vals = {}
  pour chaque d dans s.champs
    si d.genre = "complexe" ou (d.pk et (s.mode = "modif" ou d.auto))
      boucler
    finsi
    locale c = s.ctl.champs[d.cle]
    locale v = nul
    faire cas
    cas d.genre = "logique"
      v = c:coche(1)
    cas d.liste <> nul
      locale k = c:selection()
      locale opts = s.listes[d.cle]
      si k <> nul et k >= 1 et k <= #opts
        v = opts[k].val
      finsi
    autrement
      locale t = rogner(chaine(c.valeur ou ""))
      si t <> ""
        faire cas
        cas d.genre = "entier"
          v = nombre(t)
          si v = nul ou v <> entier(v)
            RAD_MESSAGE(s, "« " + d.libelle + " » : nombre entier attendu.")
            c:focus()
            retourner nul
          finsi
        cas d.genre = "decimal"
          v = nombre(remplacertexte(t, ",", "."))
          si v = nul
            RAD_MESSAGE(s, "« " + d.libelle + " » : nombre attendu.")
            c:focus()
            retourner nul
          finsi
        autrement
          v = t
        fincas
      finsi
    fincas
    si v = nul et d.requis et non d.auto
      RAD_MESSAGE(s, "« " + d.libelle + " » est obligatoire.")
      c:focus()
      retourner nul
    finsi
    si non (v = nul et d.auto et s.mode = "ajout")
      inserer(vals, {col = d.nom, cle = d.cle, val = v})
    finsi
  suivant
retourner vals

procedure RAD_FOCUS(s)
  pour chaque d dans s.champs
    si non d.pk et non RAD_DANS_FILTRE(s, d.nom) et d.genre <> "complexe"
      s.ctl.champs[d.cle]:focus()
      retourner
    finsi
  suivant
retourner

procedure RAD_AJOUTER(s)
  si s.mode <> "lecture"
    retourner
  finsi
  s.mode = "ajout"
  locale enr = {}
  si s.filtre <> nul
    pour chaque x dans s.filtre
      enr[x.cle] = x.val
    suivant
  finsi
  RAD_CHAMPS_AFFICHER(s, enr)
  s.ctl.position.libelle = "nouveau"
  RAD_CHAMPS_ETAT(s)
  RAD_BOUTONS(s)
  RAD_ENFANTS_AFFICHER(s)
  RAD_MESSAGE(s, "Nouvel enregistrement : saisissez les champs puis Enregistrer.")
  RAD_FOCUS(s)
retourner

procedure RAD_MODIFIER(s)
  si s.mode <> "lecture" ou s.enr = nul
    retourner
  finsi
  s.mode = "modif"
  RAD_CHAMPS_ETAT(s)
  RAD_BOUTONS(s)
  RAD_ENFANTS_AFFICHER(s)
  RAD_MESSAGE(s, "Modification : Enregistrer ou Annuler.")
  RAD_FOCUS(s)
retourner

procedure RAD_ANNULER(s)
  si s.mode = "lecture"
    retourner
  finsi
  s.mode = "lecture"
  RAD_AFFICHER(s)
  RAD_MESSAGE(s, "Saisie abandonnée.")
retourner

procedure RAD_ENREGISTRER(s)
  si s.mode = "lecture"
    retourner
  finsi
  locale vals = RAD_CHAMPS_LIRE(s)
  si vals = nul
    retourner
  finsi
  && ajout dans une table fille : colonnes de la relation imposées par la mère
  si s.mode = "ajout" et s.filtre <> nul
    pour chaque x dans s.filtre
      locale deja = faux
      pour chaque v dans vals
        si v.col = x.col
          deja = vrai
          v.val = x.val
        finsi
      suivant
      si non deja
        inserer(vals, {col = x.col, val = x.val})
      finsi
    suivant
  finsi
  locale ajout = s.mode = "ajout"
  si non ajout
    && modification : seules les colonnes changées sont écrites (DuckDB refuse de réécrire
    && une colonne indexée d'un enregistrement référencé par une table fille)
    locale changees = {}
    pour chaque v dans vals
      locale avant = s.enr[v.cle]
      si (avant = nul) <> (v.val = nul) ou chaine(avant) <> chaine(v.val)
        inserer(changees, v)
      finsi
    suivant
    vals = changees
    si #vals = 0
      s.mode = "lecture"
      RAD_AFFICHER(s)
      RAD_MESSAGE(s, "Aucune modification.")
      retourner
    finsi
  finsi
  locale cle = nul
  essayer
    si ajout
      cle = appeler(s.crud.creer, vals)
    sinon
      cle = s.cles[s.i]
      appeler(s.crud.modifier, cle, vals)
    finsi
  capturer e
    RAD_ERREUR(s, e)
    retourner
  finessayer
  s.mode = "lecture"
  RAD_POSITIONNER(s, sisinon(cle = nul, "dernier", cle))
  RAD_AFFICHER(s)
  RAD_MESSAGE(s, sisinon(ajout, "Enregistrement ajouté.", "Modifications enregistrées."))
  RAD_RAFRAICHIR(s)
retourner

procedure RAD_SUPPRIMER(s)
  si s.mode <> "lecture" ou s.enr = nul
    retourner
  finsi
  si non radui.confirmer("Supprimer cet enregistrement ?", "question")
    retourner
  finsi
  locale i = s.i
  essayer
    appeler(s.crud.supprimer, s.cles[s.i])
  capturer e
    RAD_ERREUR(s, e)
    retourner
  finessayer
  RAD_POSITIONNER(s, nul)
  s.i = min(i, #s.cles)
  RAD_AFFICHER(s)
  RAD_MESSAGE(s, "Enregistrement supprimé.")
  RAD_RAFRAICHIR(s)
retourner

procedure RAD_RAFRAICHIR(source)
  && après un changement : grilles des tables filles des autres fenêtres
  pour chaque nom, s dans rad.formes
    si s <> source et s.mode = "lecture" et s.enfants <> nul et #s.enfants > 0
      RAD_ENFANTS_AFFICHER(s)
    finsi
  suivant
retourner

&& ---------------------------------------------------------------- tables filles (1.n)

fonction RAD_ENFANT(ctl, titre, champs, colonnes, clescol, refs, liste, clede, ouvrir)
  && grille d'une table fille : colonnes (SQL) et clefs de la relation dans la fille,
  && clefs des colonnes référencées de la mère, procédures de données et fenêtres
  locale e = {cadre = ctl.cadre, g = ctl.grille, titre = titre, champs = champs, colonnes = colonnes, ;
              clescol = clescol, refs = refs, liste = liste, clede = clede, ouvrir = ouvrir, lignes = {}, boutons = {}}
  pour chaque b dans {ctl.ajouter, ctl.saisir, ctl.voir, ctl.trouver, ctl.editer}
    si b <> nul
      inserer(e.boutons, b)
    finsi
  suivant
retourner e

fonction RAD_FILTRE_ENFANT(s, e)
  locale filtre = {}
  pour k = 1 a #e.colonnes
    locale ref = e.refs[k]
    inserer(filtre, {col = e.colonnes[k], cle = e.clescol[k], val = s.enr[ref]})
  suivant
retourner filtre

procedure RAD_ENFANTS_AFFICHER(s)
  pour chaque e dans s.enfants
    e.lignes = {}
    locale ok = s.enr <> nul et s.mode = "lecture"
    si ok
      essayer
        e.lignes = appeler(e.liste, RAD_FILTRE_ENFANT(s, e), nul, 0)
      capturer x
        RAD_MESSAGE(s, "Erreur : " + x)
      finessayer
    finsi
    locale t = {}
    pour chaque r dans e.lignes
      locale l = {}
      pour chaque d dans e.champs
        inserer(l, RAD_TEXTE(r[d.cle], d.genre))
      suivant
      inserer(t, l)
    suivant
    e.g:remplacerlignes(t)
    e.cadre.titre = e.titre + " (" + #e.lignes + ")"
    pour chaque b dans e.boutons
      RAD_ACTIF(b, ok)
    suivant
  suivant
retourner

procedure RAD_ENFANT_OUVRIR(s, n, quoi)
  && boutons sous la grille d'une table fille (et double-clic)
  si s = nul ou s.enr = nul ou s.mode <> "lecture"
    retourner
  finsi
  locale e = s.enfants[n]
  locale filtre = RAD_FILTRE_ENFANT(s, e)
  locale cle = nul
  locale i = e.g:selection()
  si i <> nul et i >= 1 et i <= #e.lignes
    cle = appeler(e.clede, e.lignes[i])
  finsi
  si quoi = "double"
    quoi = sisinon(e.ouvrir.saisir <> nul, "saisir", "voir")
  finsi
  faire cas
  cas quoi = "ajouter"
    appeler(e.ouvrir.saisir, nul, filtre, vrai)
  cas quoi = "trouver"
    appeler(e.ouvrir.trouver, filtre)
  cas quoi = "editer"
    appeler(e.ouvrir.editer, filtre, nul)
  autrement
    si cle = nul
      RAD_MESSAGE(s, "Sélectionnez une ligne de « " + e.titre + " ».")
      retourner
    finsi
    si quoi = "saisir" et e.ouvrir.saisir <> nul
      appeler(e.ouvrir.saisir, cle, filtre)
    sinonsi e.ouvrir.voir <> nul
      appeler(e.ouvrir.voir, cle, filtre)
    finsi
  fincas
retourner

&& ---------------------------------------------------------------- recherche

fonction RAD_RECHERCHE_NOUVELLE(nom, f, champs, crud, ouvrir)
  locale s = {nom = nom, ctl = f, champs = champs, crud = crud, ouvrir = ouvrir, filtre = nul, lignes = {}, ;
              mode = "recherche"}
  rad.formes[nom] = s
retourner s

procedure RAD_CHERCHER(s)
  locale crit = {}
  pour chaque d dans s.champs
    locale c = s.ctl.criteres[d.cle]
    si d.genre = "logique"
      locale k = c:selection()
      si k = 2 ou k = 3
        inserer(crit, {col = d.nom, genre = "logique", texte = sisinon(k = 2, "oui", "non")})
      finsi
    sinon
      locale t = rogner(chaine(c.valeur ou ""))
      si t <> ""
        inserer(crit, {col = d.nom, genre = d.genre, texte = t})
      finsi
    finsi
  suivant
  essayer
    s.lignes = appeler(s.crud.liste, s.filtre, crit, 1000)
  capturer e
    RAD_ERREUR(s, e)
    retourner
  finessayer
  locale t = {}
  pour chaque r dans s.lignes
    locale l = {}
    pour chaque d dans s.champs
      inserer(l, RAD_TEXTE(r[d.cle], d.genre))
    suivant
    inserer(t, l)
  suivant
  s.ctl.resultats:remplacerlignes(t)
  RAD_MESSAGE(s, #s.lignes + " enregistrement(s)" + sisinon(#s.lignes >= 1000, " (les 1000 premiers)", "") + ".")
retourner

procedure RAD_EFFACER(s)
  pour chaque d dans s.champs
    locale c = s.ctl.criteres[d.cle]
    si d.genre = "logique"
      c:selectionner(1)
    sinon
      c.valeur = ""
    finsi
  suivant
  RAD_CHERCHER(s)
retourner

procedure RAD_TROUVE_OUVRIR(s, quoi)
  si quoi = "editer"
    appeler(s.ouvrir.editer, s.filtre, s.lignes)
    retourner
  finsi
  locale i = s.ctl.resultats:selection()
  si i = nul ou i < 1 ou i > #s.lignes
    RAD_MESSAGE(s, "Sélectionnez un enregistrement.")
    retourner
  finsi
  locale cle = appeler(s.crud.clede, s.lignes[i])
  si quoi = "double"
    quoi = sisinon(s.ouvrir.saisir <> nul, "saisir", "voir")
  finsi
  si quoi = "saisir" et s.ouvrir.saisir <> nul
    appeler(s.ouvrir.saisir, cle, s.filtre)
  sinonsi s.ouvrir.voir <> nul
    appeler(s.ouvrir.voir, cle, s.filtre)
  finsi
retourner

&& ---------------------------------------------------------------- états

fonction RAD_EDITER(etat, titre, champs, lignes, filtre)
  && état PDF (zones entete, ligne, vide, pied) affiché dans une fenêtre ; renvoie son chemin
  locale t = titre
  si filtre <> nul et #filtre > 0
    locale l = {}
    pour chaque x dans filtre
      inserer(l, x.col + " = " + RAD_TEXTE(x.val, ""))
    suivant
    t = t + " (" + joindre(l, ", ") + ")"
  finsi
  locale pdf = systeme.nomtemporaire() + ".pdf"
  essayer
    locale r = rapport.debut(pdf, etat)
    r:entete("entete", {titre = t, nombre = #lignes})
    pour chaque l dans lignes
      locale v = {}
      pour k = 1 a #champs
        v["c" + k] = RAD_TEXTE(l[champs[k].cle], champs[k].genre)
      suivant
      r:ajoute("ligne", v)
    suivant
    si #lignes = 0
      r:ajoute("vide", {})
    finsi
    pdf = r:fin()
  capturer e
    radui.alerte("État impossible : " + e, "stop", titre)
    retourner nul
  finessayer
  RAD_PDF(pdf, t)
retourner pdf

procedure RAD_PDF(chemin, titre)
  && aperçu du PDF (visionneuse PDFium) ; à défaut, son chemin
  locale f = radui.fenetre{titre = titre + " - aperçu", largeur = 900, hauteur = 780, disposition = "bordure"}
  f.marge = 0
  f.espacement = 0
  locale v = f:ajouter(radui.pdf())
  v.ancrage = "centre"
  essayer
    v:ouvrir(chemin)
  capturer e
    f:fermer()
    radui.alerte("État enregistré : " + chemin, "information", titre)
    retourner
  finessayer
  f:premierplan()
retourner]]
