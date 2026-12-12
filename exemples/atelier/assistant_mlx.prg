&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Atelier Lexis+ : moteurs de l'assistant autres que le modèle GGUF local.
&&
&& - Serveur compatible OpenAI (/v1/chat/completions) : mlx_lm.server (MLX, macOS sur
&&   puce Apple), llama-server (llama.cpp), Ollama… La réponse arrive au fil de l'eau :
&&   curl écrit le flux (SSE) dans un fichier que l'atelier relit dans l'ordre ; sans
&&   curl, une requête simple (paquet http) donne la réponse d'un coup.
&& - MLX (macOS, « brew install mlx-lm ») : Spécialiser le modèle passe par mlx_lm.lora
&&   (corpus coupé en train.jsonl / valid.jsonl, fichier de configuration YAML), puis
&&   - soit l'adaptateur MLX est servi par mlx_lm.server (démarré par l'atelier quand
&&     l'assistant en a besoin, arrêté à la fermeture),
&&   - soit mlx_lm.fuse fusionne et exporte un GGUF (famille Llama : Llama, Mistral),
&&     qui devient le modèle local de l'assistant.

&&
&& Outils MLX
&&

fonction MLX_OUTIL(nom)
  && chemin d'une commande de mlx-lm (macOS) ; les applications lancées depuis le Finder
  && n'ont pas le PATH du terminal : on cherche aussi dans les dossiers de Homebrew
  si systeme.plateforme() <> "macosx"
    retourner nul
  finsi
  locale dossiers = {"/opt/homebrew/bin", "/usr/local/bin", fichier.joindre(fichier.dossierperso(), ".local/bin")}
  si reglages.assistantmlxdossier <> nul et reglages.assistantmlxdossier <> ""
    inserer(dossiers, reglages.assistantmlxdossier, 1)
  finsi
  pour chaque d dans dossiers
    locale p = fichier.joindre(d, nom)
    si fichier.existe(p)
      retourner p
    finsi
  suivant
  locale r = nul
  essayer
    r = systeme.capturer("/bin/sh -lc " + MLX_Q("command -v " + nom))
  capturer e
    r = nul
  finessayer
  si r <> nul et r.code = 0 et rogner(r.sortie) <> ""
    retourner rogner(decouper(r.sortie, car(10))[1])
  finsi
retourner nul

fonction MLX_DISPONIBLE()
retourner MLX_OUTIL("mlx_lm.lora") <> nul

fonction MLX_EXEC(cmd)
  && systeme.lancer passe par le shell : « exec » le remplace par la commande, pour
  && qu'Arrêter atteigne bien mlx_lm (et non le seul shell)
  si systeme.plateforme() = "windows"
    retourner cmd
  finsi
retourner "exec " + cmd

fonction MLX_Q(s)
  && argument de commande entre guillemets (sh ; cmd.exe sous Windows)
  si systeme.plateforme() = "windows"
    retourner car(34) + remplacertexte(s, car(34), "") + car(34)
  finsi
retourner "'" + remplacertexte(s, "'", "'" + car(92) + "''") + "'"

&&
&& Spécialisation par MLX (mlx_lm.lora)
&&

