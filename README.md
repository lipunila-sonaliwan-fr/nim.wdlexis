[![](LICENCES/wdlexis+.png)]()

# wdlexis+ - l'atelier du langage Lexis+

**Lexis+ - Développez naturellement vos applications métier**

Tous droits réservés 2026 - Jean-Marc QUÉRÉ, sonaliwan.fr<br/>
SIRET 13033319800013 - contact : metalab (at) sonaliwan.fr<br/>

wdlexis+ est le langage du serveur wdGestion V : instructions en français, procédures,
tables et métatables, base de données DuckDB manipulée en SQL ou enregistrement
par enregistrement à la manière de dBase. On y trouve :

- un **interpréteur Lexis+ écrit en Nim** (dossier `lexis/`), intégré à l'atelier
  et disponible en runtime autonome ;
- un **atelier** (`wdlexis.nim`) : éditeur avec coloration, complétion et analyse en
  continu, exécution directe ou **pas à pas** (points d'arrêt, variables, pile
  d'appels, zone de base de données courante), console avec saisie, et un
  **concepteur de formulaires** (menu *Conception*) qui dessine les fenêtres à la
  souris et génère le code Lexis+, et un **éditeur d'états** : des zones (en-tête,
  pied, zones nommées) dessinées au millimètre, remplies par le programme avec le
  paquet `rapport` pour produire des PDF de plusieurs pages ;
- des **paquets** écrits en Nim, aux noms français : entrées / sorties, système,
  fichiers, binaire, CSV, JSON, réseau (TCP/UDP, HTTP/HTTPS, FTP, SSH/SFTP),
  SQLite, **Firebird**, tâches, fils d'exécution, **l'interface graphique wdgui** et
  des **pages web** (HTML / JavaScript) dans une fenêtre native avec `webview` ;
- des paquets d'**intelligence artificielle** construits sur la bibliothèque
  **nimllm** (100 % Nim, intégrée) : modèles de langage GGUF (Llama 3, Mistral,
  Qwen) avec dialogue, pièces jointes, réponses JSON / image / audio (`llm`),
  fichiers GGUF et quantification (`gguf`), images et SVG (`dessin`), synthèse
  vocale (`audio`), tenseurs à gradients (`tenseur`) et création ou
  spécialisation de modèles (`entrainement`).

Les programmes du serveur wdGestion V s'exécutent tels quels (sauf les
instructions propres aux pages web : `envoyer`, `rediriger`, `statut`, `entete`,
`deconnecter`). La documentation complète est dans `DOCUMENTATION.md`.

**IMPORTANT**\
Pour pouvoir exécuter les applications :
Décompressez au préalable les archives 7-Zip nommées **linOS.7z** (→ crée un dossier `linOS`), **macOS.7z** (→ crée un dossier `macOS`), **winOS.7z** (→ crée un dossier `winOS`).

## Un premier programme

```
&& principal.prg
? "Bonjour !"
pour i = 1 a 3
  ? i, CARRE(i)
suivant

fonction CARRE(n)
retourner n * n
```

## Arborescence

