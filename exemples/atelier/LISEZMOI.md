Lexis+ &
wdlexis+ - l'atelier du langage Lexis+<br/>
© 2026 Jean‑Marc "jihem"Quéré, sonaliwan.fr<br/>
SIRET 13033319800013<br/>
Distribué sous licence CC BY‑NC‑SA 4.0.<br/>

Les utilisations commerciales ne sont pas couvertes par cette licence.<br/>
Pour obtenir une autorisation d'utilisation commerciale,<br/>
contactez l'auteur : metalab (at) sonaliwan.fr.<br/>

[![](wdlexis+.png)]()

# wdlexis+ écrit en Lexis+

L'atelier wdlexis+ réécrit dans son propre langage.

```
wdlexisrt principal.prg [dossier_du_projet]
```

Sans dossier, l'atelier rouvre le dernier projet (ou, au premier lancement, son
propre dossier).

## Fonctions de l'atelier natif reprises

| Atelier natif | Ici |
| --- | --- |
| Menus Fichier, Édition, Recherche, Exécuter, Git, Conception, Affichage, Aide | mêmes menus, mêmes libellés (`menus.prg`), plus le menu Assistant |
| Barre d'outils, barre d'état, position du curseur | oui |
| Deux fenêtres : outils à gauche (refermable, *Affichage > Projet - Structure - ... : afficher / masquer* ou *fenêtre dédiée*), documents à droite | oui (`ui.fenetre{x=, y=}`) |
| Page Projet (arbre des fichiers) | oui |
| Page Structure en arbre : procédures, fonctions (et leurs locales), globales | oui (`lexis.structure`) ; un clic centre aussi la fenêtre Blueprint sur le nœud quand elle montre ce fichier |
| Page Référence : recherche, paquets par ordre alphabétique, fiche Markdown sous un séparateur horizontal, double-clic pour insérer | oui ; les fiches sont générées en Lexis+ (`reference.prg`) ; dans la fenêtre Blueprint, la palette des entités propose les mêmes fonctions |
| Éditeur à onglets, coloration, complétion, minicarte | contrôle natif `ui.editeur` |
| Pastille de couleur par onglet (rouge code, orange formulaire, jaune état) et son clic | oui : la nature et l'action du clic sont décidées en Lexis+ (`edition.prg`) |
| Fenêtre Blueprint (comme les fenêtres Concepteur) : barre d'outils, fichiers ouverts, palette des entités à masquer, afficher ou détacher dans sa propre fenêtre, graphe éditable, détails, plier / déplier, liens d'appel, icône fichier (double-clic : l'autre fichier en blueprint) | fenêtre native `ui.blueprint` ; ouverture, fermeture, synchronisation (`vb:suivre`) et signaux en Lexis+ |
| Vue projet (Conception, premier élément) : une colonne par fichier, procédures et fonctions dans l'ordre du source, liens d'appel ; clic : appelées / appelants ; double-clic : le code | oui (`vueprojet.prg`) : analyse `lexis.graphe`, dessin `ui.diagramme`, mêmes dispositions et couleurs |
| Problèmes pendant la frappe, soulignés, clic pour aller à la ligne ; collisions de noms et types déclarés (*Affichage > Signaler les collisions de noms*, *Contrôler les types déclarés*) | oui (`lexis.verifier`, options `collisions` et `types`) |
| Infobulles au survol d'un nom : procédure (signature, commentaires, fichier), variable (type, portée), fonction de paquet | oui (`ed:infobulles(vrai, dossier)`) |
| Aller à la définition (F12, Ctrl+clic : procédures, locales, globales, paramètres), usages (Maj+F12, page Usages) | oui (`lexis.definition`, `lexis.usages`, `outils.prg`) |
| Formater le document (Ctrl+Maj+F), conventions du projet (`.lexisformat`) | oui (`lexis.formater`, `lexis.conventions`) |
| Accentuer le document (mots-clés et noms connus écrits avec leurs accents) | oui (`lexis.accentuer`) |
| Noms insensibles à la casse et aux accents (`état` = `ETAT`) : aide, définition, gestionnaires du concepteur | oui (`CLE` dans `reference.prg`) |
| Tests unitaires (Ctrl+T, page Tests, double-clic : test ou échec) | oui (`test.lancer`, `outils.prg`) |
| Profiler le programme (page Profil : procédures et lignes, mémoire) | oui (`lexis.executer{surprofil = …}`) |
| Menu Git : statut, comparaison, annotations, historique, fusion, conflits, validation | oui (`systeme.capturer("git …")`, `outils.prg`) |
| Vérifier les fichiers ouverts | oui |
| Exécuter, console avec saisie, erreur → ligne fautive | oui (`lexis.executer`) |
| Débogueur : F5, F9, F10, F11, Maj+F11, Pause, Arrêter | oui (`surpause`, `x:pas()`…) |
| Variables, Pile d'appels (clic : variables du cadre) ; en pause, tables consultables et modifiables (▸, Remonter, Ajouter, Supprimer ; littéraux `nul`, `{}`, changement de type) | oui (`x:table`, `x:modifiertable`, `x:supprimerentree`, `x:modifier`) |
| Rechercher, Remplacer, F3 / Ctrl+H, Aller à la ligne | oui (`ui.rechercher`, `ed:chercher`…) |
| Police, minicarte, thème sombre / clair, options d'analyse (dont collisions et types) | oui, conservés dans `~/.wdlexis-atelier.json` |
| Session (fichiers ouverts), arguments, fichier principal | oui, dans `.wdlexis/atelier.json` du projet |
| Fichier > Exporter le projet (archive)… / Importer un projet (archive)… : `.zip` ou `.tar.gz`, dossier de tête au nom du projet, sans fichiers cachés ni `distribution/` (réglages de génération gardés) ; l'import refuse d'écraser un projet existant puis ouvre le projet | oui (`projet.prg`, paquet `archive`) ; natif : `ide/projarchive.nim` |
| Générer l'application : pages Projet et Détails (journal coloré au fil de l'eau), étape, jauge et chronomètre, Annuler qui interrompt puis devient Fermer ; icône avec aperçu et cadrage (glisser le cadre, molette ou coin : taille) | boîte en Lexis+ (`ui.onglets`, `ui.journal`, `ui.cadrage`), compilation par l'outil `wdlexisgen --journal` lancé par `systeme.lancer` (`--icone=`, `--cadrage=`) ; mêmes réglages (`.wdlexis/application.ini`) |
| Concepteur de formulaires (menu Conception, double-clic sur un `form_<nom>.prg`) | oui (`concepteur.prg`) ; mêmes fichiers `form_<nom>.prg` que l'atelier natif |
| Éditeur d'états PDF (menu Conception, double-clic sur un `etat_<nom>.prg`) | oui (`etats.prg`) ; mêmes fichiers `etat_<nom>.prg` que l'atelier natif |
| Concepteur de bases DuckDB (Conception › Nouvelle base DuckDB…, Ouvrir base DuckDB…, clic sur un `.duckdb` du projet) : structure, index, clés, données, SQL, schéma, DDL, informations, import / export | oui (`concepteurbase.prg`) : le même fichier que celui embarqué dans wdlexis+ |
| Concepteur RAD (Conception › Concepteur RAD…) : analyse d'une base DuckDB, choix des tables, vues et tables filles avec leurs options (saisir, voir, trouver, éditer) et leurs champs ; génération dans `RAD/` des formulaires, états, menus et code d'accès aux données (`RAD_OUVRE()`) | oui (`concepteurrad.prg`) : le même fichier que celui embarqué dans wdlexis+ |
| Concepteur de formulaires : option `compacte` de la fenêtre (`densité = "compacte"`) | oui (modèle natif partagé) |

