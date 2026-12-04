&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Concepteur de bases DuckDB : commun à wdlexis+ (menu Conception, clic sur un
&& fichier .duckdb du projet) et à l'atelier Lexis+ (même fichier, même code).
&&
&&   CB_OUVRIR(chemin, nouveau, sombre, dossier)
&&     chemin  : fichier .duckdb à ouvrir ("" : choisir dans une boîte de dialogue)
&&     nouveau : vrai pour créer une base (boîte « Enregistrer sous »)
&&     sombre  : thème sombre ; dossier : dossier proposé par les boîtes de dialogue
&&
&& Une seule fenêtre ; une base ouverte à la fois (la suivante remplace la précédente).
&& La base est attachée (ATTACH … AS cbN) à une base DuckDB en mémoire ; deux sessions
&& SQL travaillent dessus : une pour le concepteur, une pour l'onglet SQL (interruptible).
&&
&& Fonctions : arbre des objets (tables et colonnes, vues, index, séquences, macros,
&& schémas) filtrable ; structure des tables (colonnes, types, NOT NULL, défaut, clé
&& primaire, unicité, contraintes CHECK, commentaires, index, clés étrangères) avec
&& aperçu du SQL, appliquée par ALTER TABLE ou par reconstruction de la table ; données
&& (filtre, tri, pages, saisie, ajout et suppression de lignes, enregistrement) ;
&& éditeur SQL (scripts, exécution, plan, arrêt) ; schéma entité-relation ; DDL ;
&& informations ; import et export CSV / Parquet / JSON ; export, import et compactage
&& de la base.

&&
&& entrée
&&

procedure CB_OUVRIR(chemin, nouveau, sombre, dossier)
  globale cbase, cbui
  si cbui = nul
    cbui = paquet("interface")
  finsi
  si cbase = nul ou cbase.fen = nul
    CB_FENETRE(sombre = vrai, sisinon(dossier = nul, "", dossier))
  sinon
    si dossier <> nul et dossier <> ""
      cbase.dossier = dossier
    finsi
  finsi
  faire cas
  cas nouveau = vrai
    CB_NOUVELLE(nul)
  cas chemin = nul ou chemin = ""
    CB_OUVRIR_DIALOGUE(nul)
  autrement
    CB_ATTACHER(chemin)
  fincas
  && au premier plan : la boîte de fichiers rend sinon la main à la fenêtre de l'atelier
  si cbase <> nul et cbase.fen <> nul
    cbase.fen:premierplan()
  finsi
retourner

&&
&& fenêtre
&&

fonction CB_TYPES()
retourner {"INTEGER", "BIGINT", "SMALLINT", "TINYINT", "HUGEINT", "UBIGINT", "UINTEGER", "DOUBLE", "FLOAT", ;
           "DECIMAL(18,2)", "DECIMAL(18,4)", "VARCHAR", "BOOLEAN", "DATE", "TIME", "TIMESTAMP", "TIMESTAMPTZ", ;
           "INTERVAL", "UUID", "JSON", "BLOB", "BIT", "VARCHAR[]", "INTEGER[]", "MAP(VARCHAR, VARCHAR)"}

fonction CB_MENUS()
retourner { ;
  {"Base", {"Nouvelle base…", "Ouvrir une base…", "Fermer la base", "-", "Actualiser (F5)", "Informations", ;
            "Compacter la base", "-", "Exporter la base (dossier)…", "Importer une base exportée…", ;
            "Exporter le schéma SQL…", "-", "Fermer le concepteur"}}, ;
  {"Table", {"Nouvelle table…", "Structure de la table", "Renommer la table…", "Dupliquer la table…", ;
             "Vider la table…", "Supprimer la table…", "-", "Importer des données (CSV, Parquet, JSON)…", ;
             "Exporter les données…"}}, ;
  {"Objets", {"Nouvelle vue…", "Modifier la vue", "Nouvel index…", "Nouvelle séquence…", "Nouvelle macro…", ;
              "Nouveau schéma…", "-", "Supprimer l'objet sélectionné…"}}, ;
  {"Données", {"Afficher les données", "Enregistrer les modifications (Ctrl+S)", "Annuler les modifications", "-", ;
               "Ajouter une ligne", "Supprimer les lignes sélectionnées", "-", "Page précédente", "Page suivante"}}, ;
  {"Requête", {"Nouvelle requête", "Exécuter (F9)", "Exécuter la sélection", "Expliquer le plan", "Arrêter", "-", ;
               "Ouvrir un script…", "Enregistrer le script…"}}, ;
  {"Affichage", {"Structure", "Données", "SQL", "Schéma", "DDL", "Informations"}}, ;
  {"Aide", {"À propos du concepteur de bases"}}}

procedure CB_FENETRE(sombre, dossier)
  globale cbase
  cbase = {fen = nul, dossier = dossier, sombre = sombre, chemin = "", alias = "", n = 0, s = nul, sq = nul, ;
           tables = {}, vues = {}, index = {}, seqs = {}, macros = {}, schemas = {}, partable = {}, noeuds = {}, ;
           courant = nul, mode = "", origine = nul, page = 0, taillepage = 500, total = 0, supprimees = {}, ;
           donnees = nul, grille = nul, gres = nul, pagecourante = 1, attaches = {}}
  locale ui = cbui
  locale f = ui.fenetre{titre = "Concepteur de bases", largeur = 1320, hauteur = 840, disposition = "bordure", ;
                        sombre = sombre, densite = "compacte"}
  cbase.fen = f
  f.surfermeture = @CB_FERMETURE
  f.surtouchebas = @CB_TOUCHE
  locale m = f:ajouter(ui.barremenu())
  pour chaque g dans CB_MENUS()
    pour chaque e dans g[2]
      m:ajouter(g[1], e)
    suivant
  suivant
  m.surselection = @CB_MENU
  && barre d'outils
  locale b = f:ajouter(ui.rangee())
  b.ancrage = "haut"
  b.espacement = 2
  CB_OUTIL(b, "nouveau", "Nouvelle", "Nouvelle base DuckDB", @CB_NOUVELLE)
  CB_OUTIL(b, "ouvrir", "Ouvrir", "Ouvrir une base DuckDB", @CB_OUVRIR_DIALOGUE)
  CB_OUTIL(b, "actualiser", "Actualiser", "Relire la base (F5)", @CB_ACTUALISER)
  CB_ESPACE(b, 12)
  CB_OUTIL(b, "plus", "Table", "Nouvelle table", @CB_NOUVELLE_TABLE)
  CB_OUTIL(b, "plus", "Vue", "Nouvelle vue (modèle dans l'onglet SQL)", @CB_NOUVELLE_VUE)
  CB_OUTIL(b, "plus", "Index", "Nouvel index sur la table sélectionnée", @CB_NOUVEL_INDEX)
  CB_OUTIL(b, "supprimer", "Supprimer", "Supprimer l'objet sélectionné", @CB_SUPPRIMER_OBJET)
  CB_ESPACE(b, 12)
  CB_OUTIL(b, "executer", "Exécuter", "Exécuter le script de l'onglet SQL (F9)", @CB_EXECUTER)
  CB_OUTIL(b, "enregistrer", "Enregistrer", "Enregistrer les modifications des données (Ctrl+S)", @CB_DONNEES_ENREGISTRER)
  CB_ESPACE(b, 12)
  CB_OUTIL(b, "descendre", "Importer", "Importer un fichier CSV, Parquet ou JSON dans une table", @CB_IMPORTER)
  CB_OUTIL(b, "monter", "Exporter", "Exporter les données de la table ou de la vue", @CB_EXPORTER)
  CB_ESPACE(b, nul)
  cbase.lblbase = b:ajouter(ui.etiquette(""))
  cbase.lblbase.couleur = "#9CA3AF"
  && barre d'état
  locale p = f:ajouter(ui.rangee())
  p.ancrage = "bas"
  cbase.etat = p:ajouter(ui.etiquette("Ouvrez ou créez une base DuckDB."))
  cbase.etat.poids = 1
  cbase.lblmodif = p:ajouter(ui.etiquette(""))
  cbase.lblmodif.couleur = "#F59E0B"
  && gauche : filtre, arbre, fiche ; droite : onglets
  locale sep = f:ajouter(ui.separateur{vertical = vrai, position = 0.23})
  sep.ancrage = "centre"
  locale g = sep:ajouter(ui.conteneur("bordure"))
  cbase.filtre = g:ajouter(ui.saisie{indication = "Filtrer les objets…"})
  cbase.filtre.ancrage = "haut"
  cbase.filtre.surchangement = @CB_FILTRER
  locale sg = g:ajouter(ui.separateur{vertical = faux, position = 0.66})
  sg.ancrage = "centre"
  cbase.arbre = sg:ajouter(ui.arbre())
  cbase.arbre.surselection = @CB_ARBRE_CHOIX
  cbase.arbre.surdoubleclic = @CB_ARBRE_DOUBLE
  cbase.fiche = sg:ajouter(ui.markdown("Ouvrez une base (**Base › Ouvrir une base…**) ou créez-en une."))
  cbase.onglets = sep:ajouter(ui.onglets())
  cbase.onglets.surchangement = @CB_ONGLET
  CB_PAGE_STRUCTURE(cbase.onglets:ajouterpage("Structure", "bordure"))
  CB_PAGE_DONNEES(cbase.onglets:ajouterpage("Données", "bordure"))
  CB_PAGE_SQL(cbase.onglets:ajouterpage("SQL", "bordure"))
  CB_PAGE_SCHEMA(cbase.onglets:ajouterpage("Schéma", "bordure"))
  CB_PAGE_DDL(cbase.onglets:ajouterpage("DDL", "bordure"))
  CB_PAGE_INFOS(cbase.onglets:ajouterpage("Informations", "bordure"))
retourner

fonction CB_OUTIL(barre, icone, libelle, bulle, proc)
  && bouton à symbole (libellé en infobulle) ; icone = "" : bouton plat à libellé
  locale bt = nul
  si icone = ""
    bt = barre:ajouter(cbui.bouton(libelle, {plat = vrai}))
    bt.infobulle = bulle
  sinon
    bt = barre:ajouter(cbui.bouton(libelle, {icone = icone, bulle = bulle}))
  finsi
  bt.surclic = proc
retourner bt

procedure CB_ESPACE(barre, largeur)
  locale e = barre:ajouter(cbui.etiquette(""))
  si largeur = nul
    e.poids = 1
  sinon
    e.largeurfixe = largeur
  finsi
retourner

procedure CB_STATUT(t)
  si cbase <> nul et cbase.etat <> nul
    cbase.etat.libelle = t
  finsi
retourner

procedure CB_ERREUR(titre, e)
  && message d'erreur SQL lisible (sans le préfixe « sql : »)
  locale m = chaine(e)
  si commencepar(m, "sql : ")
    m = souschaine(m, 7)
  finsi
  CB_STATUT(titre + " : " + decouper(m, car(10))[1])
  si position("foreign key", minuscule(m)) > 0 et position("still referenced", minuscule(m)) > 0
    m = m + car(10) + car(10) + "Limite de DuckDB : modifier une colonne indexée (ou la clé) d'une ligne revient à la " + ;
        "supprimer puis la réinsérer, ce qui est refusé quand une autre table la référence. Supprimez l'index de cette " + ;
        "colonne (onglet Structure), ou modifiez d'abord les lignes qui la référencent."
  finsi
  cbui.alerte(titre + car(10) + car(10) + m, "stop", "Concepteur de bases")
retourner

procedure CB_FERMETURE(ev)
  CB_DETACHER()
  cbase.fen = nul
retourner

&&
&& pages
&&

procedure CB_PAGE_STRUCTURE(p)
  locale ui = cbui
  locale h = p:ajouter(ui.rangee())
  h.ancrage = "haut"
  h.espacement = 3
  h:ajouter(ui.etiquette("Table"))
  cbase.stnom = h:ajouter(ui.saisie{indication = "nom de la table"})
  cbase.stnom.largeurfixe = 190
  h:ajouter(ui.etiquette("Schéma"))
  cbase.stschema = h:ajouter(ui.saisie{texte = "main"})
  cbase.stschema.largeurfixe = 90
  h:ajouter(ui.etiquette("Commentaire"))
  cbase.stcomm = h:ajouter(ui.saisie{indication = "description de la table"})
  cbase.stcomm.poids = 1
  locale h2 = p:ajouter(ui.rangee())
  h2.ancrage = "haut"
  h2.espacement = 2
  CB_OUTIL(h2, "plus", "Colonne", "Ajouter une colonne", @CB_COL_AJOUTER)
  CB_OUTIL(h2, "moins", "Colonne", "Supprimer la colonne sélectionnée", @CB_COL_SUPPRIMER)
  CB_OUTIL(h2, "monter", "", "Monter la colonne (nouvelle table, ou reconstruction)", @CB_COL_MONTER)
  CB_OUTIL(h2, "descendre", "", "Descendre la colonne", @CB_COL_DESCENDRE)
  CB_ESPACE(h2, nul)
  cbase.stmode = h2:ajouter(ui.etiquette(""))
  cbase.stmode.couleur = "#9CA3AF"
  CB_OUTIL(h2, "", "Aperçu SQL", "Instructions qui seront exécutées", @CB_STRUCT_APERCU)
  CB_OUTIL(h2, "", "Appliquer", "Créer ou modifier la table", @CB_STRUCT_APPLIQUER)
  CB_OUTIL(h2, "", "Annuler", "Revenir à la structure enregistrée", @CB_STRUCT_ANNULER)
  locale s = p:ajouter(ui.separateur{vertical = faux, position = 0.56})
  s.ancrage = "centre"
  cbase.zonecols = s:ajouter(ui.conteneur("bordure"))
  cbase.stbas = s:ajouter(ui.onglets())
  locale pidx = cbase.stbas:ajouterpage("Index", "bordure")
  locale ri = pidx:ajouter(ui.rangee())
  ri.ancrage = "haut"
  CB_OUTIL(ri, "plus", "Index", "Ajouter un index", @CB_IDX_AJOUTER)
  CB_OUTIL(ri, "moins", "Index", "Supprimer l'index sélectionné", @CB_IDX_SUPPRIMER)
  locale li = ri:ajouter(ui.etiquette("Colonnes séparées par des virgules, ou expressions : lower(nom)"))
  li.couleur = "#9CA3AF"
  cbase.zoneidx = pidx:ajouter(ui.conteneur("bordure"))
  cbase.zoneidx.ancrage = "centre"
  locale pf = cbase.stbas:ajouterpage("Clés étrangères", "bordure")
  locale rf = pf:ajouter(ui.rangee())
  rf.ancrage = "haut"
  CB_OUTIL(rf, "plus", "Clé", "Ajouter une clé étrangère", @CB_FK_AJOUTER)
  CB_OUTIL(rf, "moins", "Clé", "Supprimer la clé étrangère sélectionnée", @CB_FK_SUPPRIMER)
  locale lf = rf:ajouter(ui.etiquette("La table référencée doit avoir une clé primaire ou unique sur les colonnes visées."))
  lf.couleur = "#9CA3AF"
  cbase.zonefk = pf:ajouter(ui.conteneur("bordure"))
  cbase.zonefk.ancrage = "centre"
  locale pc = cbase.stbas:ajouterpage("Contraintes de table", "bordure")
  locale lc = pc:ajouter(ui.etiquette("Contraintes CHECK sur plusieurs colonnes, une par ligne (sans le mot CHECK) :"))
  lc.ancrage = "haut"
  cbase.stchecks = pc:ajouter(ui.saisie{multiligne = vrai})
  cbase.stchecks.ancrage = "centre"
  locale pa = cbase.stbas:ajouterpage("SQL généré", "bordure")
  cbase.stsql = pa:ajouter(ui.markdown("Le bouton **Aperçu SQL** affiche ici les instructions à exécuter."))
  cbase.stsql.ancrage = "centre"
  CB_GRILLES_STRUCTURE(nul)