```
wdlexis/
  wdlexis.nim            atelier (fenêtre principale) -> exécutable wdlexis+
  wdlexisrt.nim          runtime autonome
  wdlexis.nimble         tâches de compilation et de test
  config.nims            options de compilation (chemin de wdgui)
  lexis/                 interpréteur Lexis+
    core.nim             valeurs, tables, arbre syntaxique, état
    lexer.nim            analyse lexicale
    parser.nim           analyse syntaxique et résolution des variables locales
    interp.nim           évaluation, métatables, zones, tâches, débogueur
    fonctions.nim        fonctions intégrées (majuscule, requete, json, hachermdp...)
    zones.nim            base DuckDB et zones de travail (utiliser, parcourir...)
    duck.nim             liaison DuckDB chargée à l'exécution
    crypto.nim           SHA-256 et PBKDF2 (mots de passe)
    api.nim              API pour écrire des paquets en Nim
  nimllm/, nimllm.nim    bibliothèque LLM (inférence GGUF, dialogue, entraînement)
  paquets/               paquets fournis (tous.nim les enregistre tous)
    pkg_firebird.nim     client Firebird (bibliothèque fbclient chargée à l'exécution)
    pkg_lucene.nim       recherche plein texte Lucene++ (bibliothèque wdlexis_lucene)
    pkg_archive.nim      archives zip, tar, tar.gz, gzip (Nim pur ; compression.nim)
    pkg_mqtt.nim         MQTT 3.1.1 : client et serveur intégré (Nim pur)
    pkg_document.nim     texte des documents (pdftexte.nim : PDF en Nim pur), passages,
                         mots-clés, carte des concepts, extraits
    pkg_wdreka.nim       solveur de contraintes CP-SAT de wdreka, langage NCP (cpsat/, Nim pur)
    pkg_usb.nim          accès direct aux périphériques USB (libusb-1.0 chargée à la demande)
    pkg_trame.nim        images 8 / 16 bits : lignes de capteur, retouches, PNG, JPEG, TIFF, PDF
    pkg_webview.nim      pages HTML / JavaScript dans une fenêtre native (bibliothèque webview
                         chargée à l'exécution), pont JavaScript <-> Lexis+
    pkg_llm.nim ...      llm, gguf, dessin, audio, tenseur, entrainement
                         (llm_commun.nim, llm_objets.nim : objets partagés)
  ide/                   éditeur, coloration, analyse, session de débogage
  exemples/              programmes d'exemple (un dossier par projet)
    llm/                 20 exemples d'IA (01_bonjour ... 20_reprise_entrainement)
    firebird/            base Firebird
    lucene/              bibliothèque de livres : recherche plein texte pendant la frappe
    archives/            archiveur zip / tar.gz / gzip
    mqtt/                maison connectée : capteurs, lampes, thermostat (serveur intégré)
    webview/             pages web : bonjour, Lexis+ -> JS, JS -> Lexis+, application
    formulaire/          fiche client dessinée avec le concepteur de formulaires
    etats/               facture PDF de deux pages (éditeur d'états, paquet rapport)
    duckdbstudio/        atelier DuckDB : SQL, profil, recommandations, schéma, pipelines,
                         planification, BI, assistant IA, extensions
  tests/                 tests du langage (sans interface graphique) ;
                         tests/firebird : liaison Firebird testée avec un client simulé ;
                         tests/webview : pont webview testé avec une bibliothèque simulée
  linOS/, macOS/, winOS/ bibliothèques webview (webview.so, .dylib, .dll)
  wdlexisapp.nim         runtime des applications générées (projet embarqué)
  wdlexisgen.nim         génération d'applications en ligne de commande
  ide/toolchain.nim      chaîne de génération : projet -> C -> Zig -> distribution
  ide/generer.nim        boîte « Générer l'application » (menu Exécuter)
  ide/designer.nim, ide/formmodel.nim
                         concepteur de formulaires (menu Conception) : canevas,
                         palette, repères, hiérarchie, inspecteur ; modèle et
                         génération de form_<nom>.prg
  ide/reportdesigner.nim éditeur d'états (menu Conception)
  ide/etats.nim          états : modèle, mise en page, pagination (sans interface)
  ide/pdfwriter.nim, ide/pdfmetrics.nim, ide/zflate.nim
                         écriture PDF en Nim pur : polices standard, images PNG / JPEG,
                         compression zlib
  paquets/pkg_rapport.nim  paquet rapport (rapport.debut, r.ajoute, r.entete, r.pied, r.fin)
  ide/shellview.nim, ide/cropview.nim, ide/imagetools.nim, ide/archives.nim
                         journal coloré, cadrage d'icône, images (stb), zip / tar.gz
  ide/projarchive.nim    Fichier > Exporter / Importer un projet (archive)
  rtc/                   runtime Lexis+ pré-transpilé en C, pour chaque cible
                         (généré par « nimble rtc »)
  zig/                   Zig embarqué : <système>-<arch>/zig[.exe] pour chaque hôte,
                         lib/ commune à tous les hôtes
  gen/                   wdlexisgen de chaque hôte (outils/wdlexisgen_hotes.sh)
  outils/                rtc.nim (génère rtc/), compat/ (macOS), elaguer_zig.sh,
                         preparer_zig.sh / .ps1 (installe Zig pour un hôte),
                         wdlexisgen_hotes.sh (gen/), distribution.sh (archive wdlexis+ + Zig)
```

## Générer une application (Linux, macOS, Windows)

