&& CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
&& Diaporama : les photos d'un dossier, l'une après l'autre, en boucle.
&&
&&   Diaporama [dossier | photo]
&&
&& Le dossier se choisit par « Ouvrir… » (touche O) en désignant l'une de ses photos :
&& le diaporama commence par elle. On peut aussi déposer un dossier ou une photo sur la
&& fenêtre, ou les passer en paramètre.
&& En bas, la pellicule montre les 4 photos précédentes et les 4 suivantes ; la photo
&& affichée est au centre, encadrée. Le défilement est bouclé : après la dernière photo
&& vient la première.
&&
&& Touches :
&&   →  ↓  Page suiv.       photo suivante
&&   ←  ↑  Page préc.       photo précédente
&&   Espace  P              arrêter le défilement automatique / le reprendre
&&   +  -                   défilement plus lent / plus rapide (1 à 60 s)
&&   Début  Fin             première / dernière photo
&&   F  F11                 plein écran (Échap : en sortir)
&&   O                      ouvrir un autre dossier
&& Un clic sur une vignette de la pellicule affiche cette photo.

ui = paquet("interface")

EXTENSIONS = {"jpg", "jpeg", "png", "bmp"}   && formats lus par l'interface
VOISINS = 4                                  && vignettes de chaque côté
COUL_FOND = "#101216"
COUL_CADRE = "#1C2028"
COUL_COURANTE = "#F2B33D"
COUL_BOUTON = "#2C313B"
COUL_SURVOL = "#3D4452"

&& codes des touches (SDL)
T_DROITE = 1073741903
T_GAUCHE = 1073741904
T_BAS = 1073741905
T_HAUT = 1073741906
T_DEBUT = 1073741898
T_FIN = 1073741901
T_PAGEPREC = 1073741899
T_PAGESUIV = 1073741902
T_F11 = 1073741892
T_ECHAP = 27
T_ESPACE = 32
T_KP_PLUS = 1073741911
T_KP_MOINS = 1073741910

photos = {}            && chemins complets, triés par nom
dossier = ""
pos = 0                && photo affichée (0 : aucune)
lecture = vrai         && défilement automatique
delai = 4              && secondes entre deux photos
minut = nul
cellules = {}          && cellules de la pellicule, dans l'ordre affiché
plein = faux

&&
&& Fenêtre
&&
fen = ui.fenetre{titre = "Diaporama", largeur = 1100, hauteur = 760, sombre = vrai}
fen.marge = 0
fen.espacement = 0
fen.surtouchebas = @TOUCHE
fen.surdepot = @DEPOT
fen.surfermeture = @FERMETURE

barre = fen:ajouter(ui.rangee())
barre.marge = 6
barre.espacement = 6
bouv = BOUTON("Ouvrir…", "Choisir le dossier en désignant l'une de ses photos (O)", @OUVRIR)
bprec = BOUTON("‹ Précédente", "Photo précédente (←)", @PRECEDENTE)
blect = BOUTON("Pause", "Arrêter ou reprendre le défilement (Espace)", @BASCULER)
blect.largeurfixe = 16 + 8 * longueur("Lecture")   && place pour les deux libellés
bsuiv = BOUTON("Suivante ›", "Photo suivante (→)", @SUIVANTE)
bmoins = BOUTON("−", "Défilement plus rapide (-)", @PLUS_VITE)
bplus = BOUTON("+", "Défilement plus lent (+)", @PLUS_LENT)
bplein = BOUTON("Plein écran", "Plein écran (F ou F11 ; Échap pour en sortir)", @PLEIN_ECRAN)
info = barre:ajouter(ui.etiquette("", "droite"))
info.poids = 1

accueil = fen:ajouter(ui.etiquette("Ouvrez un dossier de photos : « Ouvrir… » ou la touche O, ou déposez-le sur la fenêtre", "centre"))
accueil.poids = 1

vue = fen:ajouter(ui.image(""))
vue.visible = faux
vue.poids = 1
vue.hauteurfixe = 1        && taille préférée minimale : la photo prend la place restante,
vue.etirer = vrai          && pas sa taille réelle (qui pousserait la pellicule hors de la fenêtre)
vue.fond = "#000000"
vue.surclic = @SUIVANTE

pellicule = fen:ajouter(ui.rangee())
pellicule.visible = faux
pellicule.hauteurfixe = 116
pellicule.fond = COUL_FOND
pellicule.marge = 8
pellicule.espacement = 0
locale g = pellicule:ajouter(ui.etiquette(""))       && marges élastiques : bande centrée
g.poids = 1
bande = pellicule:ajouter(ui.rangee())                && les cellules, seules dans leur rangée
bande.marge = 0
bande.espacement = 8
bande.fond = COUL_FOND
locale d = pellicule:ajouter(ui.etiquette(""))
d.poids = 1
pour k = 1 a 2 * VOISINS + 1
  locale c = bande:ajouter(ui.colonne())
  c.marge = 3
  c.fond = COUL_CADRE
  c.largeurfixe = 112
  locale v = c:ajouter(ui.image(""))
  v.poids = 1
  v.hauteurfixe = 1
  v.nom = "vignette" + chaine(k)
  v.surclic = @VIGNETTE
  insérer(cellules, {cadre = c, img = v})