retourner

procedure CB_PAGE_DONNEES(p)
  locale ui = cbui
  locale h = p:ajouter(ui.rangee())
  h.ancrage = "haut"
  h.espacement = 3
  h:ajouter(ui.etiquette("Filtre"))
  cbase.dfiltre = h:ajouter(ui.saisie{indication = "condition SQL (WHERE), ex. ville = 'Lyon'"})
  cbase.dfiltre.poids = 2
  cbase.dfiltre.surtouchebas = @CB_DONNEES_TOUCHE
  h:ajouter(ui.etiquette("Tri"))
  cbase.dtri = h:ajouter(ui.saisie{indication = "ORDER BY, ex. nom desc"})
  cbase.dtri.poids = 1
  cbase.dtri.surtouchebas = @CB_DONNEES_TOUCHE
  CB_OUTIL(h, "", "Appliquer", "Relire avec ce filtre et ce tri (Entrée)", @CB_DONNEES_RELIRE)
  locale h2 = p:ajouter(ui.rangee())
  h2.ancrage = "haut"
  h2.espacement = 2
  CB_OUTIL(h2, "premier", "", "Première page", @CB_PAGE_PREMIERE)
  CB_OUTIL(h2, "precedent", "", "Page précédente", @CB_PAGE_PRECEDENTE)
  cbase.dpage = h2:ajouter(ui.etiquette(""))
  cbase.dpage.largeurfixe = 250
  CB_OUTIL(h2, "suivant", "", "Page suivante", @CB_PAGE_SUIVANTE)
  CB_OUTIL(h2, "dernier", "", "Dernière page", @CB_PAGE_DERNIERE)
  CB_ESPACE(h2, 14)
  CB_OUTIL(h2, "plus", "Ligne", "Ajouter une ligne (enregistrée avec le reste)", @CB_LIGNE_AJOUTER)
  CB_OUTIL(h2, "moins", "Lignes", "Supprimer les lignes sélectionnées (à l'enregistrement)", @CB_LIGNE_SUPPRIMER)
  CB_OUTIL(h2, "", "Enregistrer", "Écrire les modifications dans la base (Ctrl+S)", @CB_DONNEES_ENREGISTRER)
  CB_OUTIL(h2, "", "Annuler", "Abandonner les modifications non enregistrées", @CB_DONNEES_ANNULER)
  CB_ESPACE(h2, nul)
  locale aide = h2:ajouter(ui.etiquette("Cellule vide : NULL"))
  aide.couleur = "#9CA3AF"
  cbase.zonedon = p:ajouter(ui.conteneur("bordure"))
  cbase.zonedon.ancrage = "centre"
retourner

procedure CB_PAGE_SQL(p)
  locale ui = cbui
  locale h = p:ajouter(ui.rangee())
  h.ancrage = "haut"
  h.espacement = 2
  CB_OUTIL(h, "executer", "Exécuter", "Tout le script, ou la sélection (F9, Ctrl+Entrée)", @CB_EXECUTER)
  CB_OUTIL(h, "pasapas", "Sélection", "Exécuter seulement le texte sélectionné", @CB_EXECUTER_SELECTION)
  CB_OUTIL(h, "hierarchie", "Plan", "Plan d'exécution (EXPLAIN) de la requête", @CB_EXPLIQUER)
  CB_OUTIL(h, "arreter", "Arrêter", "Interrompre l'exécution en cours", @CB_ARRETER)
  CB_ESPACE(h, 12)
  CB_OUTIL(h, "nouveau", "", "Nouvelle requête (efface l'éditeur)", @CB_NOUVELLE_REQUETE)
  CB_OUTIL(h, "ouvrir", "", "Ouvrir un script .sql", @CB_SCRIPT_OUVRIR)
  CB_OUTIL(h, "enregistrer", "", "Enregistrer le script", @CB_SCRIPT_ENREGISTRER)
  CB_ESPACE(h, nul)
  locale s = p:ajouter(ui.separateur{vertical = faux, position = 0.48})
  s.ancrage = "centre"
  cbase.ed = s:ajouter(ui.editeur{minicarte = faux, onglets = faux, numeros = "simples"})
  cbase.ed:nouveau("requête.sql")
  cbase.ed:langage("sql")
  cbase.ed:fixertexte("-- Requêtes SQL sur la base ouverte (F9 : exécuter ; sélection : seulement elle)" + car(10) + ;
                      "-- Plusieurs instructions séparées par « ; » s'exécutent l'une après l'autre." + car(10) + car(10))
  locale b = s:ajouter(ui.conteneur("bordure"))
  locale r = b:ajouter(ui.rangee())
  r.ancrage = "haut"
  cbase.lblres = r:ajouter(ui.etiquette("Aucun résultat"))
  cbase.lblres.poids = 1
  CB_OUTIL(r, "", "Exporter en CSV…", "Enregistrer le résultat au format CSV dans un fichier", @CB_RESULTAT_CSV)
  cbase.zoneres = b:ajouter(ui.conteneur("bordure"))
  cbase.zoneres.ancrage = "centre"
retourner

procedure CB_PAGE_SCHEMA(p)
  locale ui = cbui
  locale h = p:ajouter(ui.rangee())
  h.ancrage = "haut"
  h.espacement = 2
  CB_OUTIL(h, "", "Disposer", "Disposition automatique", @CB_SCHEMA_DISPOSER)
  CB_OUTIL(h, "", "Ajuster", "Tout le schéma dans la vue (touche 0)", @CB_SCHEMA_AJUSTER)
  cbase.schvues = h:ajouter(ui.cases("Vues"))
  cbase.schvues.surchangement = @CB_SCHEMA_REFAIRE
  locale l = h:ajouter(ui.etiquette("Glisser une table pour la placer · double-clic : sa structure · flèches : clés étrangères"))
  l.couleur = "#9CA3AF"
  cbase.dia = p:ajouter(ui.diagramme{modifiable = faux, deplacable = vrai, direction = "droite"})
  cbase.dia.ancrage = "centre"
  cbase.dia.surselection = @CB_SCHEMA_CHOIX
  cbase.dia.surdoubleclic = @CB_SCHEMA_DOUBLE
retourner

procedure CB_PAGE_DDL(p)
  locale ui = cbui
  locale h = p:ajouter(ui.rangee())
  h.ancrage = "haut"
  CB_OUTIL(h, "", "Vers l'onglet SQL", "Copier cette définition dans l'éditeur SQL", @CB_DDL_VERS_SQL)
  cbase.ddlinfo = h:ajouter(ui.etiquette("Définition SQL de l'objet sélectionné"))
  cbase.ddlinfo.couleur = "#9CA3AF"
  cbase.ddl = p:ajouter(ui.editeur{minicarte = faux, onglets = faux, numeros = "simples"})
  cbase.ddl.ancrage = "centre"
  cbase.ddl:nouveau("ddl.sql")
  cbase.ddl:langage("sql")
  cbase.ddl:lecture(vrai)
retourner

procedure CB_PAGE_INFOS(p)
  locale ui = cbui
  locale h = p:ajouter(ui.rangee())
  h.ancrage = "haut"
  CB_OUTIL(h, "", "Actualiser", "Relire les informations", @CB_INFOS)
  CB_OUTIL(h, "", "Compacter", "Point de contrôle : écrit le journal (WAL) dans le fichier et libère la place", @CB_COMPACTER)
  CB_OUTIL(h, "", "Statistiques de la table", "SUMMARIZE : min, max, valeurs distinctes, nuls… (onglet SQL)", @CB_RESUMER)
  cbase.infos = p:ajouter(ui.markdown(""))
  cbase.infos.ancrage = "centre"
retourner

&&
&& base
&&

procedure CB_NOUVELLE(ev)
  locale p = cbui.enregistrerfichier{titre = "Nouvelle base DuckDB", dossier = cbase.dossier, nom = "base.duckdb", ;
                                    filtre = "Bases DuckDB|*.duckdb"}
  si p = nul
    retourner
  finsi
  si minuscule(fichier.extension(p)) = ""
    p = p + ".duckdb"
  finsi
  si fichier.existe(p)
    si non cbui.confirmer("« " + fichier.nom(p) + " » existe déjà : l'ouvrir ?", "question")
      retourner
    finsi
  finsi
  CB_ATTACHER(p)
retourner

procedure CB_OUVRIR_DIALOGUE(ev)
  locale p = cbui.ouvrirfichier{titre = "Ouvrir une base DuckDB", dossier = cbase.dossier, ;
                                filtre = "Bases DuckDB|*.duckdb;*.db;*.ddb|Tous les fichiers|*"}
  si p <> nul
    CB_ATTACHER(p)
  finsi
  cbase.fen:premierplan()
retourner

fonction CB_LIT(v)
  && littéral SQL : 'texte' (apostrophes doublées)
retourner "'" + remplacertexte(chaine(v), "'", "''") + "'"

fonction CB_ID(n)
  && identifiant SQL entre guillemets
retourner car(34) + remplacertexte(chaine(n), car(34), car(34) + car(34)) + car(34)

fonction CB_QN(schema, nom)
  && nom qualifié complet : "cbN"."schema"."nom"
retourner CB_ID(cbase.alias) + "." + CB_ID(schema) + "." + CB_ID(nom)

fonction CB_SQL(sql)
  && exécute une instruction dans la session du concepteur ; lève l'erreur DuckDB
retourner cbase.s:requete(sql)

procedure CB_ATTACHER(chemin)
  && ouvre (ou crée) la base : ATTACH sur une base DuckDB en mémoire, deux sessions
  si cbase.chemin <> "" et cbase.chemin = chemin
    CB_ACTUALISER(nul)
    retourner
  finsi
  si non CB_DONNEES_ABANDON_OK()
    retourner
  finsi
  CB_DETACHER()
  si base() = ""
    ouvrirbase(":memoire:")
  finsi
  cbase.n += 1
  locale al = "cb" + entier(systeme.horloge() * 10) % 100000 + "_" + cbase.n
  locale s = nul
  essayer
    requete("ATTACH " + CB_LIT(chemin) + " AS " + al)
    s = sessionsql()
    s:requete("USE " + al)
  capturer e
    CB_ERREUR("Ouverture impossible de « " + fichier.nom(chemin) + " »", e)
    retourner
  finessayer
  cbase.s = s
  cbase.sq = sessionsql()
  cbase.sq:requete("USE " + al)
  cbase.chemin = chemin
  cbase.alias = al
  cbase.courant = nul
  cbase.fen.titre = "Concepteur de bases - " + fichier.nom(chemin)
  cbase.lblbase.libelle = chemin
  CB_ACTUALISER(nul)
  CB_STATUT("Base ouverte : " + chemin)
retourner

procedure CB_DETACHER
  && ferme la base courante (sessions, DETACH)
  si cbase = nul ou cbase.alias = ""
    retourner
  finsi
  essayer
    cbase.sq:annuler()
    cbase.sq:fermer()
  capturer e
  finessayer
  essayer
    cbase.s:fermer()
  capturer e
  finessayer
  essayer
    requete("DETACH " + cbase.alias)
  capturer e
  finessayer
  cbase.alias = ""
  cbase.chemin = ""
  cbase.s = nul
  cbase.sq = nul
  cbase.courant = nul
  cbase.tables = {}
  cbase.vues = {}
retourner

procedure CB_FERMER_BASE
  si non CB_DONNEES_ABANDON_OK()
    retourner
  finsi
  CB_DETACHER()
  cbase.arbre:vider()
  cbase.fiche.valeur = "Aucune base ouverte."
  cbase.lblbase.libelle = ""
  cbase.fen.titre = "Concepteur de bases"
  cbase.dia:vider()
  CB_STATUT("Base fermée.")
retourner

fonction CB_OUVERTE()
  si cbase.alias = ""
    CB_STATUT("Ouvrez d'abord une base (Base › Ouvrir une base…).")
    retourner faux
  finsi
retourner vrai

&&
&& catalogue
&&

fonction CB_LISTE(t)
  && « a|b|c » -> {"a", "b", "c"} ; "" -> {}
  si t = nul ou t = ""
    retourner {}
  finsi
retourner decouper(t, "|")