*Exécuter > Générer l'application…* produit, depuis n'importe quel système, des
exécutables pour **Linux x64 / arm64, macOS x64 / Apple Silicon et Windows x64 /
arm64** : type console, graphique (avec icône), service ou bibliothèque,
distribution en dossier ou en archive, bibliothèques et polices intégrées. Le
projet est transpilé en C puis compilé par **Zig 0.17.0**, embarqué dans
wdlexis+ ; aucune autre installation n'est nécessaire. Détails : section 8.1 de
`DOCUMENTATION.md`.

| Dossier | Contenu |
| --- | --- |
| `zig/linux-x64`, `zig/linux-arm64` | Zig pour un hôte Linux x64 / arm64 |
| `zig/macos-arm64` (`zig/macos-x64`) | Zig pour un hôte macOS Apple Silicon (Intel) ; le Zig x64 sert aussi, émulé par Rosetta |
| `zig/windows-x64` (`zig/windows-arm64`) | Zig pour un hôte Windows x64 (arm64) ; le Zig x64 sert aussi, émulé, sous Windows arm64 |
| `zig/lib` | bibliothèque de Zig, une seule pour tous les hôtes |
| `gen/<système>-<arch>/` | `wdlexisgen` de chaque hôte, embarqué dans les applications générées avec la chaîne |
| `rtc/` | runtime Lexis+ en C (6 cibles x 2 variantes : sans / avec interface) |

`outils/preparer_zig.sh` installe Zig pour un hôte absent de la distribution
(macOS Intel, Windows arm64) depuis ziglang.org, dans `zig/<système>-<arch>/`,
avec contrôle de l'empreinte SHA-256 (`outils/preparer_zig.ps1` sous Windows).
Les anciens dossiers `linZG/`, `macZG/`, `winZG/` ne sont plus utilisés : ils
peuvent être supprimés.

## Compilation

**IMPORTANT**\
Pour pouvoir générer des applications, le dossier `zig/` doit être au même niveau
que les dossiers `linOS`, `macOS` et `winOS` : décompressez l'archive **zig.zip**
(`zig/lib` et un `zig/<système>-<arch>/` par hôte), ou installez Zig pour votre
poste avec `outils/preparer_zig.sh` (`outils/preparer_zig.ps1` sous Windows).

Toutes les versions de wdLexis+ (Linux, macOS et Windows) peuvent générer des exécutables pour toutes ces plates-formes (et pas seulement celle où wdLexis+ est utilisée).

```
cd apps/wdlexis
nimble atelier            # ou : nim c -d:release -o:wdlexis+ wdlexis.nim
nimble runtime            # ou : nim c -d:release wdlexisrt.nim
nimble test               # tests du langage, sans interface graphique
nimble testwebview        # pont webview, avec une bibliothèque simulée (gcc)
nimble rtc                # régénère rtc/ (runtime C des applications) après
                          # une modification de l'interpréteur ou des paquets
nimble generateur         # outil en ligne de commande wdlexisgen
nimble icones             # régénère les icônes après avoir changé src/ressources/wdlexis.png
nimble raccourci          # Linux : ajoute wdlexis+ (avec son icône) au menu des applications
./wdlexis+ exemples/gestion
./wdlexisrt exemples/gestion/principal.prg
```

Le nom de l'exécutable de l'atelier est `wdlexis+` ; le source s'appelle
`wdlexis.nim` car le signe "+" est interdit dans un nom de module Nim.

Options utilisées : `--threads:on --mm:atomicArc -d:useMalloc -d:sdlttf -d:ssl`.

### Icônes

L'icône vient de `src/ressources/wdlexis.png` (carrée, 1024 px). Ce que voit chaque système :

| Système | Icône du fichier | Icône des fenêtres |
| --- | --- | --- |
| Windows | liée à l'exécutable par `src/config.nims` (ressources `src/ressources/windows/<exe>-<amd64\|arm64>.o`, avec les informations de version) : Explorateur, raccourcis | barre de titre, barre des tâches |
| macOS | posée sur le fichier par `nimble atelier` / `runtime` / `generateur` (Finder) | Dock |
| Linux | menu des applications après `nimble raccourci` | barre des tâches, sélecteur de fenêtres |