## Assistant de programmation (menu Assistant, Ctrl+I)

Une demande en français devient du code Lexis+, calculé par un modèle de langage
**local** (fichier GGUF, sur le processeur, sans réseau). Page **Assistant** en bas :

- **Écrire du code**, **Expliquer la sélection**, **Corriger la sélection** ;
  Ctrl+Entrée dans la demande envoie, *Arrêter* interrompt, la réponse s'affiche au
  fil de l'eau ; *Insérer* (au curseur), *Nouveau fichier* ou *Copier* le code.
- Le modèle reçoit les règles du langage, les fiches de la référence les plus
  proches de la demande (`lexis.documentation`, une dizaine), deux exemples intégrés,
  deux exemples proches tirés du corpus s'il existe et, si *Fichier ouvert* est
  coché, les procédures du fichier ouvert.
- Le code produit passe par `lexis.vérifier` (erreurs, appels inconnus) et par un
  contrôle des fonctions de paquets (`fichier.lirecsv` inventé est signalé) ; les
  problèmes sont renvoyés au modèle, qui corrige (3 essais au plus) ; le code est
  ensuite formaté (`lexis.formater`). La vérification ne garantit pas la logique :
  relire le code.
- **Choisir le modèle…** : un petit modèle « instruct » orienté code, par exemple
  Qwen2.5-Coder 1.5B Instruct en Q4_K_M (environ 1 Go), et éventuellement un
  adaptateur LoRA. Réglages dans `~/.wdlexis-atelier.json` (`assistantmodele`,
  `assistantlora`, `assistantcontexte` : 8 192 tokens par défaut).

