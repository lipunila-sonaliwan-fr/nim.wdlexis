&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Atelier Lexis+ : assistant de programmation (modèle de langage GGUF local, paquet llm).
&&
&& Page « Assistant » (en bas) : une demande en français -> du code Lexis+.
&&   1. le modèle reçoit les règles du langage, les fiches de la référence
&&      (lexis.documentation) proches de la demande et quelques exemples (intégrés,
&&      puis tirés du corpus d'entraînement s'il existe) ;
&&   2. le code produit passe par lexis.vérifier et par un contrôle des fonctions de
&&      paquets (une fonction inventée est signalée) ;
&&   3. les problèmes sont renvoyés au modèle, qui corrige (3 essais au plus) ;
&&   4. le code est formaté (lexis.formater), puis inséré dans l'éditeur à la demande.
&& Modes : écrire du code, expliquer la sélection, corriger la sélection.
&& Aucun accès au réseau : le modèle (.gguf) et l'adaptateur LoRA facultatif sont des
&& fichiers choisis par l'usager ; le calcul se fait sur le processeur.
&&
&& La table globale « assistant » est créée par ASSISTANT_PAGE (principal.prg).

&&
&& Page
&&

procedure ASSISTANT_PAGE(onglets)
  globale assistant
  assistant = {modele = nul, chemin = "", lora = "", occupe = faux, arret = faux, cod = "", ;
               reponse = "", corpus = nul, connus = nul, alias = nul}
  locale p = onglets:ajouterpage("Assistant", "bordure")
  locale r = p:ajouter(ui.rangee())
  r.ancrage = "haut"
  r.marge = 1
  r.espacement = 2
  assistant.mode = r:ajouter(ui.combo())
  pour chaque m dans ASSIST_MODES()
    assistant.mode:ajouter(m)
  suivant
  assistant.mode:selectionner(1)
  assistant.mode.largeurfixe = 190
  assistant.mode.infobulle = "Écrire du code d'après la demande, ou travailler sur la sélection de l'éditeur"
  assistant.bgen = OUTIL_SYMBOLE(r, "executer", "Envoyer", "Ctrl+Entrée dans la demande : envoyer au modèle", @ASSIST_GENERER)
  assistant.barret = OUTIL_SYMBOLE(r, "arreter", "Arrêter", "interrompre la réponse", @ASSIST_ARRETER)
  assistant.barret.actif = faux
  ESPACE_BARRE(r, 8)
  assistant.binserer = OUTIL_SYMBOLE(r, "plus", "Insérer", "insérer le code au curseur de l'éditeur", @ASSIST_INSERER)
  assistant.bnouveau = OUTIL_SYMBOLE(r, "nouveau", "Nouveau fichier", "créer un fichier du projet avec ce code", @ASSIST_NOUVEAU_FICHIER)
  assistant.bcopier = OUTIL_SYMBOLE(r, "copier", "Copier", "copier le code dans le presse-papiers", @ASSIST_COPIER)
  assistant.binserer.actif = faux
  assistant.bnouveau.actif = faux
  assistant.bcopier.actif = faux
  ESPACE_BARRE(r, 8)
  assistant.contexte = r:ajouter(ui.cases("Fichier ouvert"))
  assistant.contexte:cocher(1, vrai)
  assistant.contexte.infobulle = "indiquer au modèle les procédures du fichier ouvert (il peut les appeler)"
  ESPACE_BARRE(r, nul)
  assistant.lblmodele = r:ajouter(ui.etiquette(""))
  OUTIL_SYMBOLE(r, "ouvrir", "Modèle…", "choisir le modèle GGUF (et l'adaptateur LoRA facultatif)", @ASSIST_CHOISIR_MODELE)
  locale s = p:ajouter(ui.separateur{vertical = vrai, position = 0.36})
  s.ancrage = "centre"
  && saisie et réponse sur plusieurs lignes, avec retour à la ligne automatique
  assistant.demande = s:ajouter(ui.saisie{multiligne = vrai, retourligne = vrai, ;
                        indication = "Décrivez en français ce que le code doit faire (Ctrl+Entrée pour envoyer)…"})
  assistant.demande.surtouchebas = @ASSIST_TOUCHE
  assistant.sortie = s:ajouter(ui.saisie{multiligne = vrai, retourligne = vrai, indication = ASSIST_ACCUEIL()})
  ASSIST_LIBELLE_MODELE()
retourner

fonction ASSIST_MODES()
retourner {"Écrire du code", "Expliquer la sélection", "Corriger la sélection"}

fonction ASSIST_ACCUEIL()
retourner "La réponse et le code vérifié s'affichent ici. Choisissez d'abord un modèle GGUF (bouton Modèle…) : " + ;
          "un petit modèle « instruct » orienté code, par exemple Qwen2.5-Coder 1.5B Instruct (Q4_K_M)."