Les ressources Windows sont des objets COFF écrits par `outils/icones.nim` (sans
`windres`) : elles sont prises en compte aussi avec un simple `nim c`, avec MinGW,
Zig, clang ou MSVC, et en compilation croisée. L'icône des fenêtres est incorporée à
`wdlexis+` et `wdlexisrt` ; un programme Lexis+ peut choisir la sienne avec
`interface.icone(chemin)`.

Bibliothèques chargées à l'exécution, seulement si le programme s'en sert :

| Bibliothèque | Pour | Où la placer |
| --- | --- | --- |
| DuckDB (`libduckdb.dylib`, `.so`, `duckdb.dll`) | `sql`, `utiliser`, `requete`... | dossier `macOS/` (`linOS/`, `winOS/`) à côté de l'exécutable ou du programme, ou chemin dans `WDLEXIS_DUCKDB` |
| SDL3, SDL3_ttf | wdgui | comme pour wdgui |
| OpenSSL | HTTPS, TLS | bibliothèque du système ; Windows : `libssl-1_1-x64.dll` et `libcrypto-1_1-x64.dll` dans `winOS/` ou à côté de l'exécutable |
| SQLite 3 | paquet `sqlite` | bibliothèque du système |
| Client Firebird (`libfbclient.so`, `.dylib`, `fbclient.dll`) | paquet `firebird` | client Firebird installé, dossier `linOS/` (`macOS/`, `winOS/`) à côté de l'exécutable ou du programme, ou chemin dans `WDLEXIS_FIREBIRD` |
| webview (`webview.so`, `webview.dylib`, `webview.dll`) | paquet `webview` | dossier `linOS/` (`macOS/`, `winOS/`) à côté de l'exécutable ou du programme (fournies), ou chemin dans `WDLEXIS_WEBVIEW` ; moteur web du système : WebView2 (Windows 10/11), WKWebView (macOS), WebKitGTK 4.1 (Linux : `libwebkit2gtk-4.1-0`) |

Polices fournies (Poppins, Lora, JuliaMono, DejaVu Sans Mono, Go Noto) : dossier `ttf/`, ou
archive **ttf.7z** à sa place (LZMA ou LZMA2, sans chiffrement), décompressée au premier
lancement dans le cache de l'utilisateur (`~/.cache/wdlexis`, `~/Library/Caches/wdlexis`,
`%LOCALAPPDATA%\wdlexis\cache`). Le dossier `ttf/` est préféré s'il est présent.

Les paquets `archive`, `mqtt`, `document`, `wdreka` et `trame` sont écrits en Nim pur, sans
bibliothèque externe (TLS de `mqtt` : OpenSSL, comme HTTPS).

Les paquets d'IA (`llm`, `gguf`, `dessin`, `audio`, `tenseur`, `entrainement`)
n'utilisent aucune bibliothèque externe ; il suffit d'un modèle au format GGUF
(par exemple Llama-3.2-1B-Instruct-Q4_K_M.gguf, ou celui que crée
`exemples/llm/17_creer_modele`). Pour une compilation destinée à la seule
machine locale, `--passC:-march=native` accélère encore les calculs.

SSH et SFTP utilisent le client OpenSSH installé.

Sans DuckDB, l'atelier et le runtime démarrent normalement ; seules les
instructions de base de données signalent l'absence de la bibliothèque.

### Polices livrées

| Fichier | Famille | Licence |
| --- | --- | --- |
| GoNotoEuropeAmericas.ttf | Go Noto Europe Americas (interface) | SIL Open Font License 1.1 (OFL.txt) |
| JuliaMono-Regular.ttf | JuliaMono (code) | SIL Open Font License 1.1 (OFL.txt) |
| DejaVuSansMono.ttf | DejaVu Sans Mono | licence DejaVu (libre) |
| Poppins-Regular.ttf, Poppins-Italic.ttf, Poppins-Bold.ttf, Poppins-BoldItalic.ttf | Poppins, Indian Type Foundry | SIL Open Font License 1.1 (OFL.txt) |
| Poppins-Light.ttf | Poppins Light | SIL Open Font License 1.1 (OFL.txt) |
| Poppins-Medium.ttf | Poppins Medium | SIL Open Font License 1.1 (OFL.txt) |
| Lora-Regular.ttf, Lora-Italic.ttf, Lora-Bold.ttf, Lora-BoldItalic.ttf | Lora, Cyreal | SIL Open Font License 1.1 (OFL.txt) |