procedure CB_CATALOGUE
  && lit tables, colonnes, contraintes, index, vues, séquences, macros et schémas
  locale a = CB_LIT(cbase.alias)
  locale tables = {}
  locale partable = {}
  pour chaque r dans CB_SQL("select schema_name as s, table_name as t, estimated_size as n, coalesce(comment, '') as c, sql " + ;
                            "from duckdb_tables() where database_name = " + a + " and not internal and not temporary order by 1, 2")
    locale t = {schema = r.S, nom = r.T, lignes = r.N, commentaire = r.C, sql = r.SQL, colonnes = {}, pk = {}, ;
                uniques = {}, checks = {}, fks = {}, index = {}, genre = "table"}
    inserer(tables, t)
    partable[r.S + "." + r.T] = t
  suivant
  pour chaque r dans CB_SQL("select schema_name as s, table_name as t, column_name as c, data_type as ty, is_nullable as nl, " + ;
                            "column_default as d, coalesce(comment, '') as cm from duckdb_columns() where database_name = " + a + ;
                            " and not internal order by schema_name, table_name, column_index")
    locale t = partable[r.S + "." + r.T]
    si t <> nul
      inserer(t.colonnes, {nom = r.C, type = r.TY, requis = non r.NL, defaut = sisinon(r.D = nul, "", r.D), ;
                           commentaire = r.CM, pk = faux, unique = faux, check = ""})
    finsi
  suivant
  pour chaque r dans CB_SQL("select schema_name as s, table_name as t, constraint_type as ty, " + ;
                            "array_to_string(constraint_column_names, '|') as cols, coalesce(referenced_table, '') as rt, " + ;
                            "array_to_string(referenced_column_names, '|') as rc, coalesce(expression, '') as ex, " + ;
                            "constraint_text as tx from duckdb_constraints() where database_name = " + a)
    locale t = partable[r.S + "." + r.T]
    si t = nul
      boucler
    finsi
    locale cols = CB_LISTE(r.COLS)
    faire cas
    cas r.TY = "PRIMARY KEY"
      t.pk = cols
      pour chaque c dans t.colonnes
        si contient(cols, c.nom)
          c.pk = vrai
        finsi
      suivant
    cas r.TY = "UNIQUE"
      si #cols = 1
        pour chaque c dans t.colonnes
          si c.nom = cols[1]
            c.unique = vrai
          finsi
        suivant
      sinon
        inserer(t.uniques, cols)
      finsi
    cas r.TY = "CHECK"
      locale ex = r.EX
      si ex = ""
        ex = r.TX
        si commencepar(majuscule(ex), "CHECK")
          ex = rogner(souschaine(ex, 6))
        finsi
      finsi
      si #cols = 1 et CB_COLONNE(t, cols[1]) <> nul et CB_COLONNE(t, cols[1]).check = ""
        CB_COLONNE(t, cols[1]).check = CB_SANS_PARENTHESES(ex)
      sinon
        inserer(t.checks, CB_SANS_PARENTHESES(ex))
      finsi
    cas r.TY = "FOREIGN KEY"
      inserer(t.fks, {colonnes = joindre(cols, ", "), table = r.RT, refs = joindre(CB_LISTE(r.RC), ", ")})
    fincas
  suivant
  locale index = {}
  pour chaque r dans CB_SQL("select schema_name as s, index_name as i, table_name as t, is_unique as u, sql, " + ;
                            "cast(expressions as varchar) as ex from duckdb_indexes() where database_name = " + a + " order by 1, 2")
    locale ex = sisinon(r.EX = nul, "", r.EX)
    si commencepar(ex, "[") et finitpar(ex, "]")
      ex = souschaine(ex, 2, longueur(ex) - 2)
    finsi
    locale ix = {schema = r.S, nom = r.I, table = r.T, unique = r.U, sql = sisinon(r.SQL = nul, "", r.SQL), colonnes = ex, genre = "index"}
    inserer(index, ix)
    locale t = partable[r.S + "." + r.T]
    si t <> nul
      inserer(t.index, ix)
    finsi
  suivant
  locale vues = {}
  pour chaque r dans CB_SQL("select schema_name as s, view_name as v, sql, coalesce(comment, '') as c from duckdb_views() " + ;
                            "where database_name = " + a + " and not internal and not temporary order by 1, 2")
    inserer(vues, {schema = r.S, nom = r.V, sql = r.SQL, commentaire = r.C, genre = "vue", colonnes = {}})
  suivant
  pour chaque r dans CB_SQL("select schema_name as s, table_name as t, column_name as c, data_type as ty from duckdb_columns() " + ;
                            "where database_name = " + a + " and table_name in (select view_name from duckdb_views() where database_name = " + a + ;
                            ") order by column_index")
    pour chaque v dans vues
      si v.schema = r.S et v.nom = r.T
        inserer(v.colonnes, {nom = r.C, type = r.TY})
      finsi
    suivant
  suivant
  locale seqs = {}
  pour chaque r dans CB_SQL("select schema_name as s, sequence_name as n, start_value as d, increment_by as i, last_value as l, sql " + ;
                            "from duckdb_sequences() where database_name = " + a + " order by 1, 2")
    inserer(seqs, {schema = r.S, nom = r.N, debut = r.D, pas = r.I, dernier = r.L, sql = r.SQL, genre = "sequence"})
  suivant
  locale macros = {}
  pour chaque r dans CB_SQL("select schema_name as s, function_name as n, function_type as ty, array_to_string(parameters, ', ') as p, " + ;
                            "macro_definition as d from duckdb_functions() where database_name = " + a + ;
                            " and not internal and function_type in ('macro', 'table_macro') order by 1, 2")
    inserer(macros, {schema = r.S, nom = r.N, table = r.TY = "table_macro", parametres = sisinon(r.P = nul, "", r.P), ;
                     definition = sisinon(r.D = nul, "", r.D), genre = "macro"})
  suivant
  locale schemas = {}
  pour chaque r dans CB_SQL("select schema_name as s from duckdb_schemas() where database_name = " + a + ;
                            " and schema_name not in ('information_schema', 'pg_catalog') order by 1")
    inserer(schemas, r.S)
  suivant
  cbase.tables = tables
  cbase.partable = partable
  cbase.index = index
  cbase.vues = vues
  cbase.seqs = seqs
  cbase.macros = macros
  cbase.schemas = schemas
retourner

fonction CB_SANS_PARENTHESES(ex)
  && « ((x > 0)) » -> « x > 0 » quand les parenthèses entourent toute l'expression
  locale e = rogner(ex)
  tantque commencepar(e, "(") et finitpar(e, ")") et CB_PARENTHESE_FERMANTE(e) = longueur(e)
    e = rogner(souschaine(e, 2, longueur(e) - 2))
  fintantque
retourner e

fonction CB_PARENTHESE_FERMANTE(e)
  && position de la parenthèse qui ferme la première
  locale niveau = 0
  pour i = 1 a longueur(e)
    locale ch = souschaine(e, i, 1)
    si ch = "("
      niveau += 1
    sinonsi ch = ")"
      niveau -= 1
      si niveau = 0
        retourner i
      finsi
    finsi
  suivant
retourner 0

fonction CB_COLONNE(t, nom)
  pour chaque c dans t.colonnes
    si c.nom = nom
      retourner c
    finsi
  suivant
retourner nul

fonction CB_NOM_AFFICHE(o)
  && « nom », ou « schéma.nom » hors du schéma main
  si o.schema = "main"
    retourner o.nom
  finsi
retourner o.schema + "." + o.nom