fonction MLX_DONNEES(corpus_, dd)
  && corpus JSONL -> dd/train.jsonl et dd/valid.jsonl (une ligne sur 20 pour la validation)
  si non fichier.existe(dd)
    fichier.creerdossier(dd)
  finsi
  locale tr = {}, va = {}
  locale i = 0
  pour chaque li dans fichier.lignes(corpus_)
    si rogner(li) <> ""
      i += 1
      si i % 20 = 0
        inserer(va, li)
      sinon
        inserer(tr, li)
      finsi
    finsi
  suivant
  si #va = 0 et #tr > 0
    inserer(va, tr[#tr])
  finsi
  fichier.ecrire(fichier.joindre(dd, "train.jsonl"), joindre(tr, car(10)) + car(10))
  fichier.ecrire(fichier.joindre(dd, "valid.jsonl"), joindre(va, car(10)) + car(10))
retourner {train = #tr, valid = #va}

fonction MLX_CONFIG(p)
  && options de mlx_lm.lora (fichier YAML passé par -c) ; les chaînes sont écrites en JSON,
  && que YAML accepte
  locale l = { ;
    "# mlx_lm.lora : spécialisation de l'assistant (écrit par l'atelier wdlexis+)", ;
    "model: " + json(p.modele), ;
    "train: true", ;
    "data: " + json(p.donnees), ;
    "fine_tune_type: " + json("lora"), ;
    "optimizer: " + json("adamw"), ;
    "mask_prompt: true", ;
    "num_layers: " + p.couches, ;
    "batch_size: " + p.lot, ;
    "iters: " + p.etapes, ;
    "val_batches: 25", ;
    "learning_rate: " + p.lr, ;
    "steps_per_report: 10", ;
    "steps_per_eval: 100", ;
    "adapter_path: " + json(p.adapt), ;
    "save_every: 100", ;
    "max_seq_length: " + p.sequence, ;
    "grad_checkpoint: " + sisinon(p.economie, "true", "false"), ;
    "seed: 0", ;
    "lora_parameters:", ;
    "  rank: " + p.rang, ;
    "  dropout: 0.0", ;
    "  scale: 20.0"}
retourner joindre(l, car(10)) + car(10)

procedure MLX_ENTRAINER(p)
  && p : modele (dossier MLX ou dépôt Hugging Face), corpus, sortie (dossier), etapes, lot,
  && sequence, rang, lr, couches, economie, gguf (vrai : fusion et export GGUF)
  globale mlxprocessus, mlxtache
  locale outil = MLX_OUTIL("mlx_lm.lora")
  si outil = nul
    ui.alerte("mlx_lm.lora est introuvable : installez mlx-lm (brew install mlx-lm).", "attention", "Spécialiser le modèle")
    retourner
  finsi
  si non fichier.existe(p.sortie)
    fichier.creerdossier(p.sortie)
  finsi
  locale nom = MLX_NOM(p.modele)
  p.donnees = fichier.joindre(p.sortie, "mlx-donnees")
  p.adapt = fichier.joindre(p.sortie, nom + "-lexis-mlx")
  locale n = MLX_DONNEES(p.corpus, p.donnees)
  locale cfg = fichier.joindre(p.sortie, "mlx-lora.yaml")
  fichier.ecrire(cfg, MLX_CONFIG(p))
  systeme.fixerenv("PYTHONUNBUFFERED", "1")      && journal ligne à ligne
  locale cmd = MLX_Q(outil) + " -c " + MLX_Q(cfg)
  console.valeur = "[assistant] MLX : " + n.train + " exemples d'entraînement, " + n.valid + " de validation" + car(10) + ;
                   "$ " + cmd + car(10)
  AFFICHER_ENSEMBLE("bas")
  bas.valeur = 2
  ETAT_BOUTONS("execution")
  boutons.pause.actif = faux
  mlxtache = {etape = "lora", p = p, debut = systeme.horloge()}
  etat.libelle = "MLX : chargement du modèle…"
  mlxprocessus = systeme.lancer(MLX_EXEC(cmd), @MLX_LIGNE, @MLX_FIN)
retourner

fonction MLX_NOM(m)
  && nom court d'un modèle MLX : dernier élément du chemin ou du dépôt
  locale t = remplacertexte(rogner(m), car(92), "/")
  tantque finitpar(t, "/")
    t = gauche(t, #t - 1)
  fintantque
  locale parts = decouper(t, "/")
retourner parts[#parts]

procedure MLX_LIGNE(ev)
  globale mlxtache
  SORTIE(ev.ligne + car(10))
  si mlxtache <> nul et commencepar(ev.ligne, "Iter ")
    locale it = rogner(decouper(souschaine(ev.ligne, 6), ":")[1])
    etat.libelle = "MLX : itération " + it + " / " + mlxtache.p.etapes
  finsi
retourner

procedure MLX_FIN(ev)
  globale mlxprocessus, mlxtache
  mlxprocessus = nul
  locale t = mlxtache
  si t = nul
    ETAT_BOUTONS("repos")
    retourner
  finsi
  si ev.arrete ou ev.code <> 0
    mlxtache = nul
    ETAT_BOUTONS("repos")
    SORTIE("[assistant] " + t.etape + sisinon(ev.arrete, " arrêté", " : échec (code " + ev.code + ")") + car(10))
    etat.libelle = "MLX : " + sisinon(ev.arrete, "arrêté", "échec")
    retourner
  finsi
  si t.etape = "lora"
    si t.p.gguf
      MLX_FUSIONNER(t.p)
      retourner
    finsi
    && adaptateur MLX servi par mlx_lm.server
    reglages.assistantmoteur = "serveur"
    reglages.assistantmlxmodele = t.p.modele
    reglages.assistantmlxadaptateur = t.p.adapt
    si reglages.assistantserveur = nul ou reglages.assistantserveur = ""
      reglages.assistantserveur = "http://127.0.0.1:8080/v1"
    finsi
    SERVEUR_ARRETER()             && redémarré avec le nouvel adaptateur à la prochaine demande
    ASSIST_MODELE_CHANGE()
    SORTIE("[assistant] adaptateur MLX : " + t.p.adapt + car(10) + ;
           "[assistant] l'assistant utilise mlx_lm.server (démarré à la prochaine demande)." + car(10))
    etat.libelle = "MLX : spécialisation terminée (" + arrondi((systeme.horloge() - t.debut) / 60, 1) + " min)"
  sinonsi t.etape = "fuse"
    locale g = MLX_TROUVER_GGUF(t.p.fusion)
    si g = nul
      SORTIE("[assistant] aucun fichier .gguf produit dans " + t.p.fusion + car(10))
    sinon
      reglages.assistantmoteur = "gguf"
      reglages.assistantmodele = g
      reglages.assistantlora = ""
      ASSIST_MODELE_CHANGE()
      SORTIE("[assistant] modèle GGUF : " + g + car(10) + "[assistant] l'assistant utilise désormais ce modèle." + car(10))
      etat.libelle = "MLX : modèle GGUF prêt"
    finsi
  finsi
  mlxtache = nul
  ETAT_BOUTONS("repos")
retourner

procedure MLX_FUSIONNER(p)
  && mlx_lm.fuse : adaptateur fusionné, poids décompressés, export GGUF
  globale mlxprocessus, mlxtache
  locale outil = MLX_OUTIL("mlx_lm.fuse")
  si outil = nul
    SORTIE("[assistant] mlx_lm.fuse introuvable" + car(10))
    mlxtache = nul
    ETAT_BOUTONS("repos")
    retourner
  finsi
  && les options ont changé de nom selon les versions : on lit l'aide
  locale aide = ""
  essayer
    aide = systeme.capturer(MLX_Q(outil) + " --help").sortie
  capturer e
    aide = ""
  finessayer
  si non ("--export-gguf" $ aide)
    SORTIE("[assistant] cette version de mlx_lm.fuse n'exporte pas en GGUF ; l'adaptateur MLX reste utilisable en mode serveur : " + ;
           p.adapt + car(10))
    mlxtache = nul
    ETAT_BOUTONS("repos")
    retourner
  finsi
  locale deq = ""
  si "--dequantize" $ aide
    deq = " --dequantize"
  sinonsi "--de-quantize" $ aide
    deq = " --de-quantize"
  finsi
  p.fusion = fichier.joindre(p.sortie, MLX_NOM(p.modele) + "-lexis-fusion")
  locale cmd = MLX_Q(outil) + " --model " + MLX_Q(p.modele) + " --adapter-path " + MLX_Q(p.adapt) + ;
               " --save-path " + MLX_Q(p.fusion) + deq + " --export-gguf"
  si "--gguf-path" $ aide
    cmd = cmd + " --gguf-path " + MLX_Q(MLX_NOM(p.modele) + "-lexis.gguf")
  finsi
  SORTIE("$ " + cmd + car(10))
  mlxtache = {etape = "fuse", p = p, debut = systeme.horloge()}
  etat.libelle = "MLX : fusion et export GGUF…"
  mlxprocessus = systeme.lancer(MLX_EXEC(cmd), @MLX_LIGNE, @MLX_FIN)
retourner

fonction MLX_TROUVER_GGUF(d)
  si d = nul ou non fichier.existe(d)
    retourner nul
  finsi
  pour chaque nom dans fichier.liste(d, vrai)
    si minuscule(fichier.extension(nom)) = ".gguf"
      retourner fichier.joindre(d, nom)
    finsi
  suivant
retourner nul

procedure MLX_ARRETER
  && Arrêter (barre d'outils) pendant un entraînement MLX
  globale mlxprocessus
  si mlxprocessus <> nul et mlxprocessus:actif()
    mlxprocessus:arreter()
    etat.libelle = "Arrêt demandé…"
  finsi
retourner

&&
&& Serveur compatible OpenAI
&&

fonction ASSIST_SERVEUR_URL()
  locale u = rogner(reglages.assistantserveur ou "")
  si u = ""
    u = "http://127.0.0.1:8080/v1"
  finsi
  tantque finitpar(u, "/")
    u = gauche(u, #u - 1)
  fintantque
retourner u

fonction ASSIST_SERVEUR_LIBELLE()
  locale u = ASSIST_SERVEUR_URL()
  locale h = u
  si "://" $ h
    h = souschaine(h, position("://", h) + 3)
  finsi
  h = decouper(h, "/")[1]
  si reglages.assistantmlxmodele <> nul et reglages.assistantmlxmodele <> ""
    h = h + " (" + MLX_NOM(reglages.assistantmlxmodele) + ;
        sisinon(reglages.assistantmlxadaptateur <> nul et reglages.assistantmlxadaptateur <> "", " + adaptateur", "") + ")"
  finsi
retourner h

fonction ASSIST_SERVEUR_PRET(u)
  locale r = nul
  essayer
    r = http.requete{methode = "GET", url = u + "/models", delai = 2}
  capturer e
    retourner faux
  finessayer
retourner r <> nul et r.statut = 200

fonction ASSIST_SERVEUR()
  && {serveur = {url, modele}} si le serveur répond ; démarre mlx_lm.server au besoin
  locale u = ASSIST_SERVEUR_URL()
  locale srv = {serveur = {url = u, modele = rogner(reglages.assistantserveurmodele ou "")}}
  si ASSIST_SERVEUR_PRET(u)
    retourner srv
  finsi
  si reglages.assistantmlxmodele <> nul et reglages.assistantmlxmodele <> "" et MLX_OUTIL("mlx_lm.server") <> nul
    SERVEUR_DEMARRER()
    locale t0 = systeme.horloge()
    && premier lancement : le modèle peut être téléchargé depuis Hugging Face
    tantque systeme.horloge() - t0 < 600 et non assistant.arret
      si serveurprocessus = nul ou non serveurprocessus:actif()
        sortir
      finsi
      etat.libelle = "Assistant : démarrage de mlx_lm.server… " + arrondi(systeme.horloge() - t0) + " s"
      si ASSIST_SERVEUR_PRET(u)
        etat.libelle = "Assistant : serveur prêt"
        retourner srv
      finsi
      systeme.attendre(1)
    fintantque
  finsi
  ui.alerte("Le serveur " + u + " ne répond pas." + car(10) + car(10) + ;
            "Démarrez-le (par exemple : mlx_lm.server --model <modèle MLX>, llama-server -m <modèle.gguf>, ou ollama serve), " + ;
            "ou indiquez un modèle MLX dans Assistant > Choisir le modèle pour que l'atelier le démarre.", "attention", "Assistant")
retourner nul

fonction MLX_PORT(u)
  && port de l'adresse du serveur (8080 par défaut)
  locale h = u
  si "://" $ h
    h = souschaine(h, position("://", h) + 3)
  finsi
  h = decouper(h, "/")[1]
  si ":" $ h
    locale n = nombre(decouper(h, ":")[2])
    si n <> nul
      retourner n
    finsi
  finsi
retourner 8080

procedure SERVEUR_DEMARRER
  globale serveurprocessus
  si serveurprocessus <> nul et serveurprocessus:actif()
    retourner
  finsi
  locale outil = MLX_OUTIL("mlx_lm.server")
  locale cmd = MLX_Q(outil) + " --model " + MLX_Q(reglages.assistantmlxmodele) + ;
               " --host 127.0.0.1 --port " + MLX_PORT(ASSIST_SERVEUR_URL())
  si reglages.assistantmlxadaptateur <> nul et reglages.assistantmlxadaptateur <> "" et fichier.existe(reglages.assistantmlxadaptateur)
    cmd = cmd + " --adapter-path " + MLX_Q(reglages.assistantmlxadaptateur)
  finsi
  systeme.fixerenv("PYTHONUNBUFFERED", "1")
  SORTIE("[assistant] $ " + cmd + car(10))
  serveurprocessus = systeme.lancer(MLX_EXEC(cmd), @SERVEUR_LIGNE, @SERVEUR_FIN)
retourner

procedure SERVEUR_LIGNE(ev)
  SORTIE("[mlx_lm.server] " + ev.ligne + car(10))
retourner

procedure SERVEUR_FIN(ev)
  globale serveurprocessus
  serveurprocessus = nul
  SORTIE("[assistant] mlx_lm.server terminé (code " + ev.code + ")" + car(10))
retourner

procedure SERVEUR_ARRETER
  globale serveurprocessus
  si serveurprocessus <> nul
    essayer
      si serveurprocessus:actif()
        serveurprocessus:arreter()
      finsi
    capturer e
    finessayer
    serveurprocessus = nul
  finsi
retourner

fonction ASSIST_SERVEUR_CORPS(srv, messages, flux)
  locale l = {}
  pour chaque msg dans messages
    inserer(l, CORPUS_MESSAGE(msg.role, msg.content))
  suivant
  locale c = "{" + car(34) + "messages" + car(34) + ": [" + joindre(l, ", ") + "], " + ;
             car(34) + "stream" + car(34) + ": " + sisinon(flux, "true", "false") + ", " + ;
             car(34) + "max_tokens" + car(34) + ": 1200, " + ;
             car(34) + "temperature" + car(34) + ": 0.2, " + ;
             car(34) + "top_p" + car(34) + ": 0.9"
  si srv.modele <> ""
    c = c + ", " + car(34) + "model" + car(34) + ": " + json(srv.modele)
  finsi
retourner c + "}"

fonction ASSIST_SERVEUR_DEMANDER(srv, messages)
  && réponse au fil de l'eau : curl écrit le flux SSE dans un fichier relu dans l'ordre
  locale dt = fichier.joindre(fichier.dossiertemp(), "wdlexis-assistant-requete")
  si non fichier.existe(dt)
    fichier.creerdossier(dt)
  finsi
  locale req = fichier.joindre(dt, "requete.json")
  locale out = fichier.joindre(dt, "reponse.txt")
  fichier.ecrire(req, ASSIST_SERVEUR_CORPS(srv, messages, vrai))
  fichier.ecrire(out, "")
  locale curl = sisinon(systeme.plateforme() = "windows", "curl.exe", "curl")
  locale cmd = curl + " -sS -N -X POST -H " + MLX_Q("Content-Type: application/json") + ;
               " --data-binary " + MLX_Q("@" + req) + " -o " + MLX_Q(out) + " " + MLX_Q(srv.url + "/chat/completions")
  locale base_ = assistant.reponse
  locale st = {n = 0, parts = {}}
  locale p = nul
  essayer
    p = systeme.lancer(MLX_EXEC(cmd))
  capturer e
    p = nul
  finessayer
  si p <> nul
    locale vu = 0
    tantque p:actif()
      systeme.attendre(0.08)
      si assistant.arret
        p:arreter()
        sortir
      finsi
      ASSIST_SSE_LIRE(fichier.lire(out), st, faux)
      si #st.parts <> vu
        vu = #st.parts
        assistant.reponse = base_ + joindre(st.parts, "")
        assistant.sortie.valeur = assistant.reponse
      finsi
    fintantque
    ASSIST_SSE_LIRE(fichier.lire(out), st, vrai)
  finsi
  locale t = joindre(st.parts, "")
  si t = "" et non assistant.arret
    && pas de flux (curl absent, serveur sans streaming, erreur) : requête simple
    locale brut = ""
    si p <> nul
      brut = fichier.lire(out)
    finsi
    si "error" $ brut
      erreur "le serveur a répondu : " + gauche(rogner(brut), 400)
    finsi
    locale ent = {}
    ent["Content-Type"] = "application/json"
    locale r = http.requete{methode = "POST", url = srv.url + "/chat/completions", entetes = ent, ;
                            corps = ASSIST_SERVEUR_CORPS(srv, messages, faux), delai = 900}
    si r.statut <> 200
      erreur "le serveur a répondu " + r.statut + " : " + gauche(rogner(r.corps ou ""), 400)
    finsi
    locale j = dejson(r.corps)
    t = chaine(j.choices[1].message.content ou "")
  finsi
  assistant.reponse = base_ + t
  assistant.sortie.valeur = assistant.reponse
retourner t

procedure ASSIST_SSE_LIRE(brut, st, final)
  && lignes « data: {...} » complètes, une seule fois chacune, dans l'ordre du fichier
  locale lgs = decouper(remplacertexte(brut ou "", car(13), ""), car(10))
  locale n = #lgs
  si non final et n > 0
    n = n - 1                     && la dernière ligne peut être incomplète
  finsi
  pour i = st.n + 1 a n
    locale t = rogner(lgs[i])
    si commencepar(t, "data:")
      locale d = rogner(souschaine(t, 6))
      si d <> "[DONE]" et d <> ""
        essayer
          locale j = dejson(d)
          locale c = j.choices[1].delta.content
          si c <> nul
            inserer(st.parts, chaine(c))
          finsi
        capturer e
        finessayer
      finsi
    finsi
  suivant
  si n > st.n
    st.n = n
  finsi
retourner

&&
&& Fenêtre « Moteur de l'assistant »
&&

procedure MOTEUR_DIALOGUE
  globale moteurdlg
  locale f = ui.fenetre{titre = "Moteur de l'assistant", largeur = 760, hauteur = 600, disposition = "bordure", ;
                        sombre = reglages.sombre, densite = "compacte"}
  locale col = f:ajouter(ui.colonne())
  col.ancrage = "centre"
  col.marge = 10
  col.espacement = 6
  locale d = {fen = f}
  d.moteur = col:ajouter(ui.radio("Modèle GGUF local (wdlexis+, calcul sur le processeur)", ;
                                  "Serveur compatible OpenAI (MLX, llama.cpp, Ollama…)"))
  d.moteur.valeur = sisinon(ASSIST_MOTEUR() = "serveur", 2, 1)
  col:ajouter(ui.etiquette("Modèle local"))
  d.gguf = MOTEUR_CHAMP(col, "Modèle (.gguf)", reglages.assistantmodele ou "", @MOTEUR_PARCOURIR_GGUF)
  d.lora = MOTEUR_CHAMP(col, "Adaptateur LoRA", reglages.assistantlora ou "", @MOTEUR_PARCOURIR_LORA)
  d.contexte = MOTEUR_CHAMP(col, "Contexte (tokens)", chaine(reglages.assistantcontexte ou 8192), nul)
  col:ajouter(ui.etiquette("Serveur"))
  d.url = MOTEUR_CHAMP(col, "Adresse", ASSIST_SERVEUR_URL(), nul)
  d.nom = MOTEUR_CHAMP(col, "Nom du modèle", reglages.assistantserveurmodele ou "", nul)
  d.mlx = MOTEUR_CHAMP(col, "Modèle MLX", reglages.assistantmlxmodele ou "", nul)
  d.mlxa = MOTEUR_CHAMP(col, "Adaptateur MLX", reglages.assistantmlxadaptateur ou "", nul)
  col:ajouter(ui.etiquette("Nom du modèle : facultatif (Ollama : obligatoire, par exemple qwen2.5-coder:1.5b)."))
  col:ajouter(ui.etiquette("Modèle MLX : dossier ou dépôt Hugging Face (ex. mlx-community/Qwen2.5-Coder-1.5B-Instruct-4bit)."))
  col:ajouter(ui.etiquette("S'il est indiqué, l'atelier démarre mlx_lm.server quand le serveur ne répond pas."))
  d.info = col:ajouter(ui.etiquette(MOTEUR_INFO_MLX()))
  locale rb = f:ajouter(ui.rangee())
  rb.ancrage = "bas"
  rb.marge = 8
  rb.espacement = 4
  locale bt = rb:ajouter(ui.bouton("Tester le serveur"))
  bt.surclic = @MOTEUR_TESTER
  ESPACE_BARRE(rb, nul)
  locale bok = rb:ajouter(ui.bouton("Enregistrer", {defaut = vrai}))
  bok.surclic = @MOTEUR_ENREGISTRER
  locale ban = rb:ajouter(ui.bouton("Annuler", {annuler = vrai}))
  ban.surclic = @MOTEUR_FERMER
  moteurdlg = d
retourner

fonction MOTEUR_INFO_MLX()
  si systeme.plateforme() <> "macosx"
    retourner "MLX : macOS sur puce Apple seulement."
  finsi
  locale p = MLX_OUTIL("mlx_lm.server")
  si p = nul
    retourner "MLX : mlx-lm n'est pas installé (brew install mlx-lm)."
  finsi
retourner "MLX : " + fichier.dossier(p) + " (mlx_lm.server, mlx_lm.lora, mlx_lm.fuse)"

fonction MOTEUR_CHAMP(col, libelle, valeur_, parcourir)
  locale r = col:ajouter(ui.rangee())
  r.espacement = 4
  locale l = r:ajouter(ui.etiquette(libelle))
  l.largeurfixe = 140
  locale s = r:ajouter(ui.saisie{texte = valeur_})
  s.poids = 1
  si parcourir <> nul
    locale b = r:ajouter(ui.bouton("Parcourir…"))
    b.surclic = parcourir
  finsi
retourner s

procedure MOTEUR_PARCOURIR_GGUF(ev)
  globale moteurdlg
  locale p = ui.ouvrirfichier{titre = "Modèle de langage (GGUF)", dossier = ASSIST_DOSSIER_DEPART(moteurdlg.gguf.valeur), ;
                              filtre = "Modèles GGUF|*.gguf|Tous les fichiers|*"}
  si p <> nul
    moteurdlg.gguf.valeur = p
  finsi
retourner

procedure MOTEUR_PARCOURIR_LORA(ev)
  globale moteurdlg
  locale p = ui.ouvrirfichier{titre = "Adaptateur LoRA (.lora.gguf)", dossier = ASSIST_DOSSIER_DEPART(moteurdlg.lora.valeur), ;
                              filtre = "Adaptateurs|*.gguf|Tous les fichiers|*"}
  si p <> nul
    moteurdlg.lora.valeur = p
  finsi
retourner

procedure MOTEUR_TESTER(ev)
  globale moteurdlg
  locale u = rogner(moteurdlg.url.valeur ou "")
  tantque finitpar(u, "/")
    u = gauche(u, #u - 1)
  fintantque
  si ASSIST_SERVEUR_PRET(u)
    moteurdlg.info.libelle = "✓ " + u + " répond."
  sinon
    moteurdlg.info.libelle = "✗ " + u + " ne répond pas" + ;
      sisinon(rogner(moteurdlg.mlx.valeur ou "") <> "", " (l'atelier démarrera mlx_lm.server à la première demande).", ".")
  finsi
retourner

procedure MOTEUR_ENREGISTRER(ev)
  globale moteurdlg
  locale d = moteurdlg
  si d = nul
    retourner
  finsi
  reglages.assistantmoteur = sisinon(nombre(chaine(d.moteur.valeur)) = 2, "serveur", "gguf")
  reglages.assistantmodele = rogner(d.gguf.valeur ou "")
  reglages.assistantlora = rogner(d.lora.valeur ou "")
  reglages.assistantcontexte = LORA_NOMBRE(d.contexte.valeur, 8192)
  reglages.assistantserveur = rogner(d.url.valeur ou "")
  reglages.assistantserveurmodele = rogner(d.nom.valeur ou "")
  locale ancienmlx = (reglages.assistantmlxmodele ou "") + "|" + (reglages.assistantmlxadaptateur ou "")
  reglages.assistantmlxmodele = rogner(d.mlx.valeur ou "")
  reglages.assistantmlxadaptateur = rogner(d.mlxa.valeur ou "")
  si ancienmlx <> reglages.assistantmlxmodele + "|" + reglages.assistantmlxadaptateur
    SERVEUR_ARRETER()              && redémarré avec les nouveaux réglages
  finsi
  ASSIST_MODELE_CHANGE()
  MOTEUR_FERMER(nul)
  etat.libelle = "Assistant : " + sisinon(reglages.assistantmoteur = "serveur", "serveur " + ASSIST_SERVEUR_URL(), ;
                 "modèle " + fichier.nom(reglages.assistantmodele))
retourner

procedure MOTEUR_FERMER(ev)
  globale moteurdlg
  si moteurdlg <> nul
    locale f = moteurdlg.fen
    moteurdlg = nul
    f:fermer()
  finsi
retourner