Poppins et Lora sont les polices des documents, présentations et storyboards de
Kaléido, ainsi que de Popcorn (style standard en Poppins Light 12) : elles sont
utilisées à l'écran (moteur vectoriel) et incorporées dans les PDF produits (paquet
`publication`), ce qui garantit le même rendu partout.

#### Ajouter des polices

Toute police déposée dans ce dossier (ou dans le dossier `ttf` d'un programme) est
reconnue au démarrage suivant : la famille et le style sont lus dans le fichier lui-même
(table `name`), et non déduits de son nom. `publication.polices()` renvoie la liste des
familles disponibles, avec leurs styles, la présence de vraies variantes grasse et
italique, la chasse fixe et les empattements ; le nom renvoyé (`nom`) se donne tel quel
aux textes SVG, à `publication.mesurer` et aux PDF (« Poppins Light »).

- **Contours TrueType seulement** (`.ttf`, ou `.otf` à table `glyf`) : les polices
  PostScript/CFF (`.otf` le plus souvent) sont ignorées, car le PDF ne saurait pas les
  incorporer.
- **Fichiers statiques de préférence** : d'une police variable, seule l'instance par
  défaut est utilisée (les autres graisses seraient simulées).
- **Variantes** : une graisse ou un italique absent est pris dans la famille
  typographique (Poppins Light + gras → Poppins Bold ; Poppins Light + italique →
  Poppins Italic), sinon simulé.
- Penser à joindre la licence de chaque police ajoutée.

#### Ligatures et crénage

- **À l'écran** : SDL3_ttf (avec HarfBuzz) applique les ligatures standard et le crénage
  des polices qui en comportent.
- **Dans le PDF** : les ligatures standard (`liga` : fi, fl, ffi…) sont appliquées ; le
  texte copié depuis le PDF reste intact (« officiel »). Les ligatures contextuelles
  (`calt`) et facultatives (`dlig`) ne le sont pas, ni le crénage : la largeur de chaque
  ligne ou mot est ajustée sur celle de l'écran.
- Parmi les polices livrées, Lora (fi, fl) et Go Noto ont des ligatures latines ;
  Poppins n'a ni ligatures latines ni crénage.

#### Ajouts recommandés (facultatifs, libres)

| Fichiers | Famille | Licence | Intérêt |
| --- | --- | --- | --- |
| Poppins-LightItalic.ttf, Poppins-MediumItalic.ttf | Poppins Light, Poppins Medium | SIL OFL 1.1 | vrais italiques des graisses Light et Medium (sinon Poppins Italic, plus épais) |
| Carlito-Regular.ttf, Carlito-Italic.ttf, Carlito-Bold.ttf, Carlito-BoldItalic.ttf | Carlito, tyPoland (Łukasz Dziedzic) | SIL OFL 1.1 | mêmes chasses que Calibri : mise en page des documents Word conservée ; ligatures, crénage, hinting |
| FiraSans-Regular.ttf, -Italic, -Bold, -BoldItalic, -Light, -LightItalic, -Medium | Fira Sans, Mozilla / Carrois | SIL OFL 1.1 | sans empattements très lisible à l'écran, graisses Light et Medium ; ligatures, crénage |
| SourceSerif4-Regular.ttf, -It, -Bold, -BoldIt (TTF statiques de la version 4.005) | Source Serif 4, Adobe | SIL OFL 1.1 | serif de texte robuste aux petites tailles (non essayée dans Popcorn) |

Équivalents de mêmes chasses reconnus par Popcorn lorsqu'ils sont présents : Calibri →
Carlito, Cambria → Caladea, Times New Roman → Liberation Serif ou Tinos, Arial et
Helvetica → Liberation Sans ou Arimo, Courier New → Liberation Mono ou Cousine.

### Encore une chose !
Un p'tit geste qui peut - grandement - nous aider... \[La caféïne c'est important pour une équipe de neuro-atypiques : TSA, TDAH, TAG, HPI et/ou THPI (membres de **mensa.fr** et de **triplenine.org**).\]

[![Buy Me a Coffee](LICENCES/buymeacoffe-fre.png)](https://buymeacoffee.com/sonaliwan.fr)
