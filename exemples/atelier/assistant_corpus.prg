&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Atelier Lexis+ : corpus d'entraînement de l'assistant et spécialisation (LoRA).
&&
&& Assistant > Construire le corpus d'entraînement… : des paires « demande en français ->
&& réponse en Lexis+ » au format JSONL ({"messages": [système, utilisateur, assistant]}),
&& celui de entraînement.jsonl, tirées :
&&   - des procédures et fonctions des projets (.prg) : la demande vient de leurs
&&     commentaires (&& juste avant ou juste après l'en-tête), la réponse est leur code ;
&&   - des exemples des fichiers Markdown (blocs ```lexis : DOCUMENTATION.md…) ;
&&   - des fiches de la référence (lexis.documentation) : rôle -> fonction, fonction -> rôle.
&& Seul le code qui passe lexis.vérifier (aucune erreur) est retenu ; les doublons sont écartés.
&&
&& Assistant > Spécialiser le modèle (LoRA)… : écrit un petit programme d'entraînement
&& (paquets entraînement et gguf) dans le dossier temporaire et l'exécute comme un
&& programme du projet (journal dans la Console, bouton Arrêter) ; l'adaptateur produit
&& (.lora.gguf), ou le modèle fusionné, devient celui de l'assistant.

&&
&& Corpus
&&

procedure CORPUS_DIALOGUE
  globale corpusdlg
  si corpusdlg <> nul
    essayer
      corpusdlg.fen:premierplan()
      retourner
    capturer e
      corpusdlg = nul
    finessayer
  finsi
  locale f = ui.fenetre{titre = "Corpus d'entraînement de l'assistant", largeur = 760, hauteur = 560, disposition = "bordure", ;
                        sombre = reglages.sombre, densite = "compacte"}
  f.surfermeture = @CORPUS_FERME
  locale haut_ = f:ajouter(ui.colonne())
  haut_.ancrage = "haut"
  haut_.marge = 8
  haut_.espacement = 4
  haut_:ajouter(ui.etiquette("Sources : un dossier de projet (.prg, sous-dossiers compris) ou un fichier Markdown (.md) par ligne."))
  locale bas_ = f:ajouter(ui.colonne())
  bas_.ancrage = "bas"
  bas_.marge = 8
  bas_.espacement = 4
  locale opts = bas_:ajouter(ui.cases({"Procédures et fonctions commentées des projets", ;
                                       "Procédures sans commentaire (demande tirée du nom)", ;
                                       "Exemples des fichiers Markdown (blocs lexis)", ;
                                       "Fiches de la référence des fonctions et paquets"}))
  opts:cocher(1, vrai)
  opts:cocher(2, faux)
  opts:cocher(3, vrai)
  opts:cocher(4, vrai)
  locale rs = bas_:ajouter(ui.rangee())
  rs.espacement = 4
  locale ls = rs:ajouter(ui.etiquette("Fichier produit"))
  ls.largeurfixe = 110
  locale sortie_ = rs:ajouter(ui.saisie{texte = ASSIST_CHEMIN_CORPUS()})
  sortie_.poids = 1
  locale info = bas_:ajouter(ui.etiquette(""))
  locale rb = bas_:ajouter(ui.rangee())
  rb.espacement = 4
  ESPACE_BARRE(rb, nul)
  locale bok = rb:ajouter(ui.bouton("Construire", {defaut = vrai}))
  bok.surclic = @CORPUS_CONSTRUIRE
  locale bf = rb:ajouter(ui.bouton("Fermer", {annuler = vrai}))
  bf.surclic = @CORPUS_FERMER
  locale src = f:ajouter(ui.saisie{multiligne = vrai, texte = joindre(CORPUS_SOURCES_DEFAUT(), car(10))})
  src.ancrage = "centre"
  corpusdlg = {fen = f, sources = src, options = opts, sortie = sortie_, info = info, bouton = bok}
retourner

fonction CORPUS_SOURCES_DEFAUT()
  && projet ouvert, atelier, documentation de wdlexis+ si elle est trouvée près du runtime
  locale l = {}
  si dossier <> ""
    inserer(l, dossier)
  finsi
  locale at = systeme.dossierprogramme()
  si at <> nul et at <> "" et at <> dossier
    inserer(l, at)
  finsi
  locale outil = lexis.outil("wdlexisgen")
  locale cands = {}
  si outil <> nul
    inserer(cands, fichier.joindre(fichier.dossier(outil), "DOCUMENTATION.md"))
    inserer(cands, fichier.joindre(fichier.dossier(fichier.dossier(outil)), "DOCUMENTATION.md"))
  finsi
  inserer(cands, fichier.joindre(fichier.dossier(at), "DOCUMENTATION.md"))
  pour chaque c dans cands
    si fichier.existe(c)
      inserer(l, c)
      sortir
    finsi
  suivant
retourner l

procedure CORPUS_FERME(ev)
  globale corpusdlg
  corpusdlg = nul
retourner

procedure CORPUS_FERMER(ev)
  globale corpusdlg
  si corpusdlg <> nul
    locale f = corpusdlg.fen
    corpusdlg = nul
    f:fermer()
  finsi
retourner

procedure CORPUS_CONSTRUIRE(ev)
  globale corpusdlg
  locale d = corpusdlg
  si d = nul
    retourner
  finsi
  locale sources = {}
  pour chaque li dans decouper(remplacertexte(d.sources.valeur ou "", car(13), ""), car(10))
    si rogner(li) <> ""
      inserer(sources, rogner(li))
    finsi
  suivant
  locale dest = rogner(d.sortie.valeur ou "")
  si #sources = 0 ou dest = ""
    ui.alerte("Indiquez au moins une source et le fichier produit.", "attention", "Corpus")
    retourner
  finsi
  d.bouton.actif = faux
  locale st = {procedures = 0, exemples = 0, fiches = 0, ecartees = 0, fichiers = 0, vus = {}, lgs = {}}
  locale t0 = systeme.horloge()
  essayer
    pour chaque s dans sources
      si fichier.estdossier(s)
        si d.options:coche(1) ou d.options:coche(2)
          CORPUS_DOSSIER(s, st, d.options:coche(2), d.info)
        finsi
        si d.options:coche(3)
          pour chaque nom dans fichier.liste(s, vrai)
            si minuscule(fichier.extension(nom)) = ".md" et non CORPUS_CACHE(nom)
              CORPUS_MARKDOWN(fichier.joindre(s, nom), st)
            finsi
          suivant
        finsi
      sinonsi fichier.existe(s) et minuscule(fichier.extension(s)) = ".md"
        si d.options:coche(3)
          CORPUS_MARKDOWN(s, st)
        finsi
      sinonsi fichier.existe(s) et minuscule(fichier.extension(s)) = ".prg"
        CORPUS_FICHIER_PRG(s, fichier.dossier(s), st, d.options:coche(2))
      sinon
        SORTIE("[corpus] source ignorée : " + s + car(10))
      finsi
    suivant
    si d.options:coche(4)
      CORPUS_FICHES(st)
    finsi
    si #st.lgs = 0
      ui.alerte("Aucune paire retenue : vérifiez les sources.", "attention", "Corpus")
    sinon
      locale dd = fichier.dossier(dest)
      si dd <> "" et non fichier.existe(dd)
        fichier.creerdossier(dd)
      finsi
      fichier.ecrire(dest, joindre(st.lgs, car(10)) + car(10))
      reglages.assistantcorpus = dest
      ECRIRE_REGLAGES()
      assistant.corpus = nul          && relu à la prochaine demande (exemples proches)
      locale msg = #st.lgs + " paires écrites dans " + fichier.nom(dest) + " : " + st.procedures + " procédures (" + ;
                   st.fichiers + " fichiers), " + st.exemples + " exemples Markdown, " + st.fiches + " fiches ; " + ;
                   st.ecartees + " écartées (erreurs, doublons, longueur) - " + arrondi(systeme.horloge() - t0, 1) + " s"
      d.info.libelle = msg
      SORTIE("[corpus] " + msg + car(10))
      etat.libelle = "Corpus : " + #st.lgs + " paires"
    finsi
  capturer e
    ui.alerte("Construction interrompue : " + e, "erreur", "Corpus")
  finessayer
  si corpusdlg <> nul
    corpusdlg.bouton.actif = vrai
  finsi
retourner

fonction CORPUS_CACHE(nom)
  && dossiers cachés, archives macOS, dossiers de génération
  locale n = "/" + remplacertexte(nom, "\\", "/")
retourner "/." $ n ou "__MACOSX" $ n ou "/distribution/" $ n ou "/zig/" $ n

procedure CORPUS_DOSSIER(racine, st, sanscommentaire, info)
  pour chaque nom dans fichier.liste(racine, vrai)
    si minuscule(fichier.extension(nom)) = ".prg" et non CORPUS_CACHE(nom)
      CORPUS_FICHIER_PRG(fichier.joindre(racine, nom), racine, st, sanscommentaire)
      info.libelle = "… " + nom + " (" + #st.lgs + " paires)"
    finsi
  suivant
retourner

procedure CORPUS_FICHIER_PRG(chemin, racine, st, sanscommentaire)
  locale src = ""
  essayer
    src = remplacertexte(fichier.lire(chemin), car(13), "")
  capturer e
    retourner
  finessayer
  locale lgs = decouper(src, car(10))
  locale ents = {}
  pour chaque s dans lexis.structure(src)
    locale entete = minuscule(rogner(lgs[s.ligne] ou ""))
    si commencepar(entete, "procedure") ou commencepar(entete, "procédure") ou commencepar(entete, "fonction")
      inserer(ents, s.ligne)
    finsi
  suivant
  trier(ents)
  st.fichiers += 1
  pour k = 1 a #ents
    locale deb = ents[k]
    locale suiv = sisinon(k < #ents, ents[k + 1], #lgs + 1)
    locale fin_ = 0
    pour i = deb + 1 a suiv - 1
      locale li = minuscule(lgs[i])
      si commencepar(li, "retourner") ou commencepar(li, "finprocedure") ou commencepar(li, "finprocédure") ou commencepar(li, "finfonction")
        fin_ = i
        sortir
      finsi
    suivant
    si fin_ = 0
      fin_ = suiv - 1
      tantque fin_ > deb et (rogner(lgs[fin_]) = "" ou CORPUS_COMMENTAIRE(lgs[fin_]))
        fin_ -= 1
      fintantque
    sinon
      fin_ = CORPUS_FIN_INSTRUCTION(lgs, fin_, suiv - 1)
    finsi
    CORPUS_ENTITE(lgs, deb, fin_, chemin, racine, st, sanscommentaire)
  suivant
retourner

fonction CORPUS_COMMENTAIRE(li)
  locale t = rogner(li)
retourner commencepar(t, "&&") ou commencepar(t, "//") ou commencepar(t, "*")

fonction CORPUS_FIN_INSTRUCTION(lgs, i, maxi)
  && un « retourner » peut continuer sur les lignes suivantes (« ; » final, parenthèses,
  && accolades ou crochets ouverts)
  locale prof = 0
  locale j = i
  tantque j <= maxi
    locale t = ASSIST_SANS_CHAINES(lgs[j])
    locale c = position("&&", t)
    si c > 0
      t = gauche(t, c - 1)
    finsi
    pour k = 1 a #t
      locale ch = souschaine(t, k, 1)
      si ch = "(" ou ch = "{" ou ch = "["
        prof += 1
      sinonsi ch = ")" ou ch = "}" ou ch = "]"
        prof -= 1
      finsi
    suivant
    si prof <= 0 et non finitpar(rogner(t), ";")
      retourner j
    finsi
    j += 1
  fintantque
retourner maxi

procedure CORPUS_ENTITE(lgs, deb, fin_, chemin, racine, st, sanscommentaire)
  locale n = fin_ - deb + 1
  locale entete = rogner(lgs[deb])
  locale genre = sisinon(commencepar(minuscule(entete), "fonction"), "fonction", "procédure")
  locale sig = rogner(souschaine(entete, position(" ", entete) + 1))
  locale nomp = rogner(decouper(sig, "(")[1])
  && commentaires : juste avant l'en-tête, puis juste après
  locale com = {}
  locale i = deb - 1
  locale avant = {}
  tantque i >= 1 et CORPUS_COMMENTAIRE(lgs[i]) et #avant < 6
    inserer(avant, CORPUS_TEXTE_COMMENTAIRE(lgs[i]), 1)
    i -= 1
  fintantque
  pour chaque c dans avant
    inserer(com, c)
  suivant
  i = deb + 1
  tantque i <= fin_ et CORPUS_COMMENTAIRE(lgs[i]) et #com < 8
    inserer(com, CORPUS_TEXTE_COMMENTAIRE(lgs[i]))
    i += 1
  fintantque
  locale desc = CORPUS_DESCRIPTION(com)
  si desc = "" et sanscommentaire
    desc = CORPUS_NOM_EN_MOTS(nomp)
  finsi
  locale cod = joindre(CORPUS_TRANCHE(lgs, deb, fin_), car(10))
  si desc = "" ou n < 3 ou n > 80 ou #cod > 3500 ou #desc < 6
    st.ecartees += 1
    retourner
  finsi
  si CORPUS_DEJA_VU(st, cod) ou non CORPUS_CODE_VALIDE(cod, chemin, racine)
    st.ecartees += 1
    retourner
  finsi
  locale q = ""
  si #nomp % 2 = 0
    q = "Écris en Lexis+ la " + genre + " " + sig + " : " + desc
  sinon
    q = CORPUS_MAJUSCULE_INITIALE(desc) + sisinon(finitpar(desc, "."), "", ".") + " Écris la " + genre + " Lexis+ " + sig + "."
  finsi
  locale r = "Voici la " + genre + " " + nomp + "." + car(10) + car(10) + "```lexis" + car(10) + cod + car(10) + "```"
  CORPUS_AJOUTER(st, q, r)
  st.procedures += 1
retourner

fonction CORPUS_TEXTE_COMMENTAIRE(li)
  locale t = rogner(li)
  si commencepar(t, "&&") ou commencepar(t, "//")
    retourner rogner(souschaine(t, 3))
  finsi
retourner rogner(souschaine(t, 2))

fonction CORPUS_TRANCHE(lgs, deb, fin_)
  locale l = {}
  pour i = deb a fin_
    inserer(l, lgs[i])
  suivant
retourner l

fonction CORPUS_DESCRIPTION(com)
  && commentaires réunis en une phrase ; ceux qui ne décrivent rien (séparateurs, licence) sont ignorés
  locale l = {}
  pour chaque c dans com
    locale t = rogner(c)
    si t <> "" et non ("CC BY" $ t) et non commencepar(t, "---") et non commencepar(t, "===") et non commencepar(t, "***")
      inserer(l, t)
    finsi
  suivant
retourner rogner(joindre(l, " "))

fonction CORPUS_NOM_EN_MOTS(nomp)
  && TX_INSERER_TEXTE -> « tx inserer texte »
retourner minuscule(remplacertexte(nomp, "_", " "))

fonction CORPUS_MAJUSCULE_INITIALE(s)
  si s = ""
    retourner s
  finsi
retourner majuscule(gauche(s, 1)) + souschaine(s, 2)

fonction CORPUS_DEJA_VU(st, cod)
  locale h = hachage(cod)
  si st.vus[h]
    retourner vrai
  finsi
  st.vus[h] = vrai
retourner faux

fonction CORPUS_CODE_VALIDE(cod, chemin, racine)
  && aucune erreur de lexis.vérifier (les appels aux procédures du projet d'origine sont admis)
  && sans « projet » : l'analyse du projet entier coûterait une demi-seconde par appel
  locale o = {nom = fichier.nom(chemin), globales = faux, appelsinconnus = faux, collisions = faux, types = vrai}
  pour chaque p dans lexis.verifier(cod, o)
    si p.genre = "erreur"
      retourner faux
    finsi
  suivant
retourner vrai

procedure CORPUS_MARKDOWN(chemin, st)
  && blocs ```lexis (ou lexis-interface) avec le titre et le paragraphe qui les précèdent
  locale src = ""
  essayer
    src = remplacertexte(fichier.lire(chemin), car(13), "")
  capturer e
    retourner
  finessayer
  locale titre = "", para = {}, dans = faux, blk = {}, langage = ""
  pour chaque li dans decouper(src, car(10))
    locale t = rogner(li)
    si dans
      si commencepar(t, "```")
        dans = faux
        si commencepar(langage, "lexis")
          CORPUS_EXEMPLE(titre, joindre(para, " "), joindre(blk, car(10)), chemin, st)
        finsi
        para = {}
      sinon
        inserer(blk, li)
      finsi
      boucler
    finsi
    faire cas
    cas commencepar(t, "```")
      dans = vrai
      blk = {}
      langage = minuscule(rogner(souschaine(t, 4)))
    cas commencepar(t, "#")
      titre = rogner(remplacertexte(t, "#", ""))
      para = {}
    cas t = ""
      && un paragraphe se termine ; on garde le dernier avant un blk
    cas commencepar(t, "|") ou commencepar(t, "---")
      para = {}
    autrement
      si #para > 0 et rogner(para[#para]) = ""
        para = {}
      finsi
      inserer(para, CORPUS_SANS_MARKDOWN(t))
      si #para > 4
        retirer(para, 1)
      finsi
    fincas
  suivant
retourner

fonction CORPUS_SANS_MARKDOWN(t)
  locale r = t
  pour chaque c dans {"**", "`", "> ", "- "}
    si c = "- " ou c = "> "
      si commencepar(r, c)
        r = souschaine(r, 3)
      finsi
    sinon
      r = remplacertexte(r, c, "")
    finsi
  suivant
retourner rogner(r)

procedure CORPUS_EXEMPLE(titre, para, cod, chemin, st)
  locale n = #decouper(cod, car(10))
  si n < 2 ou #cod > 3500 ou (titre = "" et para = "")
    st.ecartees += 1
    retourner
  finsi
  si CORPUS_DEJA_VU(st, cod) ou non CORPUS_CODE_VALIDE(cod, "exemple.prg", fichier.dossier(chemin))
    st.ecartees += 1
    retourner
  finsi
  locale sujet = titre
  si para <> ""
    sujet = sisinon(titre = "", para, titre + " - " + para)
  finsi
  si #sujet > 600
    sujet = gauche(sujet, 600) + "…"
  finsi
  locale q = "Montre un exemple Lexis+ : " + sujet
  locale r = "Exemple :" + car(10) + car(10) + "```lexis" + car(10) + cod + car(10) + "```"
  CORPUS_AJOUTER(st, q, r)
  st.exemples += 1
retourner

procedure CORPUS_FICHES(st)
  && rôle -> fonction (pour trouver le bon nom), fonction -> rôle
  pour chaque d dans lexis.documentation()
    locale role = rogner(decouper(d.description, ". ")[1])
    si role <> "" et #role > 8
      locale sig = SIGNATURE_TYPEE(d)
      locale ou_ = sisinon(d.methode, "méthode de l'objet " + d.proprietaire, ;
                           sisinon(d.paquet = "base", "fonction intégrée", "paquet " + d.paquet))
      locale charge = ""
      si non d.methode et d.paquet <> "base" et d.paquet <> "es" et d.paquet <> "systeme"
        charge = " Le paquet s'utilise directement (" + d.paquet + ".…) ou se charge avec x = paquet(" + car(34) + d.paquet + car(34) + ")."
      finsi
      && une paire par fiche (rôle -> fonction) : la plupart des demandes partent d'un besoin
      CORPUS_AJOUTER(st, "En Lexis+, quelle fonction sert à : " + minuscule(gauche(role, 1)) + souschaine(role, 2) + " ?", ;
                     "`" + sig + "` (" + ou_ + ") : " + d.description + charge)
      st.fiches += 1
    finsi
  suivant
retourner

procedure CORPUS_AJOUTER(st, q, r)
  && une ligne JSONL : {"messages": [système, utilisateur, assistant]}
  inserer(st.lgs, "{" + car(34) + "messages" + car(34) + ": [" + ;
          CORPUS_MESSAGE("system", ASSIST_SYSTEME_COURT()) + ", " + ;
          CORPUS_MESSAGE("user", q) + ", " + CORPUS_MESSAGE("assistant", r) + "]}")
retourner

fonction CORPUS_MESSAGE(role, contenu)
retourner "{" + car(34) + "role" + car(34) + ": " + json(role) + ", " + car(34) + "content" + car(34) + ": " + json(contenu) + "}"

&&
&& Spécialisation (LoRA)
&&

procedure LORA_DIALOGUE
  globale loradlg
  si (execution <> nul et execution:actif()) ou (mlxprocessus <> nul et mlxprocessus:actif())
    ui.alerte("Un programme est déjà en cours.", "attention", "Spécialiser le modèle")
    retourner
  finsi
  locale mlx = MLX_DISPONIBLE()
  locale f = ui.fenetre{titre = "Spécialiser le modèle de l'assistant (LoRA)", largeur = 780, hauteur = sisinon(mlx, 760, 580), ;
                        disposition = "bordure", sombre = reglages.sombre, densite = "compacte"}
  locale col = f:ajouter(ui.colonne())
  col.ancrage = "centre"
  col.marge = 10
  col.espacement = 6
  locale ctl = {fen = f, mlx = nul}
  si mlx
    && macOS avec mlx-lm : entraînement sur le GPU de la puce Apple
    ctl.mlx = col:ajouter(ui.radio("MLX (mlx_lm.lora, GPU de la puce Apple) : modèle MLX", ;
                                   "wdlexis+ (processeur) : modèle GGUF"))
    ctl.mlx.valeur = 1
    ctl.mlxmodele = LORA_CHAMP(col, "Modèle MLX", sisinon(reglages.assistantmlxmodele <> nul et reglages.assistantmlxmodele <> "", ;
                               reglages.assistantmlxmodele, "mlx-community/Qwen2.5-Coder-1.5B-Instruct-4bit"))
    ctl.couches = LORA_CHAMP(col, "Couches adaptées", "16")
    ctl.mlxsortie = col:ajouter(ui.radio("Résultat : adaptateur MLX, servi par mlx_lm.server (assistant en mode serveur)", ;
                                         "Résultat : modèle GGUF fusionné (familles Llama et Mistral seulement)"))
    ctl.mlxsortie.valeur = 1
    ctl.economie = col:ajouter(ui.cases("Économiser la mémoire (gradient checkpointing, plus lent)"))
    ctl.economie:cocher(1, faux)
  finsi
  ctl.base = LORA_CHAMP(col, "Modèle de base", reglages.assistantmodele ou "")
  ctl.corpus = LORA_CHAMP(col, "Corpus (JSONL)", ASSIST_CHEMIN_CORPUS())
  ctl.sortie = LORA_CHAMP(col, "Dossier produit", ASSIST_DOSSIER_DONNEES())
  ctl.etapes = LORA_CHAMP(col, "Étapes", "600")
  ctl.lot = LORA_CHAMP(col, "Lot", "4")
  ctl.sequence = LORA_CHAMP(col, "Séquence (tokens)", "512")
  ctl.rang = LORA_CHAMP(col, "Rang LoRA", "8")
  ctl.lr = LORA_CHAMP(col, "Taux d'apprentissage", "0.0002")
  ctl.fusion = col:ajouter(ui.cases("Fusionner l'adaptateur dans un modèle autonome (sinon l'adaptateur est appliqué au chargement)"))
  ctl.fusion:cocher(1, faux)
  col:ajouter(ui.etiquette("wdlexis+ : calcul sur le processeur, de quelques heures à quelques jours pour un modèle de 0,5 à 1,5 milliard de paramètres."))
  si mlx
    col:ajouter(ui.etiquette("MLX : « Modèle de base » et « Fusionner » ne servent pas."))
    col:ajouter(ui.etiquette("Un modèle MLX donné par son dépôt Hugging Face est téléchargé au premier usage."))
  finsi
  col:ajouter(ui.etiquette("Le journal s'affiche dans la Console ; Arrêter (Maj+F5) interrompt l'entraînement."))
  locale rb = f:ajouter(ui.rangee())
  rb.ancrage = "bas"
  rb.marge = 8
  ESPACE_BARRE(rb, nul)
  locale bok = rb:ajouter(ui.bouton("Lancer", {defaut = vrai}))
  bok.surclic = @LORA_LANCER
  locale ban = rb:ajouter(ui.bouton("Annuler", {annuler = vrai}))
  ban.surclic = @LORA_ANNULER
  loradlg = ctl
retourner

fonction LORA_CHAMP(col, libelle, valeur_)
  locale r = col:ajouter(ui.rangee())
  r.espacement = 4
  locale l = r:ajouter(ui.etiquette(libelle))
  l.largeurfixe = 160
  locale s = r:ajouter(ui.saisie{texte = valeur_})
  s.poids = 1
retourner s

procedure LORA_ANNULER(ev)
  globale loradlg
  si loradlg <> nul
    locale f = loradlg.fen
    loradlg = nul
    f:fermer()
  finsi
retourner

procedure LORA_LANCER(ev)
  globale loradlg, execution, lorasortie
  locale c = loradlg
  si c = nul
    retourner
  finsi
  si c.mlx <> nul et nombre(chaine(c.mlx.valeur)) = 1
    LORA_LANCER_MLX(c)
    retourner
  finsi
  locale base_ = rogner(c.base.valeur ou "")
  locale corpus_ = rogner(c.corpus.valeur ou "")
  locale dest = rogner(c.sortie.valeur ou "")
  si base_ = "" ou non fichier.existe(base_)
    ui.alerte("Modèle de base introuvable.", "attention", "Spécialiser le modèle")
    retourner
  finsi
  si corpus_ = "" ou non fichier.existe(corpus_)
    ui.alerte("Corpus introuvable : Assistant > Construire le corpus d'entraînement.", "attention", "Spécialiser le modèle")
    retourner
  finsi
  si dest = ""
    dest = ASSIST_DOSSIER_DONNEES()
  finsi
  si non fichier.existe(dest)
    fichier.creerdossier(dest)
  finsi
  locale nomb = fichier.nom(base_)
  si minuscule(fichier.extension(nomb)) = ".gguf"
    nomb = gauche(nomb, #nomb - 5)
  finsi
  locale adapt = fichier.joindre(dest, nomb + "-lexis.lora.gguf")
  locale fus = sisinon(c.fusion:coche(1), fichier.joindre(dest, nomb + "-lexis.gguf"), "")
  locale p = {base = base_, corpus = corpus_, adapt = adapt, fus = fus, ;
              etapes = LORA_NOMBRE(c.etapes.valeur, 600), lot = LORA_NOMBRE(c.lot.valeur, 4), ;
              sequence = LORA_NOMBRE(c.sequence.valeur, 512), rang = LORA_NOMBRE(c.rang.valeur, 8), ;
              lr = LORA_NOMBRE(c.lr.valeur, 0.0002), points = fichier.joindre(dest, nomb + "-lexis-point")}
  locale dtemp = fichier.joindre(fichier.dossiertemp(), "wdlexis-assistant-lora")
  si non fichier.existe(dtemp)
    fichier.creerdossier(dtemp)
  finsi
  locale script = fichier.joindre(dtemp, "entrainer.prg")
  fichier.ecrire(script, LORA_SCRIPT(p))
  lorasortie = {adapt = adapt, fus = fus, base = base_}
  LORA_ANNULER(nul)
  console.valeur = "[assistant] programme d'entraînement : " + script + car(10)
  AFFICHER_ENSEMBLE("bas")
  bas.valeur = 2
  ETAT_BOUTONS("execution")
  etat.libelle = "Spécialisation du modèle en cours…"
  execution = lexis.executer(script, {sursortie = @SORTIE, surdemande = @DEMANDE, surfin = @LORA_FIN})
retourner

procedure LORA_LANCER_MLX(c)
  locale corpus_ = rogner(c.corpus.valeur ou "")
  locale modele = rogner(c.mlxmodele.valeur ou "")
  si corpus_ = "" ou non fichier.existe(corpus_)
    ui.alerte("Corpus introuvable : Assistant > Construire le corpus d'entraînement.", "attention", "Spécialiser le modèle")
    retourner
  finsi
  si modele = ""
    ui.alerte("Indiquez le modèle MLX (dossier ou dépôt Hugging Face).", "attention", "Spécialiser le modèle")
    retourner
  finsi
  locale gguf_ = nombre(chaine(c.mlxsortie.valeur)) = 2
  si gguf_ et non ("llama" $ minuscule(modele) ou "mistral" $ minuscule(modele))
    si non ui.confirmer("L'export GGUF de mlx-lm n'est sûr que pour les familles Llama et Mistral ; « " + MLX_NOM(modele) + ;
                        " » risque de donner un fichier inutilisable. Continuer quand même ?")
      retourner
    finsi
  finsi
  locale dest = rogner(c.sortie.valeur ou "")
  si dest = ""
    dest = ASSIST_DOSSIER_DONNEES()
  finsi
  locale p = {modele = modele, corpus = corpus_, sortie = dest, gguf = gguf_, ;
              etapes = LORA_NOMBRE(c.etapes.valeur, 600), lot = LORA_NOMBRE(c.lot.valeur, 4), ;
              sequence = LORA_NOMBRE(c.sequence.valeur, 512), rang = LORA_NOMBRE(c.rang.valeur, 8), ;
              lr = LORA_NOMBRE(c.lr.valeur, 0.0002), couches = sisinon(rogner(chaine(c.couches.valeur)) = "-1", -1, LORA_NOMBRE(c.couches.valeur, 16)), ;
              economie = c.economie:coche(1)}
  LORA_ANNULER(nul)
  MLX_ENTRAINER(p)
retourner

fonction LORA_NOMBRE(v, defaut)
  locale n = nombre(remplacertexte(rogner(chaine(v ou "")), ",", "."))
  si n = nul ou n <= 0
    retourner defaut
  finsi
retourner n

fonction LORA_SCRIPT(p)
  && programme d'entraînement autonome (exécuté par lexis.exécuter dans un interpréteur séparé)
  locale q = car(10)
  locale l = { ;
    "&& Spécialisation LoRA du modèle de l'assistant (écrit par l'atelier wdlexis+)", ;
    "base = " + json(p.base), ;
    "corpus = " + json(p.corpus), ;
    "adapt = " + json(p.adapt), ;
    "fus = " + json(p.fus), ;
    "? " + json("Modèle de base : ") + " + base", ;
    "m = entrainement.charger(base, {mode = " + json("lora") + ", rang = " + p.rang + ", alpha = " + (2 * p.rang) + "})", ;
    "d = entrainement.jsonl(corpus, m.tokeniseur, " + json("auto") + ")", ;
    "? " + json("Dialogues : ") + " + d:taille() + " + json(" ; le plus long : ") + " + d:pluslong() + " + json(" tokens") + "", ;
    "parts = d:separer(0.05)", ;
    "m:entrainer(parts[1], {etapes = " + p.etapes + ", lot = " + p.lot + ", sequence = " + p.sequence + ", lr = " + p.lr + ;
      ", validation = parts[2], evaluation = 50, journal = 10, sauvegarde = 200, chemin = " + json(p.points) + "})", ;
    "m:enregistrerlora(adapt)", ;
    "? " + json("Adaptateur : ") + " + adapt", ;
    "si fus <> " + json(""), ;
    "  gguf.fusionnerlora(base, adapt, fus, " + json("q8_0") + ")", ;
    "  ? " + json("Modèle fusionné : ") + " + fus", ;
    "finsi"}
retourner joindre(l, q) + q

procedure LORA_FIN(ev)
  globale lorasortie
  FIN(ev)
  si lorasortie = nul
    retourner
  finsi
  si ev.ok
    si lorasortie.fus <> "" et fichier.existe(lorasortie.fus)
      reglages.assistantmodele = lorasortie.fus
      reglages.assistantlora = ""
    sinonsi fichier.existe(lorasortie.adapt)
      reglages.assistantmodele = lorasortie.base
      reglages.assistantlora = lorasortie.adapt
    finsi
    ECRIRE_REGLAGES()
    ASSIST_FERMER_MODELE()
    ASSIST_LIBELLE_MODELE()
    SORTIE("[assistant] l'assistant utilise désormais " + fichier.nom(reglages.assistantmodele) + ;
           sisinon(reglages.assistantlora <> "", " + " + fichier.nom(reglages.assistantlora), "") + car(10))
  finsi
  lorasortie = nul
retourner