procedure ASSIST_LIBELLE_MODELE
  si ASSIST_MOTEUR() = "serveur"
    assistant.lblmodele.libelle = "serveur " + ASSIST_SERVEUR_LIBELLE() + " "
    retourner
  finsi
  locale m = reglages.assistantmodele
  si m = nul ou m = ""
    assistant.lblmodele.libelle = "aucun modèle "
    retourner
  finsi
  assistant.lblmodele.libelle = fichier.nom(m) + sisinon(reglages.assistantlora <> nul et reglages.assistantlora <> "", ;
                                " + " + fichier.nom(reglages.assistantlora), "") + " "
retourner

procedure ASSIST_TOUCHE(ev)
  && Ctrl+Entrée (Cmd+Entrée) : envoyer
  si (ev.touche = 13 ou ev.touche = 1073741912) et CB_CTRL(ev)
    && le champ a déjà reçu le saut de ligne de la touche Entrée : on le retire
    locale v = assistant.demande.valeur ou ""
    si finitpar(v, car(10))
      assistant.demande.valeur = gauche(v, #v - 1)
    finsi
    ASSIST_GENERER(nul)
  finsi
retourner

procedure ASSIST_MODE_ET_AFFICHER(n)
  assistant.mode:selectionner(n)
  ASSISTANT_AFFICHER()
retourner

procedure ASSISTANT_AFFICHER
  && Assistant > Ouvrir l'assistant : page visible, demande prête
  AFFICHER_ENSEMBLE("bas")
  bas.valeur = ASSIST_NUMERO_PAGE()
  assistant.demande:focus()
retourner

fonction ASSIST_NUMERO_PAGE()
  && rang de la page Assistant dans les onglets du bas (créée en dernier)
retourner 9

&&
&& Modèle
&&

procedure ASSIST_CHOISIR_MODELE(ev)
  && moteur et modèle : fenêtre de assistant_mlx.prg
  MOTEUR_DIALOGUE()
retourner

procedure ASSIST_MODELE_CHANGE
  && après un changement de moteur ou de modèle
  ECRIRE_REGLAGES()
  ASSIST_FERMER_MODELE()
  ASSIST_LIBELLE_MODELE()
retourner

fonction ASSIST_DOSSIER_DEPART(p)
  si p <> nul et p <> "" et fichier.existe(p)
    retourner fichier.dossier(p)
  finsi
retourner dossier

procedure ASSIST_FERMER_MODELE
  si assistant.modele <> nul
    essayer
      assistant.modele:fermer()
    capturer e
    finessayer
  finsi
  assistant.modele = nul
  assistant.chemin = ""
  assistant.lora = ""
retourner

fonction ASSIST_MODELE()
  && modèle chargé (une fois) ; nul et message si aucun modèle n'est choisi
  locale p = reglages.assistantmodele
  si p = nul ou p = "" ou non fichier.existe(p)
    ui.alerte("Choisissez d'abord un modèle de langage au format GGUF (bouton « Modèle… » de la page Assistant)." + car(10) + car(10) + ;
              "Conseil : un petit modèle « instruct » orienté code, par exemple Qwen2.5-Coder 1.5B Instruct en Q4_K_M " + ;
              "(environ 1 Go), ou le modèle spécialisé produit par Assistant > Spécialiser le modèle.", "information", "Assistant")
    retourner nul
  finsi
  locale lo = reglages.assistantlora ou ""
  si assistant.modele <> nul et assistant.chemin = p et assistant.lora = lo
    retourner assistant.modele
  finsi
  ASSIST_FERMER_MODELE()
  etat.libelle = "Assistant : chargement de " + fichier.nom(p) + "…"
  assistant.modele = llm.charger(p)
  assistant.chemin = p
  si lo <> "" et fichier.existe(lo)
    assistant.modele:appliquerlora(lo)
  finsi
  assistant.lora = lo
retourner assistant.modele

&&
&& Demande
&&

procedure ASSIST_GENERER(ev)
  si assistant.occupe
    etat.libelle = "Assistant : une réponse est en cours (Arrêter pour l'interrompre)."
    retourner
  finsi
  locale mode = COMBO_TEXTE(assistant.mode, ASSIST_MODES())
  locale dem = rogner(assistant.demande.valeur ou "")
  locale sel = ""
  essayer
    sel = ed:selection() ou ""
  capturer e
    sel = ""
  finessayer
  si mode <> "Écrire du code" et rogner(sel) = ""
    ui.alerte("Sélectionnez d'abord du code dans l'éditeur.", "information", "Assistant")
    retourner
  finsi
  si mode = "Écrire du code" et dem = ""
    ui.alerte("Décrivez d'abord ce que le code doit faire.", "information", "Assistant")
    assistant.demande:focus()
    retourner
  finsi
  locale m = nul
  assistant.occupe = vrai
  assistant.arret = faux
  ASSIST_BOUTONS()
  essayer
    si ASSIST_MOTEUR() = "serveur"
      m = ASSIST_SERVEUR()         && assistant_mlx.prg : serveur compatible OpenAI (démarré au besoin)
    sinon
      m = ASSIST_MODELE()
    finsi
  capturer e
    ui.alerte("Le modèle n'a pas pu être chargé : " + e, "erreur", "Assistant")
    etat.libelle = "Assistant : modèle non chargé"
    m = nul
  finessayer
  si m = nul
    assistant.occupe = faux
    ASSIST_BOUTONS()
    retourner
  finsi
  assistant.arret = faux
  assistant.cod = ""
  ASSIST_BOUTONS()
  essayer
    ASSIST_DIALOGUE(m, mode, dem, sel)
  capturer e
    assistant.sortie.valeur = assistant.sortie.valeur + car(10) + car(10) + "[erreur] " + e
    etat.libelle = "Assistant : erreur"
  finessayer
  assistant.occupe = faux
  ASSIST_BOUTONS()
retourner

procedure ASSIST_DIALOGUE(m, mode, dem, sel)
  locale t0 = systeme.horloge()
  locale sujet = dem + " " + sel
  locale conv = ASSIST_CONV_NOUVELLE(m, ASSIST_SYSTEME(sujet))
  && exemples : intégrés (forme des réponses), puis les plus proches du corpus
  pour chaque ex dans ASSIST_EXEMPLES(sujet)
    ASSIST_CONV_AJOUTER(conv, "utilisateur", ex[1])
    ASSIST_CONV_AJOUTER(conv, "assistant", ex[2])
  suivant
  locale question = ASSIST_QUESTION(mode, dem, sel)
  assistant.sortie.valeur = ""
  assistant.reponse = ""
  etat.libelle = "Assistant : réponse en cours…"
  locale txt = ASSIST_CONV_DEMANDER(conv, question)
  si mode = "Expliquer la sélection" ou assistant.arret
    assistant.sortie.valeur = txt
    etat.libelle = "Assistant : " + sisinon(assistant.arret, "interrompu", "terminé") + " (" + ASSIST_DUREE(t0) + ")"
    retourner
  finsi
  locale cod = ASSIST_EXTRAIRE_CODE(txt)
  locale essais = 1
  locale pbs = ASSIST_PROBLEMES(cod)
  tantque cod <> "" et #pbs > 0 et essais < 3 et non assistant.arret
    essais += 1
    assistant.sortie.valeur = txt + car(10) + car(10) + "— Vérification : " + #pbs + " problème(s), correction " + essais + "/3…" + car(10)
    assistant.reponse = assistant.sortie.valeur
    etat.libelle = "Assistant : correction " + essais + "/3…"
    locale txt2 = ASSIST_CONV_DEMANDER(conv, ASSIST_DEMANDE_CORRECTION(pbs))
    locale cod2 = ASSIST_EXTRAIRE_CODE(txt2)
    si cod2 <> ""
      cod = cod2
      txt = txt2
      pbs = ASSIST_PROBLEMES(cod)
    sinon
      sortir
    finsi
  fintantque
  si cod <> ""
    locale f = nul
    essayer
      f = lexis.formater(cod, dossier)
    capturer e
      f = nul
    finessayer
    si f <> nul et f.ok
      cod = f.texte
    finsi
  finsi
  assistant.cod = cod
  assistant.sortie.valeur = ASSIST_COMPTE_RENDU(txt, cod, pbs, essais)
  etat.libelle = "Assistant : " + sisinon(cod = "", "réponse sans code", sisinon(#pbs = 0, "code vérifié", #pbs + " problème(s) restant(s)")) + ;
                 " (" + ASSIST_DUREE(t0) + ")"
retourner

fonction ASSIST_DUREE(t0)
retourner arrondi(systeme.horloge() - t0, 1) + " s"

fonction ASSIST_FLUX(morceau)
  && texte au fil de la génération ; faux interrompt
  assistant.reponse = assistant.reponse + morceau
  assistant.sortie.valeur = assistant.reponse
retourner non assistant.arret

procedure ASSIST_ARRETER(ev)
  assistant.arret = vrai
retourner

procedure ASSIST_BOUTONS
  assistant.bgen.actif = non assistant.occupe
  assistant.barret.actif = assistant.occupe
  locale ok = non assistant.occupe et assistant.cod <> ""
  assistant.binserer.actif = ok
  assistant.bnouveau.actif = ok
  assistant.bcopier.actif = ok
retourner

fonction ASSIST_QUESTION(mode, dem, sel)
  locale q = ""
  faire cas
  cas mode = "Expliquer la sélection"
    q = "Explique en français, simplement, ce que fait ce code Lexis+ (sans le réécrire)"
    si dem <> ""
      q = q + " ; précision : " + dem
    finsi
    q = q + " :" + car(10) + car(10) + "```lexis" + car(10) + sel + car(10) + "```"
  cas mode = "Corriger la sélection"
    q = "Corrige ce code Lexis+"
    si dem <> ""
      q = q + " (" + dem + ")"
    finsi
    locale pbs = ASSIST_PROBLEMES(sel)
    si #pbs > 0
      q = q + ". Le vérificateur signale :" + car(10) + ASSIST_LISTE_PROBLEMES(pbs)
    finsi
    q = q + car(10) + "Code :" + car(10) + "```lexis" + car(10) + sel + car(10) + "```" + car(10) + ;
        "Renvoie le code corrigé complet dans un seul blk ```lexis, puis une phrase sur ce qui a changé."
  autrement
    q = dem
    si assistant.contexte:coche(1)
      locale noms = ASSIST_PROCEDURES_FICHIER()
      si noms <> ""
        q = q + car(10) + car(10) + "(Procédures déjà définies dans le fichier ouvert, utilisables : " + noms + ")"
      finsi
    finsi
  fincas
retourner q

fonction ASSIST_PROCEDURES_FICHIER()
  locale l = {}
  essayer
    pour chaque s dans lexis.structure(ed:texte())
      si s.genre <> "globale" et #l < 40
        inserer(l, s.nom)
      finsi
    suivant
  capturer e
  finessayer
retourner joindre(l, ", ")

fonction ASSIST_DEMANDE_CORRECTION(pbs)
retourner "Le vérificateur de Lexis+ signale ces problèmes dans ton code :" + car(10) + ASSIST_LISTE_PROBLEMES(pbs) + car(10) + ;
          "Corrige-les et renvoie le code complet dans un seul blk ```lexis. N'utilise que des fonctions de la documentation fournie."

fonction ASSIST_LISTE_PROBLEMES(pbs)
  locale l = {}
  pour chaque p dans pbs
    si #l < 8
      inserer(l, "- ligne " + p.ligne + " : " + p.message)
    finsi
  suivant
retourner joindre(l, car(10))

fonction ASSIST_COMPTE_RENDU(txt, cod, pbs, essais)
  && explication du modèle (hors code), code final, résultat de la vérification
  locale expl = rogner(ASSIST_SANS_CODE(txt))
  locale l = {}
  si expl <> ""
    inserer(l, expl)
    inserer(l, "")
  finsi
  si cod = ""
    retourner joindre(l, car(10))
  finsi
  inserer(l, "```lexis")
  inserer(l, cod)
  inserer(l, "```")
  inserer(l, "")
  si #pbs = 0
    inserer(l, "✓ Vérifié par lexis.vérifier" + sisinon(essais > 1, " après " + (essais - 1) + " correction(s)", "") + ;
            " (relire le code avant de l'utiliser : la vérification ne garantit pas la logique).")
  sinon
    inserer(l, "⚠ Problèmes restants :")
    inserer(l, ASSIST_LISTE_PROBLEMES(pbs))
  finsi
retourner joindre(l, car(10))

&&
&& Conversation : modèle GGUF chargé (paquet llm) ou serveur compatible OpenAI
&&

fonction ASSIST_MOTEUR()
  && "gguf" (modèle local, paquet llm) ou "serveur" (MLX, llama.cpp, Ollama…)
retourner sisinon(reglages.assistantmoteur = "serveur", "serveur", "gguf")

fonction ASSIST_CONV_NOUVELLE(m, sys)
  si m.serveur <> nul
    retourner {natif = nul, serveur = m.serveur, messages = {{role = "system", content = sys}}}
  finsi
  locale c = m:conversation{systeme = sys, contexte = reglages.assistantcontexte ou 8192, ;
                            maxtokens = 1200, echantillonnage = {temperature = 0.2, topp = 0.9}}
retourner {natif = c, serveur = nul, messages = nul}

procedure ASSIST_CONV_AJOUTER(cv, role, txt)
  si cv.natif <> nul
    cv.natif:ajouter(role, txt)
  sinon
    inserer(cv.messages, {role = sisinon(role = "utilisateur", "user", role), content = txt})
  finsi
retourner

fonction ASSIST_CONV_DEMANDER(cv, q)
  && réponse (texte complet) ; le texte s'affiche au fil de l'eau (ASSIST_FLUX)
  si cv.natif <> nul
    locale r = cv.natif:demander(q, {flux = @ASSIST_FLUX})
    retourner chaine(r.texte ou "")
  finsi
  inserer(cv.messages, {role = "user", content = q})
  locale t = ASSIST_SERVEUR_DEMANDER(cv.serveur, cv.messages)     && assistant_mlx.prg
  inserer(cv.messages, {role = "assistant", content = t})
retourner t

&&
&& Code de la réponse
&&

fonction ASSIST_EXTRAIRE_CODE(txt)
  && contenu des blocs ``` (lexis ou sans langage) ; le plus long s'il y en a plusieurs
  locale lgs = decouper(remplacertexte(txt ou "", car(13), ""), car(10))
  locale meilleur = "", courant = {}, dedans = faux
  pour chaque li dans lgs
    locale t = rogner(li)
    si commencepar(t, "```")
      si dedans
        locale blk = joindre(courant, car(10))
        si #blk > #meilleur
          meilleur = blk
        finsi
        dedans = faux
      sinon
        dedans = vrai
        courant = {}
      finsi
      boucler
    finsi
    si dedans
      inserer(courant, li)
    finsi
  suivant
  si dedans et #courant > 0
    && blk non refermé (réponse interrompue ou limite de longueur)
    locale blk2 = joindre(courant, car(10))
    si #blk2 > #meilleur
      meilleur = blk2
    finsi
  finsi
retourner meilleur

fonction ASSIST_SANS_CODE(txt)
  locale l = {}, dedans = faux
  pour chaque li dans decouper(remplacertexte(txt ou "", car(13), ""), car(10))
    si commencepar(rogner(li), "```")
      dedans = non dedans
      boucler
    finsi
    si non dedans
      inserer(l, li)
    finsi
  suivant
retourner joindre(l, car(10))

&&
&& Vérification : lexis.vérifier + fonctions de paquets inconnues
&&

fonction ASSIST_PROBLEMES(cod)
  locale l = {}
  si rogner(cod ou "") = ""
    retourner l
  finsi
  locale o = {nom = "assistant.prg", projet = dossier, globales = faux, appelsinconnus = vrai, collisions = vrai, types = vrai}
  pour chaque p dans lexis.verifier(cod, o)
    si p.genre = "erreur" ou (p.genre = "avertissement" et ("n'est défini" $ p.message ou "inconnu" $ p.message))
      inserer(l, p)
    finsi
  suivant
  pour chaque p dans ASSIST_FONCTIONS_INCONNUES(cod)
    inserer(l, p)
  suivant
retourner l

procedure ASSIST_CHARGER_CONNUS
  && fonctions documentées par paquet (clés sans accents, en majuscules) ; méthodes à part
  si assistant.connus <> nul
    retourner
  finsi
  locale k = {}
  locale paq = {}
  pour chaque p dans lexis.paquets()
    paq[CLE(p.nom)] = vrai
  suivant
  pour chaque d dans lexis.documentation()
    si non d.methode et d.proprietaire <> nul et d.proprietaire <> ""
      k[CLE(d.proprietaire) + "." + CLE(d.nom)] = vrai
    finsi
  suivant
  assistant.connus = k
  assistant.paquets = paq
retourner

fonction ASSIST_FONCTIONS_INCONNUES(cod)
  && « paquet.fonction » (ou alias = paquet("...")) absent de la documentation
  ASSIST_CHARGER_CONNUS()
  locale l = {}
  locale alias = {}
  locale lgs = decouper(remplacertexte(cod, car(13), ""), car(10))
  && alias : x = paquet("interface")
  pour chaque li dans lgs
    locale t = rogner(li)
    locale p = position("paquet(", minuscule(t))
    si p > 0 et position("=", t) > 0 et position("=", t) < p
      locale nomvar = rogner(gauche(t, position("=", t) - 1))
      pour chaque mc dans {"locale ", "globale ", "local "}
        si commencepar(minuscule(nomvar), mc)
          nomvar = rogner(souschaine(nomvar, #mc + 1))
        finsi
      suivant
      nomvar = CLE(nomvar)
      locale reste = souschaine(t, p + 7)
      locale nompaq = rogner(remplacertexte(remplacertexte(decouper(reste, ")")[1], car(34), ""), "'", ""))
      alias[nomvar] = CLE(nompaq)
    finsi
  suivant
  pour i = 1 a #lgs
    locale t = lgs[i]
    locale c = position("&&", t)
    si c > 0
      t = gauche(t, c - 1)
    finsi
    pour chaque appel dans ASSIST_APPELS_POINTES(t)
      locale pq = alias[appel[1]] ou appel[1]
      si assistant.paquets[pq] et non assistant.connus[pq + "." + appel[2]]
        inserer(l, {genre = "erreur", ligne = i, colonne = 1, ;
                    message = "« " + minuscule(appel[1]) + "." + minuscule(appel[2]) + " » n'existe pas dans le paquet « " + minuscule(pq) + ;
                              " » : utilise une fonction de la documentation"})
      finsi
    suivant
  suivant
retourner l

fonction ASSIST_APPELS_POINTES(t)
  && {{NOM, FONCTION}...} pour chaque « nom.fonction( » ou « nom.fonction{ » hors chaînes
  locale l = {}
  locale propre = ASSIST_SANS_CHAINES(t)
  locale n = #propre
  locale i = 1
  tantque i <= n
    locale ch = souschaine(propre, i, 1)
    si ASSIST_LETTRE(ch) et (i = 1 ou non ASSIST_LETTRE(souschaine(propre, i - 1, 1)) et souschaine(propre, i - 1, 1) <> "." et souschaine(propre, i - 1, 1) <> ":")
      locale j = i
      tantque j <= n et ASSIST_LETTRE(souschaine(propre, j, 1))
        j += 1
      fintantque
      si j <= n et souschaine(propre, j, 1) = "."
        locale k = j + 1
        tantque k <= n et ASSIST_LETTRE(souschaine(propre, k, 1))
          k += 1
        fintantque
        si k > j + 1 et k <= n et (souschaine(propre, k, 1) = "(" ou souschaine(propre, k, 1) = "{")
          inserer(l, {CLE(souschaine(propre, i, j - i)), CLE(souschaine(propre, j + 1, k - j - 1))})
        finsi
        i = k
        boucler
      finsi
      i = j
      boucler
    finsi
    i += 1
  fintantque
retourner l

fonction ASSIST_LETTRE(ch)
retourner ch <> "" et (contient("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", ch) ou code(ch) > 127)

fonction ASSIST_SANS_CHAINES(t)
  && remplace le contenu des chaînes par des espaces
  locale r = {}, dans = ""
  pour i = 1 a #t
    locale ch = souschaine(t, i, 1)
    si dans <> ""
      si ch = dans
        dans = ""
      finsi
      inserer(r, " ")
    sinonsi ch = car(34) ou ch = "'"
      dans = ch
      inserer(r, " ")
    sinon
      inserer(r, ch)
    finsi
  suivant
retourner joindre(r, "")

&&
&& Contexte donné au modèle : règles, fiches de la référence, exemples
&&

fonction ASSIST_SYSTEME_COURT()
  && en-tête commun à l'assistant et au corpus d'entraînement
retourner "Tu es l'assistant de programmation de wdlexis+. Tu écris du code Lexis+, un langage de programmation " + ;
          "en français. Réponds en français, brièvement, puis donne le code complet dans un seul blk ```lexis."

fonction ASSIST_SYSTEME(sujet)
  locale l = {ASSIST_SYSTEME_COURT(), "", ASSIST_REGLES()}
  locale fiches = ASSIST_FICHES(sujet, 14)
  si #fiches > 0
    inserer(l, "")
    inserer(l, "Documentation utile (signature : rôle) :")
    pour chaque f dans fiches
      inserer(l, f)
    suivant
  finsi
retourner joindre(l, car(10))

fonction ASSIST_REGLES()
retourner joindre({ ;
  "Règles de Lexis+ :", ;
  "- Une instruction par ligne ; une ligne terminée par « ; » continue sur la suivante. Commentaires : && jusqu'à la fin de la ligne.", ;
  "- Blocs : si / sinonsi / sinon / finsi ; faire cas / cas c / autrement / fincas ; pour i = 1 a 10 [pas 2] / suivant ; " + ;
    "pour chaque v dans t / suivant ; pour chaque k, v dans t / suivant ; tantque c / fintantque ; sortir ; boucler ; " + ;
    "essayer / capturer e / finessayer ; erreur \"message\". Pas d'accolades de blk, pas de « end », pas de « then ».", ;
  "- procedure NOM(a, b) … retourner ; fonction NOM(a) … retourner valeur. Le « retourner » final s'écrit en début de ligne. " + ;
    "Noms des procédures en MAJUSCULES ; appel : NOM(a, b).", ;
  "- Variables : « locale x = 0 » dans une procédure ; un nom non déclaré est global (« globale x » pour l'assumer). " + ;
    "La casse et les accents des noms ne comptent pas (total = TOTAL).", ;
  "- Valeurs : nul, vrai, faux, nombres, \"chaînes\", tables {1, 2} et {nom = \"Ada\"} (index à partir de 1). " + ;
    "#t : longueur. + concatène les chaînes. = égalité, <> différence, $ inclusion (\"a\" $ \"abc\"), et, ou, non. sisinon(c, a, b).", ;
  "- Tables : inserer(t, v), t.nom, t[\"clé\"], joindre(t, \", \"), decouper(s, \",\"), trier(t[, @COMPARER]). " + ;
    "Chaînes : longueur, majuscule, minuscule, rogner, souschaine(s, debut, n), position(sous, s), remplacertexte(s, a, b), commencepar, contient.", ;
  "- Afficher : ? a, b (?? sans retour à la ligne). Saisir : saisir(\"invite\"). Conversion : chaine(v), nombre(s).", ;
  "- Paquets : x = paquet(\"nom\") ou nom.fonction(...) directement (es, systeme, fichier, json...). " + ;
    "Interface : ui = paquet(\"interface\") ; fen = ui.fenetre{titre = \"…\", largeur = 400, hauteur = 300} ; " + ;
    "b = fen:ajouter(ui.bouton(\"OK\")) ; b.surclic = @CLIC ; ui.executer() à la fin du programme principal ; " + ;
    "un gestionnaire reçoit ev, les données partagées sont des variables globales.", ;
  "- Les instructions du programme principal sont en tête du fichier principal, avant la première procédure.", ;
  "- N'invente aucune fonction : n'utilise que les fonctions intégrées, celles de la documentation ci-dessous et les procédures que tu écris."}, car(10))

fonction ASSIST_MOTS(s)
  && mots significatifs d'une demande (minuscules, sans accents)
  locale vides = " le la les un une des de du d l et ou en a au aux pour par avec dans sur qui que quoi est sont ce cet cette ces " + ;
                 "mon ma mes ton ta tes son sa ses leur leurs nous vous il elle on je tu y ne pas plus tres bien faire fais fait " + ;
                 "ecris ecrire ecrit code programme procedure fonction lexis moi me se si puis aussi comme tout tous toute toutes " + ;
                 "chaque quand donne donner affiche afficher veux voudrais peux peut doit dois "
  locale l = {}
  locale t = CLE_TRI(s)
  pour chaque ch dans {".", ",", ";", ":", "!", "?", "(", ")", "{", "}", "[", "]", car(34), "'", "’", "=", "+", "-", "/", "*", car(10), car(9)}
    t = remplacertexte(t, ch, " ")
  suivant
  pour chaque m dans decouper(t, " ")
    si #m >= 3 et non (" " + m + " " $ vides)
      inserer(l, m)
    finsi
  suivant
retourner l

fonction ASSIST_FICHES(sujet, n)
  && fiches de la référence les plus proches de la demande : « - signature : rôle »
  si #refentrees = 0
    CHARGER_REFERENCE()
  finsi
  locale mots = ASSIST_MOTS(sujet)
  && un mot courant de la demande appelle le paquet correspondant
  locale paqs = {fenetre = "interface", bouton = "interface", formulaire = "interface", saisie = "interface", liste = "interface", ;
                 tableau = "interface", menu = "interface", fichier = "fichier", dossier = "fichier", csv = "csv", json = "json", ;
                 http = "http", web = "http", url = "http", sqlite = "sqlite", sql = "base", pdf = "publication", ;
                 image = "dessin", dessin = "dessin", archive = "archive", zip = "archive", modele = "llm", ia = "llm", ;
                 tache = "tache", date = "base", heure = "base", serie = "serie", mqtt = "mqtt"}
  && paquets visés par la demande ; paquets spécialisés écartés s'ils ne sont pas nommés
  locale vises = {}
  pour chaque m dans mots
    si paqs[m] <> nul
      vises[paqs[m]] = vrai
    finsi
    vises[m] = vrai
  suivant
  locale speciaux = " webview entrainement tenseur gguf llm audio dessin archive mqtt usb serie trame wdreka lucene firebird ssh sftp ftp profileur test lexis rapport document fil tache "
  && rareté de chaque mot : un mot présent dans beaucoup de fiches compte peu
  locale poids = {}
  pour chaque m dans mots
    locale rac = sisinon(#m > 6, gauche(m, 6), m)
    locale df = 0
    pour chaque d dans refentrees
      si rac $ d.recherche
        df += 1
      finsi
    suivant
    poids[m] = 1 / (1 + df / 15)
  suivant
  locale classes = {}
  pour chaque d dans refentrees
    locale sc = 0
    locale nomd = CLE_TRI(d.nom)
    locale pq = CLE_TRI(d.paquet)
    pour chaque m dans mots
      locale rac = sisinon(#m > 6, gauche(m, 6), m)
      si rac $ nomd
        sc += 3 * poids[m]
      sinonsi rac $ d.recherche
        sc += poids[m]
      finsi
    suivant
    si sc > 0
      si vises[pq]
        sc += 0.5
      sinonsi " " + pq + " " $ speciaux
        sc -= 1
      finsi
      si d.methode et non vises[pq]
        sc -= 0.3
      finsi
    finsi
    si sc >= 0.6
      inserer(classes, chaine(100000 - entier(sc * 1000)) + car(1) + chaine(#classes + 1000) + car(1) + d.paquet + car(1) + d.signature)
    finsi
  suivant
  trier(classes)
  locale l = {}
  locale parpaquet = {}
  pour chaque c dans classes
    si #l >= n
      sortir
    finsi
    locale parts = decouper(c, car(1))
    locale d = docs[parts[3] + ui.sep + parts[4]]
    && au plus 5 fiches par paquet : d'autres paquets utiles restent visibles
    si d <> nul et (parpaquet[d.paquet] ou 0) < 5
      parpaquet[d.paquet] = (parpaquet[d.paquet] ou 0) + 1
      inserer(l, "- " + SIGNATURE_TYPEE(d) + " : " + decouper(d.description, ". ")[1] + ;
              sisinon(d.paquet <> "base" et non d.methode, " (paquet " + d.paquet + ")", ""))
    finsi
  suivant
retourner l

fonction ASSIST_EXEMPLES(sujet)
  && deux exemples intégrés (forme des réponses), puis deux exemples proches tirés du corpus
  locale l = {}
  locale integres = ASSIST_EXEMPLES_INTEGRES()
  inserer(l, integres[1])
  inserer(l, integres[2])
  pour chaque ex dans ASSIST_EXEMPLES_CORPUS(sujet, 2)
    inserer(l, ex)
  suivant
retourner l

fonction ASSIST_EXEMPLES_INTEGRES()
  locale q = car(10)
  locale b = "```lexis"
  locale f = "```"
retourner { ;
  {"Écris une fonction qui calcule la moyenne d'une liste de nombres.", ;
   "La fonction parcourt la liste et renvoie nul si elle est vide." + q + q + b + q + ;
   "fonction MOYENNE(valeurs)" + q + ;
   "  && moyenne d'une liste de nombres (nul si la liste est vide)" + q + ;
   "  si #valeurs = 0" + q + ;
   "    retourner nul" + q + ;
   "  finsi" + q + ;
   "  locale somme = 0" + q + ;
   "  pour chaque v dans valeurs" + q + ;
   "    somme += v" + q + ;
   "  suivant" + q + ;
   "retourner somme / #valeurs" + q + f}, ;
  {"Une fenêtre avec un bouton qui compte les clics.", ;
   "Le compteur est une variable globale, partagée avec le gestionnaire du clic." + q + q + b + q + ;
   "ui = paquet(" + car(34) + "interface" + car(34) + ")" + q + ;
   "fen = ui.fenetre{titre = " + car(34) + "Compteur" + car(34) + ", largeur = 300, hauteur = 150}" + q + ;
   "compteur = 0" + q + ;
   "lib = fen:ajouter(ui.etiquette(" + car(34) + "0 clic" + car(34) + "))" + q + ;
   "b = fen:ajouter(ui.bouton(" + car(34) + "Cliquer" + car(34) + "))" + q + ;
   "b.surclic = @CLIC" + q + ;
   "ui.executer()" + q + q + ;
   "procedure CLIC(ev)" + q + ;
   "  globale compteur" + q + ;
   "  compteur += 1" + q + ;
   "  lib.libelle = chaine(compteur) + " + car(34) + " clic(s)" + car(34) + q + ;
   "retourner" + q + f}}

fonction ASSIST_EXEMPLES_CORPUS(sujet, n)
  && exemples du corpus (Assistant > Construire le corpus) dont la demande partage le plus de mots
  locale l = {}
  ASSIST_CHARGER_CORPUS()
  si #assistant.corpus = 0
    retourner l
  finsi
  locale mots = ASSIST_MOTS(sujet)
  si #mots = 0
    retourner l
  finsi
  locale classes = {}
  pour i = 1 a #assistant.corpus
    locale e = assistant.corpus[i]
    locale sc = 0
    pour chaque m dans mots
      si sisinon(#m > 6, gauche(m, 6), m) $ e.cle
        sc += 1
      finsi
    suivant
    si sc >= 2
      inserer(classes, chaine(1000 - sc) + car(1) + chaine(100000 + i))
    finsi
  suivant
  trier(classes)
  pour chaque c dans classes
    si #l >= n
      sortir
    finsi
    locale e2 = assistant.corpus[nombre(decouper(c, car(1))[2]) - 100000]
    si #e2.q + #e2.r < 3000
      inserer(l, {e2.q, e2.r})
    finsi
  suivant
retourner l

procedure ASSIST_CHARGER_CORPUS
  && corpus JSONL lu une fois : demande, réponse, clé de recherche
  si assistant.corpus <> nul
    retourner
  finsi
  assistant.corpus = {}
  locale p = ASSIST_CHEMIN_CORPUS()
  si non fichier.existe(p)
    retourner
  finsi
  essayer
    pour chaque li dans fichier.lignes(p)
      si rogner(li) <> ""
        locale j = dejson(li)
        locale q = "", r = ""
        pour chaque msg dans j.messages
          si msg.role = "user"
            q = msg.content
          sinonsi msg.role = "assistant"
            r = msg.content
          finsi
        suivant
        si q <> "" et r <> ""
          inserer(assistant.corpus, {q = q, r = r, cle = CLE_TRI(q)})
        finsi
      finsi
    suivant
  capturer e
    etat.libelle = "Assistant : corpus illisible (" + e + ")"
  finessayer
retourner

fonction ASSIST_DOSSIER_DONNEES()
  locale d = fichier.joindre(fichier.dossierperso(), ".wdlexis-assistant")
  si non fichier.existe(d)
    fichier.creerdossier(d)
  finsi
retourner d

fonction ASSIST_CHEMIN_CORPUS()
retourner reglages.assistantcorpus ou fichier.joindre(ASSIST_DOSSIER_DONNEES(), "corpus.jsonl")

&&
&& Code produit : insérer, nouveau fichier, copier
&&

procedure ASSIST_INSERER(ev)
  si assistant.cod = ""
    retourner
  finsi
  ed:inserer(assistant.cod + car(10))
  ed:focus()
  ANALYSER(vrai)
retourner

procedure ASSIST_NOUVEAU_FICHIER(ev)
  si assistant.cod = ""
    retourner
  finsi
  locale nom = ui.demander("Nom du nouveau fichier (dans le projet) :", "assistant.prg")
  si nom = nul ou nom = ""
    retourner
  finsi
  si fichier.extension(nom) = ""
    nom = nom + ".prg"
  finsi
  locale p = fichier.joindre(dossier, nom)
  si fichier.existe(p) et non ui.confirmer("« " + nom + " » existe déjà : le remplacer ?")
    retourner
  finsi
  fichier.ecrire(p, assistant.cod + car(10))
  ed:ouvrir(p)
  ARBRE_PROJET()
  ANALYSER(vrai)
retourner

procedure ASSIST_COPIER(ev)
  si assistant.cod <> ""
    ed:pressepapiers(assistant.cod)
    etat.libelle = "Code copié dans le presse-papiers."
  finsi
retourner

fonction COMBO_TEXTE(ct, items)
  && texte choisi d'une liste déroulante (sa valeur est l'indice, à partir de 1)
  locale i = nombre(chaine(ct.valeur ou ""))
  si i = nul ou i < 1
    retourner items[1]
  finsi
retourner items[i] ou items[1]