suivant

ETAT()

&& dossier ou photo en paramètre ; sinon, choix du dossier dès l'ouverture
depart = nul
pour chaque k, a dans systeme.args
  si k > 0 et type(a) = "chaine" et fichier.existe(a)
    depart = fichier.absolu(a)
  finsi
suivant
si depart <> nul
  CHARGER(depart)
sinon
  ui.minuterie(150, @OUVRIR, faux)
finsi
ui.executer()

&&
&& Construction
&&
&& Les boutons de la barre sont des étiquettes cliquables : elles ne prennent pas le
&& focus, si bien qu'Espace et Entrée restent aux commandes du diaporama (un vrai bouton
&& qui a le focus serait « cliqué » par Espace).
fonction BOUTON(libelle, bulle, action)
  locale b = barre:ajouter(ui.etiquette(libelle, "centre"))
  b.infobulle = bulle
  b.surclic = action
  b.fond = COUL_BOUTON
  b.rayon = 5
  b.largeurfixe = 16 + 8 * longueur(libelle)
  b.hauteurfixe = 26
  b.surentree = @SURVOL
  b.sursortie = @FIN_SURVOL
retourner b

procedure SURVOL(ev)
  ev.id.fond = COUL_SURVOL
retourner

procedure FIN_SURVOL(ev)
  ev.id.fond = COUL_BOUTON
retourner

&&
&& Chargement d'un dossier
&&
fonction EST_PHOTO(nom)
  locale ext = minuscule(fichier.extension(nom))
  si commencepar(ext, ".")
    ext = souschaine(ext, 2)
  finsi
  pour chaque e dans EXTENSIONS
    si ext = e
      retourner vrai
    finsi
  suivant
retourner faux

fonction AVANT(a, b)
retourner minuscule(fichier.nom(a)) < minuscule(fichier.nom(b))

&& chemin : un dossier, ou une photo (le diaporama commence par elle)
procedure CHARGER(chemin)
  globale photos, dossier, pos
  locale premiere = ""
  locale d = chemin
  si fichier.estfichier(chemin)
    d = fichier.dossier(chemin)
    premiere = chemin
  finsi
  locale liste = {}
  pour chaque nom dans fichier.liste(d)
    si non finitpar(nom, "/") et non commencepar(nom, ".") et EST_PHOTO(nom)
      insérer(liste, fichier.joindre(d, nom))
    finsi
  suivant
  si taille(liste) = 0
    ui.alerte("Aucune photo (JPEG, PNG ou BMP) dans le dossier :" + car(10) + d, "information", "Diaporama")
    retourner
  finsi
  trier(liste, @AVANT)
  photos = liste
  dossier = d
  pos = 1
  pour i = 1 a taille(photos)
    si photos[i] = premiere
      pos = i
    finsi
  suivant
  fen.titre = "Diaporama — " + fichier.nom(d)
  accueil.visible = faux
  vue.visible = vrai
  pellicule.visible = vrai
  REMPLIR()
  RELANCER()
retourner

&&
&& Affichage
&&
&& indice bouclé : 1..n
fonction BOUCLE(i)
  locale n : entier = taille(photos)
retourner mod(i - 1, n) + 1

&& toute la pellicule (chargement, saut)
procedure REMPLIR
  vue.valeur = photos[pos]
  pour k = 1 a taille(cellules)
    cellules[k].img.valeur = photos[BOUCLE(pos + k - VOISINS - 1)]
  suivant
  CADRES()
  ETAT()
retourner

&& la photo courante est encadrée au centre de la pellicule ; avec moins de 9 photos,
&& seules les vignettes distinctes sont montrées (avant : n_avant, après : n_apres)
procedure CADRES
  locale n : entier = taille(photos)
  locale n_avant : entier = min(VOISINS, entier((n - 1) / 2))
  locale n_apres : entier = min(VOISINS, n - 1 - n_avant)
  pour k = 1 a taille(cellules)
    locale ecart = k - VOISINS - 1
    cellules[k].cadre.fond = sisinon(ecart = 0, COUL_COURANTE, COUL_CADRE)
    cellules[k].cadre.visible = ecart >= -n_avant et ecart <= n_apres
  suivant
retourner