**Moteurs** (*Choisir le modèle…*) : modèle GGUF local (paquet `llm`, processeur),
ou **serveur compatible OpenAI** (`/v1/chat/completions`) : `mlx_lm.server` (MLX,
macOS sur puce Apple), `llama-server` (llama.cpp), Ollama (`http://127.0.0.1:11434/v1`,
nom du modèle obligatoire)… La réponse arrive au fil de l'eau (curl écrit le flux
dans un fichier relu dans l'ordre ; sans curl, requête simple par le paquet `http`).
Si un **modèle MLX** est indiqué et que le serveur ne répond pas, l'atelier lance
`mlx_lm.server --model … [--adapter-path …]` à la première demande (le modèle peut
être téléchargé depuis Hugging Face la première fois), et l'arrête à la fermeture
ou par *Assistant > Fermer le serveur MLX*. Les commandes de mlx-lm
(`brew install mlx-lm`) sont cherchées dans `/opt/homebrew/bin`, `/usr/local/bin`,
`~/.local/bin`, puis le PATH du shell de connexion (`assistantmlxdossier` dans les
réglages pour un autre dossier).

**Construire le corpus d'entraînement…** : paires « demande → réponse » au format
JSONL de `entraînement.jsonl` (`{"messages": [système, utilisateur, assistant]}`),
par défaut dans `~/.wdlexis-assistant/corpus.jsonl`, tirées des sources indiquées
(dossiers de projets, fichiers Markdown comme `DOCUMENTATION.md`) :