procedure CB_ACTUALISER(ev)
  si non CB_OUVERTE()
    retourner
  finsi
  essayer
    CB_CATALOGUE()
  capturer e
    CB_ERREUR("Lecture du catalogue", e)
    retourner
  finessayer
  CB_REMPLIR_ARBRE()
  && l'objet courant est relu (sa structure a pu changer)
  si cbase.courant <> nul
    locale o = CB_RETROUVER(cbase.courant)
    cbase.courant = o
    si o <> nul
      CB_AFFICHER_OBJET(o)
    finsi
  finsi
  si cbase.courant = nul
    CB_GRILLES_STRUCTURE(nul)
    CB_DDL_TEXTE("", "Sélectionnez un objet dans l'arbre.")
    cbase.fiche.valeur = CB_FICHE_BASE()
  finsi
  CB_INFOS(nul)
  CB_SCHEMA_DESSINER(vrai)
  CB_STATUT(#cbase.tables + " table(s), " + #cbase.vues + " vue(s), " + #cbase.index + " index.")
retourner

fonction CB_RETROUVER(o)
  && même objet dans le catalogue relu (nul s'il n'existe plus)
  locale l = {}
  faire cas
  cas o.genre = "table"
    retourner cbase.partable[o.schema + "." + o.nom]
  cas o.genre = "vue"
    l = cbase.vues
  cas o.genre = "index"
    l = cbase.index
  cas o.genre = "sequence"
    l = cbase.seqs
  cas o.genre = "macro"
    l = cbase.macros
  fincas
  pour chaque x dans l
    si x.schema = o.schema et x.nom = o.nom
      retourner x
    finsi
  suivant
retourner nul

&&
&& arbre
&&

procedure CB_NOEUD(chemin, info, icone, couleur)
  cbase.arbre:ajouter(chemin)
  cbase.noeuds[joindre(chemin, cbui.sep)] = info
  si icone <> nul
    cbase.arbre:icone(chemin, icone, couleur)
  finsi
retourner

fonction CB_GARDER(nom)
  locale f = minuscule(rogner(chaine(sisinon(cbase.filtre.valeur = nul, "", cbase.filtre.valeur))))
retourner f = "" ou f $ minuscule(nom)

procedure CB_REMPLIR_ARBRE
  cbase.arbre:vider()
  cbase.noeuds = {}
  locale gt = "Tables (" + #cbase.tables + ")"
  CB_NOEUD({gt}, {genre = "groupe", quoi = "tables"}, "sql", "#3B82F6")
  pour chaque t dans cbase.tables
    si CB_GARDER(t.nom)
      locale lib = CB_NOM_AFFICHE(t) + sisinon(t.lignes = nul ou t.lignes = 0, "", "   " + CB_NB(t.lignes))
      CB_NOEUD({gt, lib}, t, "texte", "#3B82F6")
      pour chaque c dans t.colonnes
        locale m = sisinon(c.pk, "  · clé", "") + sisinon(c.requis et non c.pk, "  · requis", "")
        CB_NOEUD({gt, lib, c.nom + "  " + minuscule(c.type) + m}, t, nul, nul)
      suivant
    finsi
  suivant
  cbase.arbre:deplier({gt})
  locale gv = "Vues (" + #cbase.vues + ")"
  CB_NOEUD({gv}, {genre = "groupe", quoi = "vues"}, "sql", "#14B8A6")
  pour chaque v dans cbase.vues
    si CB_GARDER(v.nom)
      CB_NOEUD({gv, CB_NOM_AFFICHE(v)}, v, "code", "#14B8A6")
    finsi
  suivant
  locale gi = "Index (" + #cbase.index + ")"
  CB_NOEUD({gi}, {genre = "groupe", quoi = "index"}, "sql", "#A855F7")
  pour chaque ix dans cbase.index
    si CB_GARDER(ix.nom) ou CB_GARDER(ix.table)
      CB_NOEUD({gi, ix.nom + "  (" + ix.table + ")"}, ix, "rechercher", "#A855F7")
    finsi
  suivant
  si #cbase.seqs > 0
    locale gs = "Séquences (" + #cbase.seqs + ")"
    CB_NOEUD({gs}, {genre = "groupe", quoi = "sequences"}, "sql", "#F59E0B")
    pour chaque q dans cbase.seqs
      CB_NOEUD({gs, CB_NOM_AFFICHE(q)}, q, "suivant", "#F59E0B")
    suivant
  finsi
  si #cbase.macros > 0
    locale gm = "Macros (" + #cbase.macros + ")"
    CB_NOEUD({gm}, {genre = "groupe", quoi = "macros"}, "sql", "#E5484D")
    pour chaque mc dans cbase.macros
      CB_NOEUD({gm, CB_NOM_AFFICHE(mc) + "(" + mc.parametres + ")"}, mc, "code", "#E5484D")
    suivant
  finsi
  si #cbase.schemas > 1
    locale gsc = "Schémas (" + #cbase.schemas + ")"
    CB_NOEUD({gsc}, {genre = "groupe", quoi = "schemas"}, "dossier", nul)
    pour chaque sc dans cbase.schemas
      CB_NOEUD({gsc, sc}, {genre = "schema", nom = sc, schema = sc}, "dossier", nul)
    suivant
  finsi
retourner

procedure CB_FILTRER(ev)
  si cbase.alias <> ""
    CB_REMPLIR_ARBRE()
  finsi
retourner

fonction CB_NOEUD_EV(ev)
  si ev = nul ou ev.texte = nul
    retourner nul
  finsi
retourner cbase.noeuds[ev.texte]

procedure CB_ARBRE_CHOIX(ev)
  locale o = CB_NOEUD_EV(ev)
  si o = nul
    retourner
  finsi
  si o.genre = "groupe" ou o.genre = "schema"
    cbase.fiche.valeur = CB_FICHE_BASE()
    retourner
  finsi
  si o.genre = "table" et cbase.courant <> nul et cbase.courant.genre = "table" et cbase.courant.nom = o.nom et ;
     cbase.courant.schema = o.schema et cbase.mode = "table"
    retourner                  && même table (clic sur une de ses colonnes)
  finsi
  si non CB_DONNEES_ABANDON_OK()
    retourner
  finsi
  cbase.courant = o
  CB_AFFICHER_OBJET(o)
retourner

procedure CB_ARBRE_DOUBLE(ev)
  locale o = CB_NOEUD_EV(ev)
  si o = nul
    o = cbase.courant         && le premier clic l'a déjà choisi
  finsi
  si o = nul
    retourner
  finsi
  faire cas
  cas o.genre = "table" ou o.genre = "vue"
    cbase.onglets.valeur = 2
    CB_DONNEES_CHARGER(1)
  cas o.genre = "macro" ou o.genre = "index" ou o.genre = "sequence"
    cbase.onglets.valeur = 5
  fincas
retourner

procedure CB_AFFICHER_OBJET(o)
  cbase.fiche.valeur = CB_FICHE(o)
  CB_DDL_TEXTE(CB_DDL(o), CB_GENRE_LIB(o.genre) + " " + CB_NOM_AFFICHE(o))
  faire cas
  cas o.genre = "table"
    CB_STRUCTURE_TABLE(o)
    cbase.donnees = nul
    cbase.dfiltre.valeur = ""
    cbase.dtri.valeur = ""
    si CB_PAGE_ACTIVE() = 2
      CB_DONNEES_CHARGER(1)
    finsi
    cbase.dia:selectionner("T:" + o.schema + "." + o.nom)
  cas o.genre = "vue"
    CB_STRUCTURE_VUE(o)
    cbase.donnees = nul
    cbase.dfiltre.valeur = ""
    cbase.dtri.valeur = ""
    si CB_PAGE_ACTIVE() = 2
      CB_DONNEES_CHARGER(1)
    finsi
  fincas
retourner

fonction CB_GENRE_LIB(g)
  locale l = {table = "Table", vue = "Vue", index = "Index", sequence = "Séquence", macro = "Macro", schema = "Schéma"}
  locale r = l[majuscule(g)]
retourner sisinon(r = nul, g, r)

fonction CB_NB(n)
  && 1234567 -> « 1 234 567 »
  si n = nul
    retourner ""
  finsi
  locale s = chaine(entier(n))
  locale r = ""
  tantque longueur(s) > 3
    r = " " + droite(s, 3) + r
    s = gauche(s, longueur(s) - 3)
  fintantque
retourner s + r

fonction CB_FICHE(o)
  locale nl = car(10)
  locale md = "### " + CB_GENRE_LIB(o.genre) + " " + CB_NOM_AFFICHE(o) + nl
  faire cas
  cas o.genre = "table"
    md = md + CB_NB(o.lignes) + " ligne(s) · " + #o.colonnes + " colonne(s)" + nl + nl
    si o.commentaire <> ""
      md = md + "_" + o.commentaire + "_" + nl + nl
    finsi
    pour chaque c dans o.colonnes
      md = md + "- `" + c.nom + "` " + minuscule(c.type) + sisinon(c.pk, " **PK**", "") + sisinon(c.requis et non c.pk, " requis", "") + ;
           sisinon(c.unique, " unique", "") + nl
    suivant
    pour chaque fk dans o.fks
      md = md + "- clé (" + fk.colonnes + ") → **" + fk.table + "** (" + fk.refs + ")" + nl
    suivant
    md = md + nl + "Double-clic : données."
  cas o.genre = "vue"
    pour chaque c dans o.colonnes
      md = md + "- `" + c.nom + "` " + minuscule(c.type) + nl
    suivant
    md = md + nl + "Double-clic : données ; Objets › Modifier la vue."
  cas o.genre = "index"
    md = md + sisinon(o.unique, "Index **unique** ", "Index ") + "sur **" + o.table + "** (" + o.colonnes + ")"
  cas o.genre = "sequence"
    md = md + "Début " + chaine(o.debut) + " · pas " + chaine(o.pas) + sisinon(o.dernier = nul, "", " · dernière valeur " + chaine(o.dernier))
  cas o.genre = "macro"
    md = md + sisinon(o.table, "Macro de table", "Macro") + " (" + o.parametres + ")" + nl + nl + "```sql" + nl + o.definition + nl + "```"
  fincas
retourner md

fonction CB_FICHE_BASE()
  si cbase.alias = ""
    retourner "Aucune base ouverte."
  finsi
  locale nl = car(10)
retourner "### " + fichier.nom(cbase.chemin) + nl + #cbase.tables + " table(s) · " + #cbase.vues + " vue(s) · " + ;
          #cbase.index + " index · " + #cbase.seqs + " séquence(s) · " + #cbase.macros + " macro(s)" + nl + nl + ;
          "Clic : structure ; double-clic : données."

&&
&& DDL
&&

fonction CB_DDL(o)
  locale nl = car(10)
  faire cas
  cas o.genre = "table"
    locale d = sisinon(o.sql = nul, "", o.sql)
    pour chaque ix dans o.index
      d = d + nl + ix.sql
    suivant
    si o.commentaire <> ""
      d = d + nl + "COMMENT ON TABLE " + CB_ID(o.schema) + "." + CB_ID(o.nom) + " IS " + CB_LIT(o.commentaire) + ";"
    finsi
    pour chaque c dans o.colonnes
      si c.commentaire <> ""
        d = d + nl + "COMMENT ON COLUMN " + CB_ID(o.schema) + "." + CB_ID(o.nom) + "." + CB_ID(c.nom) + " IS " + CB_LIT(c.commentaire) + ";"
      finsi
    suivant
    retourner d
  cas o.genre = "vue" ou o.genre = "index" ou o.genre = "sequence"
    retourner sisinon(o.sql = nul, "", o.sql)
  cas o.genre = "macro"
    retourner "CREATE MACRO " + CB_ID(o.schema) + "." + CB_ID(o.nom) + "(" + o.parametres + ") AS " + ;
              sisinon(o.table, "TABLE ", "") + o.definition + ";"
  fincas
retourner ""

procedure CB_DDL_TEXTE(t, info)
  cbase.ddl:lecture(faux)
  cbase.ddl:fixertexte(t)
  cbase.ddl:lecture(vrai)
  cbase.ddlinfo.libelle = info
retourner

procedure CB_DDL_VERS_SQL(ev)
  locale t = cbase.ddl:texte()
  si rogner(t) = ""
    retourner
  finsi
  CB_SQL_INSERER(t)
retourner

procedure CB_SQL_INSERER(t)
  && ajoute du SQL à la fin de l'éditeur et montre l'onglet SQL
  locale x = cbase.ed:texte()
  cbase.ed:fixertexte(x + sisinon(finitpar(x, car(10)) ou x = "", "", car(10)) + t + car(10))
  cbase.onglets.valeur = 3
  cbase.ed:aller(10000, 1)
retourner

&&
&& structure
&&

procedure CB_GRILLES_STRUCTURE(t)
  && grilles colonnes, index et clés étrangères pour la table t (nul : vides)
  locale ui = cbui
  si cbase.gcols <> nul
    cbase.gcols:detruire()
  finsi
  locale types = CB_TYPES()
  si t <> nul
    pour chaque c dans t.colonnes
      si non contient(types, c.type)
        inserer(types, c.type)
      finsi
    suivant
  finsi
  locale g = cbase.zonecols:ajouter(ui.grille())
  g.ancrage = "centre"
  locale co = g:ajoutercolonne{nom = "orig", titre = "orig", largeur = 10}
  co.visible = faux
  g:fixermodecolonne("orig", "lecture")
  g:ajoutercolonne{nom = "nom", titre = "Colonne", largeur = 150}
  g:ajoutercolonne{nom = "type", titre = "Type", largeur = 150, genre = "combo", choix = types}
  g:ajoutercolonne{nom = "requis", titre = "Requis", largeur = 88, genre = "case"}
  g:ajoutercolonne{nom = "pk", titre = "Clé", largeur = 64, genre = "case"}
  g:ajoutercolonne{nom = "unique", titre = "Unique", largeur = 88, genre = "case"}
  g:ajoutercolonne{nom = "defaut", titre = "Défaut", largeur = 130}
  g:ajoutercolonne{nom = "check", titre = "Vérification (CHECK)", largeur = 170}
  g:ajoutercolonne{nom = "commentaire", titre = "Commentaire", largeur = 220}
  g:fixermodifiable(vrai)
  cbase.gcols = g
  si t <> nul
    pour chaque c dans t.colonnes
      g:ajouterligne(c.nom, c.nom, c.type, sisinon(c.requis, "1", "0"), sisinon(c.pk, "1", "0"), sisinon(c.unique, "1", "0"), ;
                     c.defaut, c.check, c.commentaire)
    suivant
  finsi
  && index
  si cbase.gidx <> nul
    cbase.gidx:detruire()
  finsi
  locale gi = cbase.zoneidx:ajouter(ui.grille())
  gi.ancrage = "centre"
  locale oi = gi:ajoutercolonne{nom = "orig", titre = "orig", largeur = 10}
  oi.visible = faux
  gi:fixermodecolonne("orig", "lecture")
  gi:ajoutercolonne{nom = "nom", titre = "Index", largeur = 200}
  gi:ajoutercolonne{nom = "colonnes", titre = "Colonnes ou expressions", largeur = 320}
  gi:ajoutercolonne{nom = "unique", titre = "Unique", largeur = 88, genre = "case"}
  gi:fixermodifiable(vrai)
  cbase.gidx = gi
  si t <> nul
    pour chaque ix dans t.index
      gi:ajouterligne(ix.nom + "|" + ix.colonnes + "|" + sisinon(ix.unique, "1", "0"), ix.nom, ix.colonnes, sisinon(ix.unique, "1", "0"))
    suivant
  finsi
  && clés étrangères
  si cbase.gfk <> nul
    cbase.gfk:detruire()
  finsi
  locale gf = cbase.zonefk:ajouter(ui.grille())
  gf.ancrage = "centre"
  locale noms = {}
  pour chaque x dans cbase.tables
    inserer(noms, x.nom)
  suivant
  gf:ajoutercolonne{nom = "colonnes", titre = "Colonnes de cette table", largeur = 220}
  gf:ajoutercolonne{nom = "table", titre = "Table référencée", largeur = 180, genre = "combo", choix = noms}
  gf:ajoutercolonne{nom = "refs", titre = "Colonnes référencées", largeur = 220}
  gf:fixermodifiable(vrai)
  cbase.gfk = gf
  si t <> nul
    pour chaque fk dans t.fks
      gf:ajouterligne(fk.colonnes, fk.table, fk.refs)
    suivant
  finsi
retourner

procedure CB_STRUCTURE_TABLE(t)
  cbase.mode = "table"
  cbase.origine = t
  cbase.stnom.valeur = t.nom
  cbase.stschema.valeur = t.schema
  cbase.stcomm.valeur = t.commentaire
  cbase.stchecks.valeur = joindre(t.checks, car(10))
  cbase.stmode.libelle = "Table existante : ALTER TABLE, ou reconstruction si les contraintes changent"
  CB_GRILLES_STRUCTURE(t)
  cbase.stsql.valeur = "Modifiez les colonnes, index et clés, puis **Aperçu SQL** ou **Appliquer**."
retourner

procedure CB_STRUCTURE_VUE(v)
  && colonnes d'une vue (lecture seule)
  cbase.mode = "vue"
  cbase.origine = v
  cbase.stnom.valeur = v.nom
  cbase.stschema.valeur = v.schema
  cbase.stcomm.valeur = v.commentaire
  cbase.stchecks.valeur = ""
  cbase.stmode.libelle = "Vue : modifiez sa définition (Objets › Modifier la vue)"
  CB_GRILLES_STRUCTURE(nul)
  pour chaque c dans v.colonnes
    cbase.gcols:ajouterligne(c.nom, c.nom, c.type, "0", "0", "0", "", "", "")
  suivant
  cbase.gcols:fixermodifiable(faux)
retourner

procedure CB_NOUVELLE_TABLE(ev)
  si non CB_OUVERTE() ou non CB_DONNEES_ABANDON_OK()
    retourner
  finsi
  cbase.mode = "nouvelle"
  cbase.origine = nul
  cbase.courant = nul
  cbase.stnom.valeur = "nouvelle_table"
  cbase.stschema.valeur = "main"
  cbase.stcomm.valeur = ""
  cbase.stchecks.valeur = ""
  cbase.stmode.libelle = "Nouvelle table : Appliquer pour la créer"
  CB_GRILLES_STRUCTURE(nul)
  cbase.gcols:ajouterligne("", "id", "INTEGER", "1", "1", "0", "", "", "")
  cbase.gcols:ajouterligne("", "libelle", "VARCHAR", "0", "0", "0", "", "", "")
  cbase.onglets.valeur = 1
  cbase.stnom:focus()
  cbase.stsql.valeur = "Nommez la table, décrivez ses colonnes, puis **Appliquer**."
  CB_STATUT("Nouvelle table.")
retourner

procedure CB_COL_AJOUTER(ev)
  si cbase.mode = "vue"
    retourner
  finsi
  cbase.gcols:ajouterligne("", "colonne" + (cbase.gcols:nombre() + 1), "VARCHAR", "0", "0", "0", "", "", "")
  cbase.gcols:selectionner(cbase.gcols:nombre())
retourner

procedure CB_COL_SUPPRIMER(ev)
  locale i = cbase.gcols:selection()
  si i = nul ou i < 1 ou cbase.mode = "vue"
    CB_STATUT("Sélectionnez une colonne.")
    retourner
  finsi
  cbase.gcols:supprimerligne(i)
retourner

procedure CB_COL_MONTER(ev)
  CB_COL_DEPLACER(-1)
retourner

procedure CB_COL_DESCENDRE(ev)
  CB_COL_DEPLACER(1)
retourner

procedure CB_COL_DEPLACER(d)
  locale g = cbase.gcols
  locale i = g:selection()
  si i = nul ou i < 1 ou i + d < 1 ou i + d > g:nombre() ou cbase.mode = "vue"
    retourner
  finsi
  locale a = CB_LIGNE_GRILLE(g, i, 9)
  locale b = CB_LIGNE_GRILLE(g, i + d, 9)
  pour k = 1 a 9
    g:fixercellule(i, k, b[k])
    g:fixercellule(i + d, k, a[k])
  suivant
  g:selectionner(i + d)
retourner

fonction CB_LIGNE_GRILLE(g, i, n)
  locale l = {}
  pour k = 1 a n
    inserer(l, chaine(sisinon(g:cellule(i, k) = nul, "", g:cellule(i, k))))
  suivant
retourner l

procedure CB_IDX_AJOUTER(ev)
  si cbase.mode = "vue"
    retourner
  finsi
  locale col = ""
  locale i = cbase.gcols:selection()
  si i <> nul et i >= 1
    col = cbase.gcols:cellule(i, "nom")
  finsi
  cbase.gidx:ajouterligne("", "idx_" + rogner(chaine(cbase.stnom.valeur)) + sisinon(col = "", "", "_" + col), col, "0")
  cbase.stbas.valeur = 1
retourner

procedure CB_IDX_SUPPRIMER(ev)
  locale i = cbase.gidx:selection()
  si i <> nul et i >= 1
    cbase.gidx:supprimerligne(i)
  finsi
retourner

procedure CB_FK_AJOUTER(ev)
  si cbase.mode = "vue"
    retourner
  finsi
  cbase.gfk:ajouterligne("", "", "")
  cbase.stbas.valeur = 2
retourner

procedure CB_FK_SUPPRIMER(ev)
  locale i = cbase.gfk:selection()
  si i <> nul et i >= 1
    cbase.gfk:supprimerligne(i)
  finsi
retourner

fonction CB_VRAI(v)
retourner v = "1" ou v = vrai ou minuscule(chaine(v)) = "vrai" ou minuscule(chaine(v)) = "true"

fonction CB_CELLULE(g, i, c)
  locale v = g:cellule(i, c)
retourner sisinon(v = nul, "", rogner(chaine(v)))

fonction CB_COLONNES_GRILLE()
  && colonnes voulues : {orig, nom, type, requis, pk, unique, defaut, check, commentaire}
  locale l = {}
  locale g = cbase.gcols
  pour i = 1 a g:nombre()
    locale nom = CB_CELLULE(g, i, "nom")
    si nom <> ""
      inserer(l, {orig = CB_CELLULE(g, i, "orig"), nom = nom, type = sisinon(CB_CELLULE(g, i, "type") = "", "VARCHAR", CB_CELLULE(g, i, "type")), ;
                  requis = CB_VRAI(g:cellule(i, "requis")), pk = CB_VRAI(g:cellule(i, "pk")), unique = CB_VRAI(g:cellule(i, "unique")), ;
                  defaut = CB_CELLULE(g, i, "defaut"), check = CB_CELLULE(g, i, "check"), commentaire = CB_CELLULE(g, i, "commentaire")})
    finsi
  suivant
retourner l

fonction CB_FKS_GRILLE()
  locale l = {}
  locale g = cbase.gfk
  pour i = 1 a g:nombre()
    locale c = CB_CELLULE(g, i, "colonnes")
    locale t = CB_CELLULE(g, i, "table")
    si c <> "" et t <> ""
      locale r = CB_CELLULE(g, i, "refs")
      inserer(l, {colonnes = c, table = t, refs = sisinon(r = "", c, r)})
    finsi
  suivant
retourner l

fonction CB_INDEX_GRILLE()
  locale l = {}
  locale g = cbase.gidx
  pour i = 1 a g:nombre()
    locale n = CB_CELLULE(g, i, "nom")
    locale c = CB_CELLULE(g, i, "colonnes")
    si n <> "" et c <> ""
      inserer(l, {orig = CB_CELLULE(g, i, "orig"), nom = n, colonnes = c, unique = CB_VRAI(g:cellule(i, "unique"))})
    finsi
  suivant
retourner l

fonction CB_IDS(liste)
  && « a, b » -> « "a", "b" » (noms simples seulement ; une expression reste telle quelle)
  locale r = {}
  pour chaque x dans decouper(liste, ",")
    locale n = rogner(x)
    si n <> ""
      si CB_NOM_SIMPLE(n)
        inserer(r, CB_ID(n))
      sinon
        inserer(r, n)
      finsi
    finsi
  suivant
retourner joindre(r, ", ")

fonction CB_NOM_SIMPLE(n)
  locale ok = "abcdefghijklmnopqrstuvwxyz0123456789_àâäçéèêëîïôöùûüÿœæ"
  pour i = 1 a longueur(n)
    si non (minuscule(souschaine(n, i, 1)) $ ok)
      retourner faux
    finsi
  suivant
retourner longueur(n) > 0

fonction CB_DEF_COLONNE(c, avecpk)
  && « "nom" TYPE NOT NULL DEFAULT … UNIQUE CHECK (…) »
  locale d = CB_ID(c.nom) + " " + c.type
  si c.requis et non (c.pk et avecpk)
    d = d + " NOT NULL"
  finsi
  si c.defaut <> ""
    d = d + " DEFAULT " + c.defaut
  finsi
  si c.unique et non c.pk
    d = d + " UNIQUE"
  finsi
  si c.check <> ""
    d = d + " CHECK (" + c.check + ")"
  finsi
retourner d

fonction CB_CREATE_TABLE(qn, cols, fks, checks)
  locale nl = car(10)
  locale lignes = {}
  locale pk = {}
  pour chaque c dans cols
    inserer(lignes, "  " + CB_DEF_COLONNE(c, vrai))
    si c.pk
      inserer(pk, CB_ID(c.nom))
    finsi
  suivant
  si #pk > 0
    inserer(lignes, "  PRIMARY KEY (" + joindre(pk, ", ") + ")")
  finsi
  pour chaque fk dans fks
    inserer(lignes, "  FOREIGN KEY (" + CB_IDS(fk.colonnes) + ") REFERENCES " + CB_ID(fk.table) + " (" + CB_IDS(fk.refs) + ")")
  suivant
  pour chaque ch dans checks
    inserer(lignes, "  CHECK (" + ch + ")")
  suivant
retourner "CREATE TABLE " + qn + " (" + nl + joindre(lignes, "," + nl) + nl + ")"

fonction CB_CHECKS_SAISIS()
  locale l = {}
  pour chaque x dans decouper(chaine(sisinon(cbase.stchecks.valeur = nul, "", cbase.stchecks.valeur)), car(10))
    si rogner(x) <> ""
      inserer(l, rogner(x))
    finsi
  suivant
retourner l

fonction CB_FK_CLE(l)
  locale r = {}
  pour chaque f dans l
    inserer(r, minuscule(remplacertexte(f.colonnes, " ", "") + ">" + f.table + "(" + remplacertexte(f.refs, " ", "") + ")"))
  suivant
retourner joindre(r, ";")

fonction CB_STRUCT_SQL()
  && {instructions, reconstruction, destructif, message} pour passer à la structure saisie
  locale r = {instructions = {}, reconstruction = faux, destructif = faux, message = ""}
  locale nom = rogner(chaine(sisinon(cbase.stnom.valeur = nul, "", cbase.stnom.valeur)))
  locale schema = rogner(chaine(sisinon(cbase.stschema.valeur = nul, "", cbase.stschema.valeur)))
  si schema = ""
    schema = "main"
  finsi
  locale comm = rogner(chaine(sisinon(cbase.stcomm.valeur = nul, "", cbase.stcomm.valeur)))
  si nom = ""
    r.message = "Donnez un nom à la table."
    retourner r
  finsi
  locale cols = CB_COLONNES_GRILLE()
  si #cols = 0
    r.message = "La table doit avoir au moins une colonne."
    retourner r
  finsi
  locale vus = {}
  pour chaque c dans cols
    si vus[minuscule(c.nom)] <> nul
      r.message = "Colonne en double : " + c.nom
      retourner r
    finsi
    vus[minuscule(c.nom)] = vrai
  suivant
  locale fks = CB_FKS_GRILLE()
  locale checks = CB_CHECKS_SAISIS()
  locale idx = CB_INDEX_GRILLE()
  locale qn = CB_QN(schema, nom)
  locale ins = r.instructions
  si cbase.mode = "nouvelle"
    inserer(ins, CB_CREATE_TABLE(qn, cols, fks, checks))
    pour chaque ix dans idx
      inserer(ins, "CREATE " + sisinon(ix.unique, "UNIQUE ", "") + "INDEX " + CB_ID(ix.nom) + " ON " + qn + " (" + CB_IDS(ix.colonnes) + ")")
    suivant
    CB_COMMENTAIRES(ins, qn, "", comm, cols, nul)
    retourner r
  finsi
  si cbase.mode <> "table" ou cbase.origine = nul
    r.message = "Sélectionnez une table, ou Table › Nouvelle table."
    retourner r
  finsi
  locale t = cbase.origine
  locale ancien = CB_QN(t.schema, t.nom)
  && reconstruction : clé primaire, unicité, CHECK, clés étrangères ou ordre modifiés
  locale recon = faux
  si CB_FK_CLE(fks) <> CB_FK_CLE(t.fks) ou joindre(checks, ";") <> joindre(t.checks, ";") ou schema <> t.schema
    recon = vrai
  finsi
  locale ordre = {}
  pour chaque c dans cols
    si c.orig = ""
      si c.pk ou c.unique ou c.check <> ""
        recon = vrai
      finsi
    sinon
      inserer(ordre, c.orig)
      locale o = CB_COLONNE(t, c.orig)
      si o = nul
        recon = vrai
      sinonsi o.pk <> c.pk ou o.unique <> c.unique ou o.check <> c.check
        recon = vrai
      finsi
    finsi
  suivant
  && ordre des colonnes conservées changé
  locale ordre0 = {}
  pour chaque o dans t.colonnes
    si contient(ordre, o.nom)
      inserer(ordre0, o.nom)
    finsi
  suivant
  si joindre(ordre, "|") <> joindre(ordre0, "|")
    recon = vrai
  finsi
  && colonnes supprimées
  pour chaque o dans t.colonnes
    si non contient(ordre, o.nom)
      r.destructif = vrai
    finsi
  suivant
  si recon
    && nouvelle table, copie des données, échange, index
    r.reconstruction = vrai
    locale tmp = CB_QN(schema, nom + "__cb_tmp")
    inserer(ins, "BEGIN TRANSACTION")
    inserer(ins, CB_CREATE_TABLE(tmp, cols, fks, checks))
    locale dst = {}
    locale src = {}
    pour chaque c dans cols
      si c.orig <> ""
        inserer(dst, CB_ID(c.nom))
        inserer(src, "CAST(" + CB_ID(c.orig) + " AS " + c.type + ")")
      finsi
    suivant
    si #dst > 0
      inserer(ins, "INSERT INTO " + tmp + " (" + joindre(dst, ", ") + ") SELECT " + joindre(src, ", ") + " FROM " + ancien)
    finsi
    inserer(ins, "DROP TABLE " + ancien)
    inserer(ins, "ALTER TABLE " + tmp + " RENAME TO " + CB_ID(nom))
    pour chaque ix dans idx
      inserer(ins, "CREATE " + sisinon(ix.unique, "UNIQUE ", "") + "INDEX " + CB_ID(ix.nom) + " ON " + qn + " (" + CB_IDS(ix.colonnes) + ")")
    suivant
    CB_COMMENTAIRES(ins, qn, "", comm, cols, nul)
    inserer(ins, "COMMIT")
    r.message = "La table sera reconstruite (copie des données) : contraintes, clés ou ordre des colonnes modifiés."
    retourner r
  finsi
  && ALTER TABLE
  inserer(ins, "BEGIN TRANSACTION")
  && index supprimés ou modifiés d'abord (une colonne indexée ne se modifie pas)
  locale gardes = {}
  pour chaque ix dans idx
    si ix.orig <> ""
      inserer(gardes, ix.orig)
    finsi
  suivant
  pour chaque ix0 dans t.index
    locale cle0 = ix0.nom + "|" + ix0.colonnes + "|" + sisinon(ix0.unique, "1", "0")
    locale inchange = faux
    pour chaque ix dans idx
      si ix.orig = cle0 et ix.nom + "|" + ix.colonnes + "|" + sisinon(ix.unique, "1", "0") = cle0
        inchange = vrai
      finsi
    suivant
    si non inchange
      inserer(ins, "DROP INDEX " + CB_QN(t.schema, ix0.nom))
    finsi
  suivant
  pour chaque o dans t.colonnes
    si non contient(ordre, o.nom)
      inserer(ins, "ALTER TABLE " + ancien + " DROP COLUMN " + CB_ID(o.nom))
    finsi
  suivant
  pour chaque c dans cols
    si c.orig = ""
      locale d = "ALTER TABLE " + ancien + " ADD COLUMN " + CB_ID(c.nom) + " " + c.type
      si c.defaut <> ""
        d = d + " DEFAULT " + c.defaut
      finsi
      inserer(ins, d)
      si c.requis
        inserer(ins, "ALTER TABLE " + ancien + " ALTER COLUMN " + CB_ID(c.nom) + " SET NOT NULL")
      finsi
    sinon
      locale o = CB_COLONNE(t, c.orig)
      locale n = c.orig
      si c.nom <> c.orig
        inserer(ins, "ALTER TABLE " + ancien + " RENAME COLUMN " + CB_ID(c.orig) + " TO " + CB_ID(c.nom))
        n = c.nom
      finsi
      si majuscule(c.type) <> majuscule(o.type)
        inserer(ins, "ALTER TABLE " + ancien + " ALTER COLUMN " + CB_ID(n) + " TYPE " + c.type)
      finsi
      si c.defaut <> o.defaut
        si c.defaut = ""
          inserer(ins, "ALTER TABLE " + ancien + " ALTER COLUMN " + CB_ID(n) + " DROP DEFAULT")
        sinon
          inserer(ins, "ALTER TABLE " + ancien + " ALTER COLUMN " + CB_ID(n) + " SET DEFAULT " + c.defaut)
        finsi
      finsi
      si c.requis <> o.requis et non c.pk
        inserer(ins, "ALTER TABLE " + ancien + " ALTER COLUMN " + CB_ID(n) + sisinon(c.requis, " SET NOT NULL", " DROP NOT NULL"))
      finsi
    finsi
  suivant
  && index ajoutés ou modifiés
  pour chaque ix dans idx
    locale cle = ix.nom + "|" + ix.colonnes + "|" + sisinon(ix.unique, "1", "0")
    si ix.orig <> cle
      inserer(ins, "CREATE " + sisinon(ix.unique, "UNIQUE ", "") + "INDEX " + CB_ID(ix.nom) + " ON " + ancien + " (" + CB_IDS(ix.colonnes) + ")")
    finsi
  suivant
  CB_COMMENTAIRES(ins, ancien, t.commentaire, comm, cols, t)
  si nom <> t.nom
    inserer(ins, "ALTER TABLE " + ancien + " RENAME TO " + CB_ID(nom))
  finsi
  inserer(ins, "COMMIT")
  si #ins = 2
    r.instructions = {}
    r.message = "Aucune modification."
  finsi
retourner r

procedure CB_COMMENTAIRES(ins, qn, ancien, comm, cols, t)
  && COMMENT ON pour la table et les colonnes dont le commentaire a changé
  si comm <> ancien
    inserer(ins, "COMMENT ON TABLE " + qn + " IS " + sisinon(comm = "", "NULL", CB_LIT(comm)))
  finsi
  pour chaque c dans cols
    locale avant = ""
    si t <> nul et c.orig <> ""
      locale o = CB_COLONNE(t, c.orig)
      si o <> nul
        avant = o.commentaire
      finsi
    finsi
    si c.commentaire <> avant
      inserer(ins, "COMMENT ON COLUMN " + qn + "." + CB_ID(c.nom) + " IS " + sisinon(c.commentaire = "", "NULL", CB_LIT(c.commentaire)))
    finsi
  suivant
retourner

fonction CB_SQL_TEXTE(ins)
  locale l = {}
  pour chaque x dans ins
    inserer(l, x + ";")
  suivant
retourner joindre(l, car(10))

procedure CB_STRUCT_APERCU(ev)
  si cbase.mode = "vue"
    retourner
  finsi
  locale r = CB_STRUCT_SQL()
  locale nl = car(10)
  locale md = ""
  si r.message <> ""
    md = "> [!" + sisinon(r.reconstruction, "WARNING", "NOTE") + "]" + nl + "> " + r.message + nl + nl
  finsi
  si #r.instructions > 0
    md = md + "```sql" + nl + CB_SQL_TEXTE(r.instructions) + nl + "```"
  finsi
  cbase.stsql.valeur = md
  cbase.stbas.valeur = 4
retourner

procedure CB_STRUCT_APPLIQUER(ev)
  si non CB_OUVERTE() ou cbase.mode = "vue"
    retourner
  finsi
  locale r = CB_STRUCT_SQL()
  si #r.instructions = 0
    CB_STATUT(r.message)
    retourner
  finsi
  si r.reconstruction ou r.destructif
    locale q = sisinon(r.reconstruction, r.message + car(10) + car(10), "") + ;
               sisinon(r.destructif, "Des colonnes seront supprimées avec leurs données." + car(10) + car(10), "") + "Continuer ?"
    si non cbui.confirmer(q, "attention")
      CB_STRUCT_APERCU(nul)
      retourner
    finsi
  finsi
  locale nom = rogner(chaine(cbase.stnom.valeur))
  locale schema = rogner(chaine(cbase.stschema.valeur))
  si CB_EXECUTER_LISTE(r.instructions, "Structure")
    && la table (nouvelle ou renommée) redevient l'objet courant
    cbase.courant = {genre = "table", schema = sisinon(schema = "", "main", schema), nom = nom}
    cbase.mode = "table"
    CB_ACTUALISER(nul)
    CB_STATUT(sisinon(r.reconstruction, "Table reconstruite : ", "Structure appliquée : ") + nom)
  finsi
retourner

fonction CB_EXECUTER_LISTE(ins, titre)
  && exécute les instructions ; en cas d'erreur, annule la transaction ouverte
  locale i = 0
  essayer
    pour chaque x dans ins
      i += 1
      CB_SQL(x)
    suivant
  capturer e
    essayer
      CB_SQL("ROLLBACK")
    capturer e2
    finessayer
    CB_ERREUR(titre + " (instruction " + i + ")", chaine(e) + car(10) + car(10) + ins[i])
    retourner faux
  finessayer
retourner vrai

procedure CB_STRUCT_ANNULER(ev)
  faire cas
  cas cbase.mode = "table" et cbase.origine <> nul
    CB_STRUCTURE_TABLE(cbase.origine)
  cas cbase.mode = "nouvelle"
    CB_NOUVELLE_TABLE(nul)
  fincas
retourner

&&
&& données
&&

fonction CB_EST_TEXTE(ty)
  locale t = majuscule(ty)
retourner t = "VARCHAR" ou commencepar(t, "VARCHAR(") ou t = "TEXT" ou t = "JSON"

procedure CB_DONNEES_CHARGER(page)
  && page de données de la table ou de la vue courante (valeurs en texte, rowid caché)
  locale o = cbase.courant
  si o = nul ou (o.genre <> "table" et o.genre <> "vue") ou cbase.alias = ""
    CB_DONNEES_VIDE("Sélectionnez une table ou une vue.")
    retourner
  finsi
  locale qn = CB_QN(o.schema, o.nom)
  locale filtre = rogner(chaine(sisinon(cbase.dfiltre.valeur = nul, "", cbase.dfiltre.valeur)))
  locale tri = rogner(chaine(sisinon(cbase.dtri.valeur = nul, "", cbase.dtri.valeur)))
  locale ou = sisinon(filtre = "", "", " WHERE " + filtre)
  locale total = 0
  essayer
    total = CB_SQL("SELECT count(*) AS n FROM " + qn + ou)[1].N
  capturer e
    CB_ERREUR("Filtre", e)
    retourner
  finessayer
  locale tp = cbase.taillepage
  locale pages = max(1, entier((total + tp - 1) / tp))
  page = max(1, min(page, pages))
  locale sel = {}
  locale table = o.genre = "table"
  sel = {sisinon(table, "CAST(rowid AS VARCHAR) AS c0", "'' AS c0")}
  pour i = 1 a #o.colonnes
    locale c = o.colonnes[i]
    si majuscule(c.type) = "BLOB"
      inserer(sel, "'<' || octet_length(" + CB_ID(c.nom) + ") || ' octets>' AS c" + i)
    sinon
      inserer(sel, "CAST(" + CB_ID(c.nom) + " AS VARCHAR) AS c" + i)
    finsi
  suivant
  locale lignes = {}
  essayer
    lignes = CB_SQL("SELECT " + joindre(sel, ", ") + " FROM " + qn + ou + sisinon(tri = "", sisinon(table, " ORDER BY rowid", ""), " ORDER BY " + tri) + ;
                    " LIMIT " + tp + " OFFSET " + ((page - 1) * tp))
  capturer e
    CB_ERREUR("Lecture des données", e)
    retourner
  finessayer
  && grille : colonne cachée (rowid) puis une colonne par colonne de la table
  si cbase.grille <> nul
    cbase.grille:detruire()
  finsi
  locale g = cbase.zonedon:ajouter(cbui.grille{multi = vrai})
  g.ancrage = "centre"
  locale cr = g:ajoutercolonne{nom = "c0", titre = "rowid", largeur = 10}
  cr.visible = faux
  g:fixermodecolonne("c0", "lecture")
  pour i = 1 a #o.colonnes
    locale c = o.colonnes[i]
    && genre texte : la valeur affichée est exactement celle de DuckDB (comparée à l'enregistrement)
    locale num = contient({"INTEGER", "BIGINT", "SMALLINT", "TINYINT", "HUGEINT", "DOUBLE", "FLOAT", "UBIGINT", "UINTEGER", "USMALLINT", "UTINYINT"}, ;
                          majuscule(c.type)) ou commencepar(majuscule(c.type), "DECIMAL")
    g:ajoutercolonne{nom = "c" + i, titre = c.nom + "  " + minuscule(c.type) + sisinon(c.pk, " · clé", ""), ;
                     largeur = sisinon(num, 110, 170)}
  suivant
  locale orig = {}
  locale rows = {}
  pour chaque r dans lignes
    locale cel = {sisinon(r.C0 = nul, "", r.C0)}
    pour i = 1 a #o.colonnes
      locale v = r["C" + i]
      inserer(cel, sisinon(v = nul, "", v))
    suivant
    inserer(rows, cel)
    orig[cel[1]] = cel
  suivant
  g:remplacerlignes(rows)
  g:fixermodifiable(table)
  g:fixermodecolonne("c0", "lecture")
  cbase.grille = g
  cbase.donnees = {objet = o, page = page, pages = pages, total = total, orig = orig, supprimees = {}}
  cbase.dpage.libelle = sisinon(total = 0, "aucune ligne", ;
                                CB_NB((page - 1) * tp + 1) + "–" + CB_NB(min(total, page * tp)) + " sur " + CB_NB(total) + ;
                                "  (page " + page + "/" + pages + ")")
  cbase.lblmodif.libelle = ""
  CB_STATUT(sisinon(table, "Données de " + o.nom + " : modifiez les cellules puis Enregistrer (Ctrl+S).", ;
                    "Vue " + o.nom + " : lecture seule."))
retourner

procedure CB_DONNEES_VIDE(msg)
  si cbase.grille <> nul
    cbase.grille:detruire()
    cbase.grille = nul
  finsi
  cbase.donnees = nul
  cbase.dpage.libelle = ""
  CB_STATUT(msg)
retourner

fonction CB_DONNEES_CHANGEMENTS()
  && {maj = {{rowid, colonne, valeur}}, ajouts = {{valeurs}}, suppr = {rowid}} d'après la grille
  locale r = {maj = {}, ajouts = {}, suppr = {}}
  locale d = cbase.donnees
  si d = nul ou cbase.grille = nul ou d.objet.genre <> "table"
    retourner r
  finsi
  locale g = cbase.grille
  locale o = d.objet
  pour i = 1 a g:nombre()
    locale rid = CB_CELLULE(g, i, "c0")
    si rid = ""
      locale vals = {}
      locale estvide = vrai
      pour k = 1 a #o.colonnes
        locale v = g:cellule(i, "c" + k)
        v = sisinon(v = nul, "", chaine(v))
        si v <> ""
          estvide = faux
        finsi
        inserer(vals, v)
      suivant
      si non estvide
        inserer(r.ajouts, vals)
      finsi
    sinon
      locale av = d.orig[rid]
      si av <> nul
        pour k = 1 a #o.colonnes
          locale v = g:cellule(i, "c" + k)
          v = sisinon(v = nul, "", chaine(v))
          si v <> av[k + 1]
            inserer(r.maj, {rowid = rid, colonne = k, valeur = v})
          finsi
        suivant
      finsi
    finsi
  suivant
  r.suppr = d.supprimees
retourner r

fonction CB_DONNEES_EN_ATTENTE()
  locale c = CB_DONNEES_CHANGEMENTS()
retourner #c.maj + #c.ajouts + #c.suppr

fonction CB_DONNEES_ABANDON_OK()
  && vrai si rien n'est en attente, ou si l'utilisateur accepte de perdre les modifications
  si cbase = nul ou cbase.donnees = nul
    retourner vrai
  finsi
  locale n = CB_DONNEES_EN_ATTENTE()
  si n = 0
    retourner vrai
  finsi
  si cbui.confirmer(n + " modification(s) de données non enregistrée(s) : les abandonner ?", "question")
    cbase.donnees = nul
    retourner vrai
  finsi
retourner faux

fonction CB_VALEUR_SQL(v, ty)
  && texte saisi -> expression SQL du type de la colonne ("" : NULL)
  si v = ""
    retourner "NULL"
  finsi
retourner "CAST(" + CB_LIT(v) + " AS " + ty + ")"

procedure CB_DONNEES_ENREGISTRER(ev)
  locale d = cbase.donnees
  si d = nul ou d.objet.genre <> "table"
    CB_STATUT("Rien à enregistrer.")
    retourner
  finsi
  locale o = d.objet
  locale c = CB_DONNEES_CHANGEMENTS()
  locale n = #c.maj + #c.ajouts + #c.suppr
  si n = 0
    CB_STATUT("Aucune modification à enregistrer.")
    retourner
  finsi
  locale qn = CB_QN(o.schema, o.nom)
  locale ins = {"BEGIN TRANSACTION"}
  pour chaque rid dans c.suppr
    inserer(ins, "DELETE FROM " + qn + " WHERE rowid = " + entier(nombre(rid)))
  suivant
  pour chaque m dans c.maj
    locale col = o.colonnes[m.colonne]
    inserer(ins, "UPDATE " + qn + " SET " + CB_ID(col.nom) + " = " + CB_VALEUR_SQL(m.valeur, col.type) + " WHERE rowid = " + entier(nombre(m.rowid)))
  suivant
  pour chaque a dans c.ajouts
    locale noms = {}
    locale vals = {}
    pour k = 1 a #o.colonnes
      si a[k] <> ""
        inserer(noms, CB_ID(o.colonnes[k].nom))
        inserer(vals, CB_VALEUR_SQL(a[k], o.colonnes[k].type))
      finsi
    suivant
    inserer(ins, "INSERT INTO " + qn + " (" + joindre(noms, ", ") + ") VALUES (" + joindre(vals, ", ") + ")")
  suivant
  inserer(ins, "COMMIT")
  si CB_EXECUTER_LISTE(ins, "Enregistrement des données")
    locale msg = #c.maj + " cellule(s) modifiée(s), " + #c.ajouts + " ligne(s) ajoutée(s), " + #c.suppr + " supprimée(s)."
    cbase.donnees = nul
    CB_DONNEES_CHARGER(d.page)
    CB_STATUT("Enregistré : " + msg)
    && nombre de lignes à jour dans l'arbre
    essayer
      CB_CATALOGUE()
      CB_REMPLIR_ARBRE()
    capturer e
    finessayer
  finsi
retourner

procedure CB_DONNEES_ANNULER(ev)
  si cbase.donnees <> nul
    locale p = cbase.donnees.page
    cbase.donnees = nul
    CB_DONNEES_CHARGER(p)
    CB_STATUT("Modifications abandonnées.")
  finsi
retourner

procedure CB_LIGNE_AJOUTER(ev)
  si cbase.donnees = nul ou cbase.donnees.objet.genre <> "table"
    CB_STATUT("Affichez d'abord les données d'une table.")
    retourner
  finsi
  locale cel = {""}
  pour chaque c dans cbase.donnees.objet.colonnes
    inserer(cel, "")
  suivant
  cbase.grille:ajouterligne(cel)
  cbase.grille:selectionner(cbase.grille:nombre())
  cbase.lblmodif.libelle = "modifications non enregistrées"
retourner

procedure CB_LIGNE_SUPPRIMER(ev)
  locale d = cbase.donnees
  si d = nul ou d.objet.genre <> "table"
    retourner
  finsi
  locale g = cbase.grille
  locale n = g:nombreselection()
  si n = 0
    CB_STATUT("Sélectionnez les lignes à supprimer.")
    retourner
  finsi
  locale lignes = {}
  pour k = 1 a n
    inserer(lignes, g:selection(k))
  suivant
  trier(lignes)
  pour k = #lignes a 1 pas -1
    locale rid = CB_CELLULE(g, lignes[k], "c0")
    si rid <> ""
      inserer(d.supprimees, rid)
    finsi
    g:supprimerligne(lignes[k])
  suivant
  cbase.lblmodif.libelle = "modifications non enregistrées"
  CB_STATUT(n + " ligne(s) marquée(s) pour suppression : Enregistrer pour confirmer.")
retourner

procedure CB_DONNEES_RELIRE(ev)
  si CB_DONNEES_ABANDON_OK()
    CB_DONNEES_CHARGER(1)
  finsi
retourner

procedure CB_DONNEES_TOUCHE(ev)
  si ev.touche = 13 ou ev.touche = 1073741912
    CB_DONNEES_RELIRE(nul)
  finsi
retourner

procedure CB_PAGE_ALLER(p)
  si cbase.donnees = nul
    CB_DONNEES_CHARGER(1)
    retourner
  finsi
  si CB_DONNEES_ABANDON_OK()
    CB_DONNEES_CHARGER(p)
  finsi
retourner

procedure CB_PAGE_PREMIERE(ev)
  CB_PAGE_ALLER(1)
retourner

procedure CB_PAGE_PRECEDENTE(ev)
  si cbase.donnees <> nul
    CB_PAGE_ALLER(cbase.donnees.page - 1)
  finsi
retourner

procedure CB_PAGE_SUIVANTE(ev)
  si cbase.donnees <> nul
    CB_PAGE_ALLER(cbase.donnees.page + 1)
  finsi
retourner

procedure CB_PAGE_DERNIERE(ev)
  si cbase.donnees <> nul
    CB_PAGE_ALLER(cbase.donnees.pages)
  finsi
retourner

&&
&& SQL
&&

fonction CB_DECOUPER(texte)
  && instructions séparées par « ; » (hors chaînes, identifiants et commentaires)
  locale l = {}
  locale n = longueur(texte)
  locale i = 1
  locale debut = 1
  locale q = ""
  tantque i <= n
    locale ch = souschaine(texte, i, 1)
    si q = "'" ou q = car(34)
      si ch = q
        q = ""
      finsi
    sinonsi q = "--"
      si ch = car(10)
        q = ""
      finsi
    sinonsi q = "/*"
      si ch = "*" et souschaine(texte, i + 1, 1) = "/"
        q = ""
        i += 1
      finsi
    sinonsi ch = "'" ou ch = car(34)
      q = ch
    sinonsi ch = "-" et souschaine(texte, i + 1, 1) = "-"
      q = "--"
    sinonsi ch = "/" et souschaine(texte, i + 1, 1) = "*"
      q = "/*"
    sinonsi ch = ";"
      CB_AJOUTER_INSTR(l, souschaine(texte, debut, i - debut))
      debut = i + 1
    finsi
    i += 1
  fintantque
  si debut <= n
    CB_AJOUTER_INSTR(l, souschaine(texte, debut, n - debut + 1))
  finsi
retourner l

procedure CB_AJOUTER_INSTR(l, s)
  si CB_PREMIER_MOT(s) <> ""
    inserer(l, rogner(s))
  finsi
retourner

fonction CB_PREMIER_MOT(s)
  && premier mot hors commentaires, en minuscules
  locale t = ""
  pour chaque ligne dans decouper(s, car(10))
    locale p = position("--", ligne)
    si p > 0
      ligne = gauche(ligne, p - 1)
    finsi
    t = t + ligne + " "
  suivant
  tantque position("/*", t) > 0 et position("*/", t) > position("/*", t)
    t = gauche(t, position("/*", t) - 1) + souschaine(t, position("*/", t) + 2)
  fintantque
  t = minuscule(rogner(t))
  locale m = ""
  pour i = 1 a longueur(t)
    locale ch = souschaine(t, i, 1)
    si ch $ "abcdefghijklmnopqrstuvwxyz_"
      m = m + ch
    sinonsi m <> ""
      sortir
    sinonsi ch = "("
      retourner "select"
    finsi
  suivant
retourner m

fonction CB_EST_REQUETE(s)
retourner contient({"select", "with", "from", "values", "table", "pivot", "unpivot", "summarize", "describe", "show"}, CB_PREMIER_MOT(s))

procedure CB_EXECUTER(ev)
  locale sel = cbase.ed:selection()
  si sel <> nul et rogner(sel) <> ""
    CB_EXECUTER_TEXTE(sel)
  sinon
    CB_EXECUTER_TEXTE(cbase.ed:texte())
  finsi
retourner

procedure CB_EXECUTER_SELECTION(ev)
  locale sel = cbase.ed:selection()
  si sel = nul ou rogner(sel) = ""
    CB_STATUT("Sélectionnez le texte à exécuter.")
    retourner
  finsi
  CB_EXECUTER_TEXTE(sel)
retourner

procedure CB_EXECUTER_TEXTE(texte)
  si non CB_OUVERTE()
    retourner
  finsi
  si cbase.sq:occupee()
    CB_STATUT("Une exécution est en cours (Arrêter pour l'interrompre).")
    retourner
  finsi
  cbase.onglets.valeur = 3
  locale l = CB_DECOUPER(texte)
  si #l = 0
    CB_STATUT("Rien à exécuter.")
    retourner
  finsi
  locale t0 = systeme.horloge()
  locale catalogue = faux
  locale dernier = nul
  locale modifiees = 0
  pour i = 1 a #l
    locale s = l[i]
    CB_STATUT("Exécution " + i + "/" + #l + "…")
    essayer
      si CB_EST_REQUETE(s)
        dernier = CB_REQUETE_OU_LIGNES(s)
      sinon
        locale r = cbase.sq:requete(s)
        si #r > 0 et r[1].COUNT <> nul
          modifiees += r[1].COUNT
        sinonsi #r > 0
          dernier = CB_RESULTAT_LIGNES(r, s)
        finsi
        si contient({"create", "drop", "alter", "comment", "attach", "detach", "import", "rename", "use"}, CB_PREMIER_MOT(s))
          catalogue = vrai
        finsi
      finsi
    capturer e
      locale m = chaine(e)
      si commencepar(m, "sql : ")
        m = souschaine(m, 7)
      finsi
      cbase.lblres.libelle = "Erreur à l'instruction " + i + " : " + decouper(m, car(10))[1]
      CB_STATUT("Erreur à l'instruction " + i + "/" + #l)
      cbui.alerte("Instruction " + i + " :" + car(10) + gauche(s, 400) + car(10) + car(10) + m, "stop", "SQL")
      si catalogue
        CB_ACTUALISER(nul)
      finsi
      retourner
    finessayer
  suivant
  locale ms = arrondi((systeme.horloge() - t0) * 1000, 1)
  si dernier <> nul
    CB_RESULTAT_AFFICHER(dernier)
    cbase.lblres.libelle = dernier.info + " · " + ms + " ms" + sisinon(#l > 1, " · " + #l + " instructions", "")
  sinon
    CB_RESULTAT_VIDER()
    cbase.lblres.libelle = #l + " instruction(s) exécutée(s)" + sisinon(modifiees > 0, ", " + CB_NB(modifiees) + " ligne(s) modifiée(s)", "") + ;
                           " · " + ms + " ms"
  finsi
  CB_STATUT("Terminé en " + ms + " ms.")
  si catalogue
    CB_ACTUALISER(nul)
  sinonsi modifiees > 0 et cbase.donnees <> nul
    cbase.donnees = nul
  finsi
retourner

fonction CB_REQUETE_OU_LIGNES(s)
  && résultat en colonnes ordonnées ; à défaut (SHOW, DESCRIBE…), lignes telles quelles
  locale res = nul
  essayer
    res = CB_REQUETE_RESULTAT(s)
  capturer e
    locale r = cbase.sq:requete(s)
    si #r = 0
      retourner {noms = {"résultat"}, types = {""}, lignes = {}, info = "0 ligne"}
    finsi
    retourner CB_RESULTAT_LIGNES(r, s)
  finessayer
retourner res

fonction CB_REQUETE_RESULTAT(s)
  && colonnes dans l'ordre (DESCRIBE), puis 1 000 lignes au plus, valeurs en texte
  locale cols = cbase.sq:requete("DESCRIBE " + s)
  locale noms = {}
  locale types = {}
  locale als = {}
  locale sel = {}
  pour i = 1 a #cols
    inserer(noms, cols[i].COLUMN_NAME)
    inserer(types, cols[i].COLUMN_TYPE)
    inserer(als, "c" + i)
    inserer(sel, sisinon(majuscule(cols[i].COLUMN_TYPE) = "BLOB", "'<blob>'", "CAST(c" + i + " AS VARCHAR)") + " AS c" + i)
  suivant
  locale lignes = cbase.sq:requete("SELECT " + joindre(sel, ", ") + " FROM (" + s + car(10) + ") AS __cb(" + joindre(als, ", ") + ") LIMIT 1001")
  locale rows = {}
  pour j = 1 a min(#lignes, 1000)
    locale cel = {}
    pour i = 1 a #noms
      locale v = lignes[j]["C" + i]
      inserer(cel, sisinon(v = nul, "∅", v))
    suivant
    inserer(rows, cel)
  suivant
retourner {noms = noms, types = types, lignes = rows, info = sisinon(#lignes > 1000, "plus de 1 000 lignes (1 000 affichées)", ;
                                                                     #lignes + " ligne(s)") + " · " + #noms + " colonne(s)"}

fonction CB_RESULTAT_LIGNES(r, s)
  && résultat sans ordre connu des colonnes (PRAGMA, CALL…) : clés de la première ligne
  locale noms = {}
  pour chaque k, v dans r[1]
    inserer(noms, k)
  suivant
  locale rows = {}
  pour chaque x dans r
    locale cel = {}
    pour chaque k dans noms
      inserer(cel, sisinon(x[k] = nul, "∅", chaine(x[k])))
    suivant
    inserer(rows, cel)
  suivant
  locale types = {}
  pour chaque k dans noms
    inserer(types, "")
  suivant
retourner {noms = noms, types = types, lignes = rows, info = #r + " ligne(s)"}

procedure CB_RESULTAT_VIDER
  si cbase.gres <> nul
    cbase.gres:detruire()
    cbase.gres = nul
  finsi
  cbase.resultat = nul
retourner

procedure CB_RESULTAT_AFFICHER(res)
  CB_RESULTAT_VIDER()
  locale g = cbase.zoneres:ajouter(cbui.grille())
  g.ancrage = "centre"
  pour i = 1 a #res.noms
    g:ajoutercolonne{nom = "c" + i, titre = res.noms[i] + sisinon(res.types[i] = "", "", "  " + minuscule(res.types[i])), largeur = 150}
  suivant
  g:remplacerlignes(res.lignes)
  cbase.gres = g
  cbase.resultat = res
retourner

procedure CB_RESULTAT_CSV(ev)
  locale res = cbase.resultat
  si res = nul
    CB_STATUT("Aucun résultat à exporter.")
    retourner
  finsi
  locale p = cbui.enregistrerfichier{nom = "resultat.csv", filtre = "CSV|*.csv"}
  si p <> nul
    fichier.ecrire(p, cbase.gres:verscsv(";"))
    CB_STATUT("Résultat enregistré : " + p)
  finsi
retourner

procedure CB_ARRETER(ev)
  si cbase.sq <> nul et cbase.sq:annuler()
    CB_STATUT("Exécution interrompue.")
  sinon
    CB_STATUT("Aucune exécution en cours.")
  finsi
retourner

procedure CB_EXPLIQUER(ev)
  si non CB_OUVERTE()
    retourner
  finsi
  locale sel = cbase.ed:selection()
  locale l = CB_DECOUPER(sisinon(sel <> nul et rogner(sel) <> "", sel, cbase.ed:texte()))
  si #l = 0
    retourner
  finsi
  locale s = l[#l]
  essayer
    locale r = cbase.sq:requete("EXPLAIN " + s)
    locale plan = ""
    pour chaque x dans r
      plan = plan + sisinon(x.EXPLAIN_VALUE = nul, "", x.EXPLAIN_VALUE) + car(10)
    suivant
    CB_RESULTAT_AFFICHER({noms = {"Plan d'exécution"}, types = {""}, lignes = CB_LIGNES_PLAN(plan)})
    cbase.lblres.libelle = "Plan de la dernière instruction (EXPLAIN)"
  capturer e
    CB_ERREUR("Plan", e)
  finessayer
retourner

fonction CB_LIGNES_PLAN(plan)
  locale l = {}
  pour chaque x dans decouper(plan, car(10))
    si rogner(x) <> ""
      inserer(l, {x})
    finsi
  suivant
retourner l

procedure CB_NOUVELLE_REQUETE(ev)
  cbase.ed:fixertexte("")
  CB_RESULTAT_VIDER()
  cbase.lblres.libelle = "Aucun résultat"
  cbase.onglets.valeur = 3
retourner

procedure CB_SCRIPT_OUVRIR(ev)
  locale p = cbui.ouvrirfichier{titre = "Ouvrir un script SQL", dossier = cbase.dossier, filtre = "Scripts SQL|*.sql|Tous les fichiers|*"}
  si p <> nul
    cbase.ed:fixertexte(fichier.lire(p))
    cbase.onglets.valeur = 3
    CB_STATUT("Script : " + p)
  finsi
retourner

procedure CB_SCRIPT_ENREGISTRER(ev)
  locale p = cbui.enregistrerfichier{nom = "requete.sql", filtre = "Scripts SQL|*.sql"}
  si p <> nul
    fichier.ecrire(p, cbase.ed:texte())
    CB_STATUT("Script enregistré : " + p)
  finsi
retourner

&&
&&  schéma (diagramme)
&&

procedure CB_SCHEMA_DESSINER(disposer)
  locale d = cbase.dia
  d:suspendre(vrai)
  d:vider()
  locale noeuds = {}
  locale liens = {}
  pour chaque t dans cbase.tables
    locale lignes = {}
    pour chaque c dans t.colonnes
      locale m = ""
      si c.pk
        m = "PK"
      finsi
      pour chaque fk dans t.fks
        si contient(decouper(remplacertexte(fk.colonnes, " ", ""), ","), c.nom)
          m = sisinon(m = "", "FK", m + " FK")
        finsi
      suivant
      inserer(lignes, {texte = c.nom, detail = minuscule(c.type), marque = m})
    suivant
    inserer(noeuds, {id = "T:" + t.schema + "." + t.nom, titre = CB_NOM_AFFICHE(t), soustitre = CB_NB(t.lignes) + " ligne(s)", ;
                     lignes = lignes, couleur = "#2563EB"})
  suivant
  pour chaque t dans cbase.tables
    pour chaque fk dans t.fks
      locale cible = nul
      pour chaque x dans cbase.tables
        si x.nom = fk.table
          cible = x
        finsi
      suivant
      si cible <> nul
        locale c1 = rogner(decouper(fk.colonnes, ",")[1])
        locale c2 = rogner(decouper(fk.refs, ",")[1])
        inserer(liens, {de = "T:" + t.schema + "." + t.nom, a = "T:" + cible.schema + "." + cible.nom, ;
                        deligne = CB_RANG(t, c1), aligne = CB_RANG(cible, c2), couleur = "#64748B", fleche = vrai})
      finsi
    suivant
  suivant
  si cbase.schvues:coche(1)
    pour chaque v dans cbase.vues
      locale lv = {}
      pour chaque c dans v.colonnes
        inserer(lv, {texte = c.nom, detail = minuscule(c.type)})
      suivant
      inserer(noeuds, {id = "V:" + v.schema + "." + v.nom, titre = CB_NOM_AFFICHE(v), soustitre = "vue", lignes = lv, couleur = "#0D9488"})
    suivant
  finsi
  d:noeuds(noeuds)
  d:liens(liens)
  si disposer
    d:disposer()
  finsi
  d:suspendre(faux)
  d:ajuster(40)
retourner

fonction CB_RANG(t, nom)
  pour i = 1 a #t.colonnes
    si t.colonnes[i].nom = nom
      retourner i
    finsi
  suivant
retourner 0

procedure CB_SCHEMA_DISPOSER(ev)
  cbase.dia:disposer()
  cbase.dia:ajuster(40)
retourner

procedure CB_SCHEMA_AJUSTER(ev)
  cbase.dia:ajuster(20)
retourner

procedure CB_SCHEMA_REFAIRE(ev)
  si cbase.alias <> ""
    CB_SCHEMA_DESSINER(vrai)
  finsi
retourner

fonction CB_OBJET_DIAGRAMME(id)
  si id = nul ou id = "" ou commencepar(id, "lien:")
    retourner nul
  finsi
  locale k = souschaine(id, 3)
  si commencepar(id, "T:")
    retourner cbase.partable[k]
  finsi
  pour chaque v dans cbase.vues
    si v.schema + "." + v.nom = k
      retourner v
    finsi
  suivant
retourner nul

procedure CB_SCHEMA_CHOIX(ev)
  locale o = CB_OBJET_DIAGRAMME(ev.texte)
  si o <> nul
    cbase.fiche.valeur = CB_FICHE(o)
  finsi
retourner

procedure CB_SCHEMA_DOUBLE(ev)
  locale sel = cbase.dia:selection()
  si sel = nul
    retourner
  finsi
  locale o = CB_OBJET_DIAGRAMME(sel.id)
  si o <> nul et CB_DONNEES_ABANDON_OK()
    cbase.courant = o
    CB_AFFICHER_OBJET(o)
    cbase.onglets.valeur = 1
  finsi
retourner

&&
&& informations
&&

procedure CB_INFOS(ev)
  si cbase.alias = ""
    cbase.infos.valeur = "Aucune base ouverte."
    retourner
  finsi
  locale nl = car(10)
  locale md = "## " + fichier.nom(cbase.chemin) + nl + "`" + cbase.chemin + "`" + nl + nl
  essayer
    locale v = CB_SQL("SELECT version() AS v")[1].V
    locale t = CB_SQL("SELECT * FROM pragma_database_size() WHERE database_name = " + CB_LIT(cbase.alias))
    md = md + "| | |" + nl + "|---|---|" + nl + "| DuckDB | " + v + " |" + nl
    md = md + "| Fichier | " + CB_NB(fichier.taille(cbase.chemin)) + " octets |" + nl
    si #t > 0
      md = md + "| Taille de la base | " + t[1].DATABASE_SIZE + " |" + nl + "| Journal (WAL) | " + t[1].WAL_SIZE + " |" + nl + ;
           "| Blocs utilisés / libres | " + CB_NB(t[1].USED_BLOCKS) + " / " + CB_NB(t[1].FREE_BLOCKS) + " |" + nl + ;
           "| Mémoire | " + t[1].MEMORY_USAGE + " (limite " + t[1].MEMORY_LIMIT + ") |" + nl
    finsi
    md = md + "| Objets | " + #cbase.tables + " tables, " + #cbase.vues + " vues, " + #cbase.index + " index, " + ;
         #cbase.seqs + " séquences, " + #cbase.macros + " macros, " + #cbase.schemas + " schéma(s) |" + nl + nl
  capturer e
    md = md + "_" + chaine(e) + "_" + nl + nl
  finessayer
  si #cbase.tables > 0
    md = md + "### Tables" + nl + nl + "| Table | Lignes | Colonnes | Clé primaire | Index | Clés étrangères |" + nl + ;
         "|---|--:|--:|---|--:|--:|" + nl
    pour chaque t dans cbase.tables
      md = md + "| " + CB_NOM_AFFICHE(t) + " | " + CB_NB(t.lignes) + " | " + #t.colonnes + " | " + joindre(t.pk, ", ") + " | " + ;
           #t.index + " | " + #t.fks + " |" + nl
    suivant
  finsi
  cbase.infos.valeur = md
retourner

procedure CB_COMPACTER(ev)
  si non CB_OUVERTE()
    retourner
  finsi
  essayer
    CB_SQL("FORCE CHECKPOINT " + cbase.alias)
    CB_INFOS(nul)
    CB_STATUT("Point de contrôle effectué : journal écrit dans le fichier, place libérée.")
  capturer e
    CB_ERREUR("Compactage", e)
  finessayer
retourner

procedure CB_RESUMER(ev)
  locale o = cbase.courant
  si o = nul ou (o.genre <> "table" et o.genre <> "vue")
    CB_STATUT("Sélectionnez une table ou une vue.")
    retourner
  finsi
  CB_SQL_INSERER("SUMMARIZE " + CB_ID(o.schema) + "." + CB_ID(o.nom) + ";")
  CB_EXECUTER_TEXTE("SUMMARIZE " + CB_ID(o.schema) + "." + CB_ID(o.nom))
retourner

&&
&& tables, objets
&&

fonction CB_TABLE_COURANTE()
  locale o = cbase.courant
  si o = nul ou o.genre <> "table"
    CB_STATUT("Sélectionnez une table dans l'arbre.")
    retourner nul
  finsi
retourner o

procedure CB_TABLE_RENOMMER
  locale t = CB_TABLE_COURANTE()
  si t = nul
    retourner
  finsi
  locale n = cbui.demander("Nouveau nom de la table « " + t.nom + " » :", t.nom)
  si n = nul ou rogner(n) = "" ou n = t.nom
    retourner
  finsi
  si CB_EXECUTER_LISTE({"ALTER TABLE " + CB_QN(t.schema, t.nom) + " RENAME TO " + CB_ID(rogner(n))}, "Renommage")
    cbase.courant = {genre = "table", schema = t.schema, nom = rogner(n)}
    CB_ACTUALISER(nul)
  finsi
retourner

procedure CB_TABLE_DUPLIQUER
  locale t = CB_TABLE_COURANTE()
  si t = nul
    retourner
  finsi
  locale n = cbui.demander("Nom de la copie de « " + t.nom + " » (structure, contraintes et données) :", t.nom + "_copie")
  si n = nul ou rogner(n) = ""
    retourner
  finsi
  n = rogner(n)
  locale cols = {}
  pour chaque c dans t.colonnes
    inserer(cols, {orig = c.nom, nom = c.nom, type = c.type, requis = c.requis, pk = c.pk, unique = c.unique, ;
                   defaut = c.defaut, check = c.check, commentaire = c.commentaire})
  suivant
  locale qn = CB_QN(t.schema, n)
  locale ins = {"BEGIN TRANSACTION", CB_CREATE_TABLE(qn, cols, t.fks, t.checks), ;
                "INSERT INTO " + qn + " SELECT * FROM " + CB_QN(t.schema, t.nom), "COMMIT"}
  si CB_EXECUTER_LISTE(ins, "Duplication")
    cbase.courant = {genre = "table", schema = t.schema, nom = n}
    CB_ACTUALISER(nul)
  finsi
retourner

procedure CB_TABLE_VIDER
  locale t = CB_TABLE_COURANTE()
  si t = nul
    retourner
  finsi
  si cbui.confirmer("Supprimer toutes les lignes de « " + t.nom + " » (" + CB_NB(t.lignes) + ") ?", "attention")
    si CB_EXECUTER_LISTE({"DELETE FROM " + CB_QN(t.schema, t.nom)}, "Vidage")
      cbase.donnees = nul
      CB_ACTUALISER(nul)
    finsi
  finsi
retourner

procedure CB_SUPPRIMER_OBJET(ev)
  locale o = cbase.courant
  si o = nul
    CB_STATUT("Sélectionnez un objet dans l'arbre.")
    retourner
  finsi
  locale sql = ""
  faire cas
  cas o.genre = "table"
    sql = "DROP TABLE " + CB_QN(o.schema, o.nom)
  cas o.genre = "vue"
    sql = "DROP VIEW " + CB_QN(o.schema, o.nom)
  cas o.genre = "index"
    sql = "DROP INDEX " + CB_QN(o.schema, o.nom)
  cas o.genre = "sequence"
    sql = "DROP SEQUENCE " + CB_QN(o.schema, o.nom)
  cas o.genre = "macro"
    sql = sisinon(o.table, "DROP MACRO TABLE ", "DROP MACRO ") + CB_QN(o.schema, o.nom)
  fincas
  si sql = ""
    retourner
  finsi
  si cbui.confirmer("Supprimer " + minuscule(CB_GENRE_LIB(o.genre)) + " « " + CB_NOM_AFFICHE(o) + " » ?" + car(10) + car(10) + sql, "attention")
    si CB_EXECUTER_LISTE({sql}, "Suppression")
      cbase.courant = nul
      cbase.donnees = nul
      CB_DONNEES_VIDE("Objet supprimé : " + o.nom)
      CB_ACTUALISER(nul)
    finsi
  finsi
retourner

procedure CB_NOUVELLE_VUE(ev)
  si non CB_OUVERTE()
    retourner
  finsi
  locale de = "nom_table"
  si cbase.courant <> nul et cbase.courant.genre = "table"
    de = CB_ID(cbase.courant.nom)
  finsi
  CB_SQL_INSERER("CREATE OR REPLACE VIEW v_nouvelle AS" + car(10) + "SELECT *" + car(10) + "FROM " + de + ";")
  CB_STATUT("Complétez la vue puis Exécuter (F9).")
retourner

procedure CB_MODIFIER_VUE
  locale o = cbase.courant
  si o = nul ou o.genre <> "vue"
    CB_STATUT("Sélectionnez une vue.")
    retourner
  finsi
  locale d = o.sql
  si commencepar(majuscule(d), "CREATE VIEW")
    d = "CREATE OR REPLACE VIEW" + souschaine(d, 12)
  finsi
  CB_SQL_INSERER(d)
retourner

procedure CB_NOUVEL_INDEX(ev)
  locale t = CB_TABLE_COURANTE()
  si t = nul
    retourner
  finsi
  si cbase.mode <> "table"
    CB_STRUCTURE_TABLE(t)
  finsi
  cbase.onglets.valeur = 1
  CB_IDX_AJOUTER(nul)
  CB_STATUT("Complétez l'index (colonnes), puis Appliquer.")
retourner

procedure CB_IMPORTER(ev)
  si non CB_OUVERTE()
    retourner
  finsi
  locale p = cbui.ouvrirfichier{titre = "Importer des données", dossier = cbase.dossier, ;
                                filtre = "Données|*.csv;*.tsv;*.txt;*.parquet;*.json;*.ndjson;*.jsonl|Tous les fichiers|*"}
  si p = nul
    retourner
  finsi
  locale x = minuscule(fichier.extension(p))
  locale lecture = "read_csv_auto(" + CB_LIT(p) + ")"
  faire cas
  cas x = ".parquet"
    lecture = "read_parquet(" + CB_LIT(p) + ")"
  cas x = ".json" ou x = ".ndjson" ou x = ".jsonl"
    lecture = "read_json_auto(" + CB_LIT(p) + ")"
  fincas
  locale defaut = fichier.nom(p)
  si position(".", defaut) > 0
    defaut = gauche(defaut, position(".", defaut) - 1)
  finsi
  si cbase.courant <> nul et cbase.courant.genre = "table"
    defaut = cbase.courant.nom
  finsi
  locale n = cbui.demander("Table de destination (créée si elle n'existe pas, complétée sinon) :", defaut)
  si n = nul ou rogner(n) = ""
    retourner
  finsi
  n = rogner(n)
  locale existe = cbase.partable["main." + n] <> nul
  locale sql = sisinon(existe, "INSERT INTO " + CB_QN("main", n) + " BY NAME SELECT * FROM " + lecture, ;
                       "CREATE TABLE " + CB_QN("main", n) + " AS SELECT * FROM " + lecture)
  CB_STATUT("Import en cours…")
  locale t0 = systeme.horloge()
  essayer
    locale r = CB_SQL(sql)
    cbase.courant = {genre = "table", schema = "main", nom = n}
    cbase.donnees = nul
    CB_ACTUALISER(nul)
    CB_STATUT("Import terminé dans « " + n + " » en " + arrondi(systeme.horloge() - t0, 2) + " s.")
  capturer e
    CB_ERREUR("Import", e)
  finessayer
retourner

procedure CB_EXPORTER(ev)
  locale o = cbase.courant
  si o = nul ou (o.genre <> "table" et o.genre <> "vue")
    CB_STATUT("Sélectionnez une table ou une vue à exporter.")
    retourner
  finsi
  locale p = cbui.enregistrerfichier{nom = o.nom + ".csv", filtre = "CSV|*.csv|Parquet|*.parquet|JSON|*.json"}
  si p = nul
    retourner
  finsi
  locale x = minuscule(fichier.extension(p))
  locale fmt = "(FORMAT csv, HEADER)"
  faire cas
  cas x = ".parquet"
    fmt = "(FORMAT parquet)"
  cas x = ".json"
    fmt = "(FORMAT json, ARRAY true)"
  fincas
  locale filtre = rogner(chaine(sisinon(cbase.dfiltre.valeur = nul, "", cbase.dfiltre.valeur)))
  essayer
    CB_SQL("COPY (SELECT * FROM " + CB_QN(o.schema, o.nom) + sisinon(filtre = "", "", " WHERE " + filtre) + ") TO " + CB_LIT(p) + " " + fmt)
    CB_STATUT("Exporté : " + p + sisinon(filtre = "", "", " (avec le filtre de l'onglet Données)"))
  capturer e
    CB_ERREUR("Export", e)
  finessayer
retourner

procedure CB_EXPORTER_BASE
  si non CB_OUVERTE()
    retourner
  finsi
  locale p = cbui.enregistrerfichier{nom = "export_" + fichier.nom(cbase.chemin), filtre = "Dossier d'export|*"}
  si p = nul
    retourner
  finsi
  si position(".", fichier.nom(p)) > 0
    p = fichier.joindre(fichier.dossier(p), gauche(fichier.nom(p), position(".", fichier.nom(p)) - 1))
  finsi
  essayer
    CB_SQL("EXPORT DATABASE " + cbase.alias + " TO " + CB_LIT(p) + " (FORMAT parquet)")
    CB_STATUT("Base exportée dans le dossier " + p + " (schema.sql, load.sql et fichiers Parquet).")
  capturer e
    CB_ERREUR("Export de la base", e)
  finessayer
retourner

procedure CB_IMPORTER_BASE
  si non CB_OUVERTE()
    retourner
  finsi
  locale p = cbui.ouvrirfichier{titre = "Fichier schema.sql d'un dossier exporté", dossier = cbase.dossier, filtre = "schema.sql|schema.sql|Tous les fichiers|*"}
  si p = nul
    retourner
  finsi
  si cbui.confirmer("Importer le dossier « " + fichier.dossier(p) + " » dans la base ouverte ?", "question")
    essayer
      CB_SQL("IMPORT DATABASE " + CB_LIT(fichier.dossier(p)))
      CB_ACTUALISER(nul)
      CB_STATUT("Import terminé.")
    capturer e
      CB_ERREUR("Import de la base", e)
    finessayer
  finsi
retourner

procedure CB_EXPORTER_SCHEMA
  si non CB_OUVERTE()
    retourner
  finsi
  locale nl = car(10)
  locale t = "-- Schéma de " + fichier.nom(cbase.chemin) + " (concepteur de bases)" + nl + nl
  pour chaque q dans cbase.seqs
    t = t + CB_DDL(q) + nl
  suivant
  pour chaque x dans CB_TABLES_ORDONNEES()
    t = t + CB_DDL(x) + nl + nl
  suivant
  pour chaque v dans cbase.vues
    t = t + CB_DDL(v) + nl
  suivant
  pour chaque m dans cbase.macros
    t = t + CB_DDL(m) + nl
  suivant
  locale p = cbui.enregistrerfichier{nom = "schema.sql", filtre = "Scripts SQL|*.sql"}
  si p <> nul
    fichier.ecrire(p, t)
    CB_STATUT("Schéma enregistré : " + p)
  finsi
retourner

fonction CB_TABLES_ORDONNEES()
  && tables référencées avant celles qui les référencent (clés étrangères)
  locale faites = {}
  locale r = {}
  locale reste = #cbase.tables
  locale tours = 0
  tantque #r < reste et tours <= reste
    tours += 1
    pour chaque t dans cbase.tables
      si faites[t.nom] = nul
        locale pret = vrai
        pour chaque fk dans t.fks
          si fk.table <> t.nom et faites[fk.table] = nul et cbase.partable["main." + fk.table] <> nul
            pret = faux
          finsi
        suivant
        si pret ou tours = reste
          faites[t.nom] = vrai
          inserer(r, t)
        finsi
      finsi
    suivant
  fintantque
retourner r

&&
&& menus, clavier
&&

procedure CB_MENU(ev)
  locale choix = ev.texte
  si ev.chemin <> nul
    choix = ev.chemin[#ev.chemin]
  finsi
  faire cas
  cas choix = "Nouvelle base…"
    CB_NOUVELLE(nul)
  cas choix = "Ouvrir une base…"
    CB_OUVRIR_DIALOGUE(nul)
  cas choix = "Fermer la base"
    CB_FERMER_BASE()
  cas choix = "Actualiser (F5)"
    CB_ACTUALISER(nul)
  cas choix = "Informations"
    CB_INFOS(nul)
    cbase.onglets.valeur = 6
  cas choix = "Compacter la base"
    CB_COMPACTER(nul)
  cas choix = "Exporter la base (dossier)…"
    CB_EXPORTER_BASE()
  cas choix = "Importer une base exportée…"
    CB_IMPORTER_BASE()
  cas choix = "Exporter le schéma SQL…"
    CB_EXPORTER_SCHEMA()
  cas choix = "Fermer le concepteur"
    si CB_DONNEES_ABANDON_OK()
      CB_DETACHER()
      locale f = cbase.fen
      cbase.fen = nul
      f:fermer()
    finsi
  cas choix = "Nouvelle table…"
    CB_NOUVELLE_TABLE(nul)
  cas choix = "Structure de la table"
    cbase.onglets.valeur = 1
  cas choix = "Renommer la table…"
    CB_TABLE_RENOMMER()
  cas choix = "Dupliquer la table…"
    CB_TABLE_DUPLIQUER()
  cas choix = "Vider la table…"
    CB_TABLE_VIDER()
  cas choix = "Supprimer la table…"
    si CB_TABLE_COURANTE() <> nul
      CB_SUPPRIMER_OBJET(nul)
    finsi
  cas choix = "Importer des données (CSV, Parquet, JSON)…"
    CB_IMPORTER(nul)
  cas choix = "Exporter les données…"
    CB_EXPORTER(nul)
  cas choix = "Nouvelle vue…"
    CB_NOUVELLE_VUE(nul)
  cas choix = "Modifier la vue"
    CB_MODIFIER_VUE()
  cas choix = "Nouvel index…"
    CB_NOUVEL_INDEX(nul)
  cas choix = "Nouvelle séquence…"
    CB_SQL_INSERER("CREATE SEQUENCE seq_nouvelle START 1 INCREMENT 1;" + car(10) + ;
                   "-- utilisation : id INTEGER DEFAULT nextval('seq_nouvelle')")
  cas choix = "Nouvelle macro…"
    CB_SQL_INSERER("CREATE OR REPLACE MACRO ttc(ht, taux := 20) AS ht * (1 + taux / 100);")
  cas choix = "Nouveau schéma…"
    CB_SQL_INSERER("CREATE SCHEMA IF NOT EXISTS nouveau_schema;")
  cas choix = "Supprimer l'objet sélectionné…"
    CB_SUPPRIMER_OBJET(nul)
  cas choix = "Afficher les données"
    cbase.onglets.valeur = 2
    CB_DONNEES_CHARGER(1)
  cas choix = "Enregistrer les modifications (Ctrl+S)"
    CB_DONNEES_ENREGISTRER(nul)
  cas choix = "Annuler les modifications"
    CB_DONNEES_ANNULER(nul)
  cas choix = "Ajouter une ligne"
    CB_LIGNE_AJOUTER(nul)
  cas choix = "Supprimer les lignes sélectionnées"
    CB_LIGNE_SUPPRIMER(nul)
  cas choix = "Page précédente"
    CB_PAGE_PRECEDENTE(nul)
  cas choix = "Page suivante"
    CB_PAGE_SUIVANTE(nul)
  cas choix = "Nouvelle requête"
    CB_NOUVELLE_REQUETE(nul)
  cas choix = "Exécuter (F9)"
    CB_EXECUTER(nul)
  cas choix = "Exécuter la sélection"
    CB_EXECUTER_SELECTION(nul)
  cas choix = "Expliquer le plan"
    CB_EXPLIQUER(nul)
  cas choix = "Arrêter"
    CB_ARRETER(nul)
  cas choix = "Ouvrir un script…"
    CB_SCRIPT_OUVRIR(nul)
  cas choix = "Enregistrer le script…"
    CB_SCRIPT_ENREGISTRER(nul)
  cas choix = "Structure"
    cbase.onglets.valeur = 1
  cas choix = "Données"
    cbase.onglets.valeur = 2
    CB_ONGLET(nul)
  cas choix = "SQL"
    cbase.onglets.valeur = 3
  cas choix = "Schéma"
    cbase.onglets.valeur = 4
  cas choix = "DDL"
    cbase.onglets.valeur = 5
  cas choix = "Informations"
    cbase.onglets.valeur = 6
  cas choix = "À propos du concepteur de bases"
    cbui.alerte("Concepteur de bases DuckDB" + car(10) + car(10) + ;
                "Structure des tables (colonnes, clés, index, contraintes, commentaires), données, requêtes SQL, " + ;
                "schéma entité-relation, import et export CSV / Parquet / JSON." + car(10) + car(10) + ;
                "F5 : actualiser · F9 / Ctrl+Entrée : exécuter · Ctrl+S : enregistrer les données.", "information", "À propos")
  fincas
retourner

procedure CB_ONGLET(ev)
  && l'onglet Données se remplit à son affichage
  si CB_PAGE_ACTIVE() = 2 et cbase.donnees = nul et cbase.courant <> nul
    CB_DONNEES_CHARGER(1)
  finsi
retourner

fonction CB_PAGE_ACTIVE()
  && numéro de l'onglet affiché (1 Structure … 6 Informations)
retourner nombre(cbase.onglets.valeur)

fonction CB_CTRL(ev)
  locale m = sisinon(ev.modificateurs = nul, 0, ev.modificateurs)
retourner entier(m / 64) % 4 <> 0 ou entier(m / 1024) % 4 <> 0

procedure CB_TOUCHE(ev)
  faire cas
  cas ev.touche = 1073741886                     && F5
    CB_ACTUALISER(nul)
  cas ev.touche = 1073741890                     && F9
    CB_EXECUTER(nul)
  cas (ev.touche = 13 ou ev.touche = 1073741912) et CB_CTRL(ev) et CB_PAGE_ACTIVE() = 3
    CB_EXECUTER(nul)
    ev:arreter()
  cas ev.touche = 115 et CB_CTRL(ev)              && Ctrl+S
    si CB_PAGE_ACTIVE() = 3
      CB_SCRIPT_ENREGISTRER(nul)
    sinon
      CB_DONNEES_ENREGISTRER(nul)
    finsi
  fincas
retourner