&& avance de pas photos (pas = 1 ou -1)
&& Les cellules tournent : celle qui sort d'un côté passe de l'autre et seule elle
&& reçoit une nouvelle image ; les autres gardent la leur, déjà décodée.
procedure AVANCER(pas)
  globale pos
  si taille(photos) = 0
    retourner
  finsi
  pos = BOUCLE(pos + pas)
  vue.valeur = photos[pos]
  si pas > 0
    locale c = retirer(cellules, 1)
    bande:ajouter(c.cadre)                     && passe en dernière position
    insérer(cellules, c)
    c.img.valeur = photos[BOUCLE(pos + VOISINS)]
  sinon
    locale d = retirer(cellules)
    insérer(cellules, d, 1)
    pour k = 2 a taille(cellules)             && les autres repassent derrière elle
      bande:ajouter(cellules[k].cadre)
    suivant
    d.img.valeur = photos[BOUCLE(pos - VOISINS)]
  finsi
  CADRES()
  ETAT()
retourner

procedure ALLER(i)
  globale pos
  si taille(photos) = 0
    retourner
  finsi
  pos = BOUCLE(i)
  REMPLIR()
retourner

procedure ETAT
  locale t = ""
  si taille(photos) = 0
    t = "Ouvrez un dossier de photos (O)"
  sinon
    t = fichier.nom(photos[pos]) + "    " + chaine(pos) + " / " + chaine(taille(photos)) + "    "
    si taille(photos) > 1
      t = t + sisinon(lecture, "▶ lecture, " + chaine(delai) + " s", "⏸ pause")
    finsi
  finsi
  info.valeur = t
  blect.libelle = sisinon(lecture, "Pause", "Lecture")
retourner

&&
&& Défilement automatique
&&
procedure RELANCER
  globale minut
  si minut <> nul
    minut:arreter()
    minut = nul
  finsi
  si lecture et taille(photos) > 1
    minut = ui.minuterie(delai * 1000, @TOP)
  finsi
retourner

procedure TOP(ev)
  AVANCER(1)
retourner

&&
&& Commandes
&&
procedure SUIVANTE(ev)
  AVANCER(1)
  RELANCER()                 && la photo choisie reste affichée tout le délai
retourner

procedure PRECEDENTE(ev)
  AVANCER(-1)
  RELANCER()
retourner

procedure BASCULER(ev)
  globale lecture
  lecture = non lecture
  RELANCER()
  ETAT()
retourner

procedure PLUS_LENT(ev)
  globale delai
  delai = min(60, delai + sisinon(delai < 10, 1, 5))
  RELANCER()
  ETAT()
retourner

procedure PLUS_VITE(ev)
  globale delai
  delai = max(1, delai - sisinon(delai <= 10, 1, 5))
  RELANCER()
  ETAT()
retourner

procedure PLEIN_ECRAN(ev)
  globale plein
  plein = non plein
  fen:pleinecran(plein)
  barre.visible = non plein
retourner

procedure OUVRIR(ev)
  locale depuis = sisinon(dossier <> "", dossier, fichier.dossierperso())
  locale p = ui.ouvrirfichier{titre = "Choisissez une photo du dossier à montrer", dossier = depuis,
                              filtre = "Photos|*.jpg;*.jpeg;*.png;*.bmp;*.JPG;*.JPEG;*.PNG;*.BMP" + car(10) + "Tous les fichiers|*"}
  fen:premierplan()           && le clavier revient au diaporama
  si p <> nul
    CHARGER(p)
  finsi
retourner

procedure VIGNETTE(ev)
  pour k = 1 a taille(cellules)
    si cellules[k].img.nom = ev.id.nom
      locale ecart = k - VOISINS - 1
      si ecart = 1 ou ecart = -1
        AVANCER(ecart)
      sinonsi ecart <> 0
        ALLER(pos + ecart)
      finsi
      RELANCER()
      retourner
    finsi
  suivant
retourner

procedure DEPOT(ev)
  si ev.texte <> nul et fichier.existe(ev.texte)
    CHARGER(ev.texte)
  finsi
retourner

procedure FERMETURE(ev)
  si minut <> nul
    minut:arreter()
  finsi
retourner

procedure TOUCHE(ev)
  locale t = ev.touche
  si t = nul
    retourner
  finsi
  faire cas
  cas t = T_DROITE ou t = T_BAS ou t = T_PAGESUIV
    SUIVANTE(ev)
  cas t = T_GAUCHE ou t = T_HAUT ou t = T_PAGEPREC
    PRECEDENTE(ev)
  cas t = T_ESPACE ou t = 112 ou t = 80          && Espace, p, P
    BASCULER(ev)
  cas t = 43 ou t = 61 ou t = T_KP_PLUS           && +, = (même touche que + sans Maj)
    PLUS_LENT(ev)
  cas t = 45 ou t = T_KP_MOINS                    && -
    PLUS_VITE(ev)
  cas t = T_DEBUT
    ALLER(1)
    RELANCER()
  cas t = T_FIN
    ALLER(taille(photos))
    RELANCER()
  cas t = T_F11 ou t = 102 ou t = 70              && F11, f, F
    PLEIN_ECRAN(ev)
  cas t = T_ECHAP
    si plein
      PLEIN_ECRAN(ev)
    finsi
  cas t = 111 ou t = 79                           && o, O
    OUVRIR(ev)
  fincas
retourner