- procédures et fonctions commentées : la demande vient des commentaires (juste
  avant ou juste après l'en-tête), la réponse est le code ; option : procédures sans
  commentaire (demande tirée du nom, de moindre qualité) ;
- blocs ```` ```lexis ```` des fichiers Markdown, avec leur titre et leur paragraphe ;
- fiches de la référence (rôle → fonction, avec sa signature typée) ;
- seul le code sans erreur de `lexis.vérifier` est retenu ; doublons, blocs de plus
  de 80 lignes ou 3 500 caractères écartés. Essai : Popcorn et l'atelier donnent
  372 procédures commentées en moins de 2 s, la référence 940 fiches.

**Spécialiser le modèle (LoRA)…** : écrit un petit programme (`entraînement.charger`
en mode LoRA, `entraînement.jsonl`, `m:entraîner` avec validation et points de
sauvegarde, `m:enregistrerlora`, puis `gguf.fusionnerlora` si demandé) dans le
dossier temporaire et l'exécute comme un programme (journal dans la Console,
Arrêter l'interrompt) ; à la fin, l'assistant utilise l'adaptateur (ou le modèle
fusionné). Compter de quelques heures à quelques jours sur un processeur pour un
modèle de 0,5 à 1,5 milliard de paramètres ; les exemples plus longs que la
séquence (512 tokens par défaut) sont tronqués.

**Avec MLX** (macOS, mlx-lm installé) : la même fenêtre propose l'entraînement
par `mlx_lm.lora` sur le GPU de la puce Apple, à partir d'un modèle MLX (dossier ou
dépôt Hugging Face, par exemple `mlx-community/Qwen2.5-Coder-1.5B-Instruct-4bit`,
QLoRA automatique sur un modèle 4 bits). Le corpus est coupé en `train.jsonl` /
`valid.jsonl` (une ligne sur 20) ; les options sont écrites dans `mlx-lora.yaml`
(`-c`) : LoRA, AdamW, `mask_prompt` (seules les réponses sont apprises), couches
adaptées, lot, itérations, taux, séquence, rang, gradient checkpointing facultatif.
Résultat au choix :

- adaptateur MLX servi par `mlx_lm.server` : l'assistant passe en mode serveur ;
- modèle GGUF : `mlx_lm.fuse` fusionne, décompresse et exporte en GGUF (les noms
  d'options de la version installée sont lus dans `--help`) ; l'export de mlx-lm
  n'est sûr que pour les familles Llama et Mistral (un avertissement le rappelle).

Le journal (`Iter N: Train loss …`) s'affiche dans la Console ; Arrêter interrompt.
Essais faits ici (Linux) avec de faux `mlx_lm.lora`, `mlx_lm.fuse` et `mlx_lm.server`
reproduisant leurs entrées et sorties : configuration, journal, adaptateur, export
GGUF, démarrage et arrêt du serveur, flux de la réponse ; MLX lui-même n'a pas pu
être essayé.

Limites : la qualité dépend du modèle choisi ; un modèle de 1 à 2 milliards de
paramètres écrit correctement des procédures courtes et des appels de paquets,
pas une application entière. Le contrôle des fonctions inventées ne porte que sur
les fonctions de paquets (`paquet.fonction`), pas sur les méthodes d'objets
(`objet:méthode`). Essais faits ici avec un modèle minuscule (2 couches) créé par
`entraînement.nouveau` : toute la chaîne fonctionne (réponse au fil de l'eau,
vérification, corpus, entraînement LoRA lancé depuis l'atelier, adaptateur appliqué),
mais ses réponses n'ont pas de sens ; aucun vrai modèle n'a pu être essayé.

## Ce qui est en Lexis+ et ce qui est natif

| Partie | Où |
| --- | --- |
| Toute l'interface, les menus, la logique d'atelier | les 17 fichiers `.prg` (environ 13 200 lignes) |
| Éditeur de code | natif : `ui.editeur` (`ide/codeeditor.nim`) |
| Fenêtre Blueprint : modèle code ↔ graphe, canevas, palette des entités (DockPane), détails | natif : `ui.blueprint` (`ide/bpmodel.nim`, `ide/blueprint.nim`, `ide/dockpane.nim`) |
| Pastilles : nature des documents, clic, ouverture et fermeture des vues, Structure et fenêtre Blueprint | `edition.prg`, `projet.prg` |
| Vue projet : analyse du projet | natif : `lexis.graphe` (`ide/lexislint.nim`) |
| Vue projet : fenêtre, colonnes, liens, mise en évidence, ouverture du code | `vueprojet.prg` |
| Cadrage de l'icône (aperçu, cadre) | natif : `ui.cadrage` (`ide/cropview.nim`) ; la boîte est dans `generation.prg` |
| Analyse du langage | natif : `lexis.verifier`, `lexis.structure` (`ide/lexislint.nim`, `ide/lexisanalyse.nim`) |
| Service de langage : définition, usages, infobulles ; formateur | natif : `lexis.definition`, `lexis.usages`, `lexis.infobulle`, `lexis.formater`, `lexis.accentuer`, `ed:infobulles` (`ide/langservice.nim`, `ide/formateur.nim`) |
| Pages Usages, Tests, Profil, Git ; navigation dans les tables en pause | `outils.prg`, `execution.prg` |
| Lanceur de tests, profileur | natif : paquet `test` (`paquets/pkg_test.nim`), `lexis/profiler.nim` |
| Exécution et débogage dans un interpréteur séparé | natif : `lexis.executer` (`paquets/pkg_lexis.nim`) |
| Compilation de l'application | outil `wdlexisgen` (chaîne Zig) |
| Concepteur : canevas, palette, modèle, génération de `form_<nom>.prg` | natif : `ui.concepteur`, `ui.palette` (`ide/designer.nim`, `ide/formmodel.nim`) |
| Concepteur : fenêtre, hiérarchie, inspecteur, procédures, câblage, renommage | `concepteur.prg` |
| Assistant : contexte, vérification, corrections, corpus, lancement de l'entraînement, serveur, MLX | `assistant.prg`, `assistant_corpus.prg`, `assistant_mlx.prg` |
| Assistant : calcul du modèle (GGUF), entraînement LoRA, fusion | natif : paquets `llm`, `entraînement`, `gguf` (`nimllm`) |
| États : canevas, palette, modèle, mise en page, PDF | natif : `ui.etat`, `ui.paletteetat` (`ide/reportdesigner.nim`, `ide/etats.nim`, `ide/pdfwriter.nim`) |
| États : fenêtre, hiérarchie, inspecteur, renommage, aperçu, code d'exemple | `etats.prg` |

## Mesures (Linux, écran virtuel, frappe simulée à ~30 caractères/s)

| Fichier | Analyse + problèmes + structure |
| --- | --- |
| 14 lignes | 1 à 2 ms |
| 2 000 lignes | 54 à 96 ms ; l'affichage rattrape la frappe en moins de 0,3 s |

La frappe reste instantanée : l'éditeur est natif. Pendant une rafale de
frappes, l'atelier n'analyse pas deux fois le même texte.

## Différences connues avec l'atelier natif

- Les fichiers modifiés sont enregistrés avant l'exécution (l'atelier natif
  exécute les documents tels qu'à l'écran, même non enregistrés).
- Les gestionnaires d'événements s'exécutent chacun sur leur fil, dans un ordre
  non garanti : l'atelier relit l'état réel (`ed:curseur()`) au lieu de se fier
  à l'ordre d'arrivée.

### Encore une chose !
Un p'tit geste qui peut - grandement - nous aider... \[La caféïne c'est important pour une équipe de neuro-atypiques : TSA, TDAH, TAG, HPI et/ou THPI (membres de **mensa.fr** et de **triplenine.org**).\]

[![Buy Me a Coffee](buymeacoffe-fre.png)](https://buymeacoffee.com/sonaliwan.fr)
