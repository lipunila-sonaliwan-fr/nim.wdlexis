Lexis+ &
wdlexis+ - l'atelier du langage Lexis+<br/>
© 2026 Jean‑Marc "jihem"Quéré, sonaliwan.fr<br/>
SIRET 13033319800013<br/>
Distribué sous licence CC BY‑NC‑SA 4.0.<br/>

Les utilisations commerciales ne sont pas couvertes par cette licence.<br/>
Pour obtenir une autorisation d'utilisation commerciale,<br/>
contactez l'auteur : metalab (at) sonaliwan.fr.<br/>

[![](LICENCES/wdlexis.png)]()

# Lexis+ et l'atelier wdlexis+

**Lexis+ - Développez naturellement vos applications métier**

Ce document décrit le langage Lexis+ tel qu'il s'utilise sur le poste de travail
avec l'atelier **wdlexis+** et le runtime **wdlexisrt** : le langage, la base de
données, l'interface graphique, le multitâche, l'atelier, puis la référence
complète des fonctions intégrées et des paquets. Les exemples de ce document ont
été exécutés tels qu'ils sont écrits (sauf ceux qui ouvrent des fenêtres ou qui
demandent un serveur Firebird ou un modèle de langage).

---

## 1. Premier programme, pas à pas

1. Lancez l'atelier : `./wdlexis+`.
2. Menu *Fichier > Nouveau projet…*, acceptez le dossier proposé (`projet_lexis`).
   L'atelier crée `principal.prg`, le point d'entrée du projet, avec un petit
   exemple de fenêtre.
3. Remplacez son contenu par :

```lexis
&& Mon premier programme
locale nom = "Ada"
? "Bonjour", nom
pour i = 1 à 3
  ? i, "au carré :", CARRE(i)
suivant

fonction CARRE(n)
retourner n * n
```

4. *Ctrl+R* (ou le bouton **▶ Exécuter**). La console affiche :

```
Bonjour Ada
1 au carré : 1
2 au carré : 4
3 au carré : 9
```

5. Cliquez dans la marge à gauche de la ligne `? i, ...` pour poser un point
   d'arrêt, puis *F5* : le programme s'arrête sur la ligne, l'onglet **Variables**
   montre `i` et `nom`, *F11* avance d'une instruction (en entrant dans `CARRE`),
   *F10* passe par-dessus les appels, *Maj+F11* termine la procédure en cours,
   *F5* continue.
6. Cliquez la **pastille rouge** de l'onglet `principal.prg` : la fenêtre
   **Blueprint** montre le programme en graphe (chapitre 8.6). Glissez
   *Afficher ?* depuis la palette, reliez-le, saisissez sa valeur : la ligne
   correspondante apparaît dans le code. *Conception > Vue projet…* montre tout
   le projet en graphe, une colonne par fichier (chapitre 8.6).

Le même programme s'exécute sans l'atelier : `./wdlexisrt projet_lexis/principal.prg`.

---

## 2. Organisation d'un projet

- Un projet est un **dossier**. Son fichier principal est `principal.prg`
  (modifiable par *Exécuter > Arguments et fichier principal…*).
- Le **programme principal** est l'ensemble des instructions écrites **en tête** du
  fichier principal, avant la première procédure.
- Les **procédures et fonctions** peuvent être écrites dans n'importe quel fichier
  `.prg` du dossier (et de ses sous-dossiers) : toutes sont chargées au lancement
  et s'appellent par leur nom depuis tout le projet. Seul le fichier principal
  peut contenir des instructions en tête.
- Si le fichier principal ne contient que des procédures, la procédure
  `PRINCIPAL` est exécutée.
- Le corps d'une procédure s'arrête à la procédure suivante, ou à
  `finprocédure` / `finfonction` : les instructions qui suivent un `finprocédure`
  appartiennent de nouveau au programme principal.

```lexis
&& principal.prg
? TTC(100)            && TTC est définie plus bas (ou dans un autre fichier .prg)

fonction TTC(ht)
retourner arrondi(ht * 1.2, 2)
finfonction

? "fin du programme"  && de nouveau le programme principal
```

---

## 3. Le langage

### 3.1 Lignes, commentaires, casse

- Une instruction par ligne. Une ligne terminée par `;` continue sur la suivante.
  À l'intérieur de parenthèses, crochets ou accolades, les fins de ligne sont libres.
- Commentaires : `&&` ou `//` jusqu'à la fin de la ligne ; `*` en début de ligne.
- Les **mots-clés** s'écrivent en minuscules (`si`, `pour`, `procédure`...), avec leurs
  accents ou sans : `procédure` ou `procedure`, `finprocédure`, `paramètres`, `insérer`,
  `libérer`, `sélectionner`, `rafraîchir`, `début`, `clé`, `fixermétatable` ; dans
  `pour i = 1 à 10`, `à` s'écrit aussi `a`, `jusqu'à` (apostrophe droite ou
  typographique) ou `jusqua`. Les noms des paquets et de leurs fonctions s'écrivent
  de même avec ou sans accents : `système.exécuter`, `fichier.créerdossier`,
  `paquet("réseau")`. La documentation, la complétion et le blueprint les montrent
  accentués ; l'option `accents = accentuer` du formateur accentue un programme
  existant.
- Les **noms** (variables, procédures, champs) ne tiennent compte ni de la casse ni des
  accents : `total`, `Total` et `TOTAL` désignent la même variable, tout comme `état`,
  `etat`, `Etat` et `ÉTAT` ; `t.nom` et `t.NOM` le même champ, `t.durée` et `t.DUREE`
  aussi. La clef d'un nom est en majuscules sans accents (`ÉTAT` → `ETAT`, `cœur` →
  `COEUR`) : c'est aussi celle des champs lus en JSON ou en SQL (`select 1 as numéro` →
  `r.numero`). Les lettres accentuées restent permises ; `à` peut s'écrire `a`.
- Afficher : `? valeur, ...` (séparées par un espace, puis fin de ligne) ;
  `?? valeur, ...` sans fin de ligne.

```lexis
* commentaire de début de ligne
locale total = 1 + 2 + ;
               3          && suite de la ligne précédente
?? "total : "
? total                   // 6
```

### 3.2 Valeurs et types

| Type (`type(v)`) | Exemples | Remarques |
| --- | --- | --- |
| `nul` | `nul` | absence de valeur ; s'affiche vide |
| `logique` | `vrai`, `faux`, `.v.`, `.f.` | seuls `nul` et `faux` sont faux dans un `si` (`0` et `""` sont vrais) |
| `nombre` | `42`, `3.14`, `1e3`, `0x1f`, `0b101` | entiers et décimaux ; hexadécimal (`0x`) et binaire (`0b`, `_` permis : `0b1010_0001`) ; `5.0` s'affiche `5` |
| `chaîne` | `"texte"`, `'texte'`, `[[sur plusieurs lignes]]` | échappements `\n \t \" \\` |
| `table` | `{1, 2}`, `{nom = "Ada"}` | listes, fiches, objets |
| `procédure` | `@CARRE` | référence de procédure |
| `objet` | fenêtre, fichier, socket... | objets fournis par les paquets |

Conversions : `chaîne(v)`, `texte(v)`, `valeur("12,5")` (12.5 ; 0 si impossible),
`nombre("x")` (nul si impossible). Le calcul accepte les chaînes numériques et la
virgule décimale : `"12,5" * 2` vaut 25.

### 3.3 Opérateurs

| Opérateurs | Sens |
| --- | --- |
| `+ - * / % ^` (`**`) | calcul ; `%` reste (du signe du diviseur) ; `/` par zéro est une erreur |
| `+` avec une chaîne, `..` | concaténation : `"a" + 1` vaut `"a1"` |
| `=` `==` | égalité (dans une expression) |
| `<>` `!=` `#` | différence |
| `< <= > >=` | comparaison de nombres ou de chaînes |
| `$` | inclusion : `"jour" $ "Bonjour"` est vrai |
| `et ou non` (`.et. .ou. .non.`) | logique ; `et` et `ou` renvoient l'une des deux valeurs |
| `#t` | longueur d'une chaîne (en caractères) ou d'une liste |
| `sisinon(c, a, b)` | `a` si `c`, sinon `b` (seule la branche choisie est calculée) |

```lexis
? 10 / 4, 7 % 3, 2 ^ 10, "a" + 1, "jour" $ "Bonjour"
? nul ou "défaut", sisinon(3 > 2, "oui", "non"), #"héllo"
```

### 3.4 Variables

- `locale x [= valeur]` déclare une variable de la procédure (ou du programme
  principal). Plusieurs à la fois : `locale a = 1, b, c = 3`.
- Les paramètres, la variable de `pour`, celles de `pour chaque` et de
  `capturer` sont aussi locaux.
- **Tout nom non déclaré est global** : il est partagé par tout le programme et
  rangé dans la table `SESSION`. C'est commode pour les données de l'application
  (et indispensable pour les gestionnaires d'événements, qui sont des procédures)
  mais c'est aussi le piège le plus courant : l'atelier signale les affectations de
  variables non déclarées dans une procédure (option *Affichage > Signaler les
  variables globales implicites*).
- `globale x [= valeur]` assume explicitement une variable globale.
- `stocker valeur dans a, b` affecte la même valeur à plusieurs variables.
- `x += 1`, `x -= 1`.
- `libérer x` remet une variable à `nul`.

```lexis
compteur = 0                 && globale (programme principal)
AUGMENTER()
AUGMENTER()
? compteur, SESSION.COMPTEUR

procédure AUGMENTER
  locale pas = 1             && locale
  compteur += pas            && globale : partagée
retourner
```

### 3.5 Conditions

```lexis
locale note = 14
si note >= 16
  ? "très bien"
sinonsi note >= 12           && ou : sinon si
  ? "bien"
sinon
  ? "à revoir"
finsi

faire cas
cas note < 10
  ? "insuffisant"
cas note < 15
  ? "correct"
autrement
  ? "excellent"
fincas
```

### 3.6 Boucles

```lexis
pour i = 10 à 1 pas -3      && « jusqu'à », « a » et « jusqua » sont aussi acceptés
  ?? i, ""
suivant
?

locale n = 0
tantque n < 3               && ou : faire tantque
  n += 1
fintantque

pour chaque v dans {"a", "b"}           && valeurs
  ?? v, ""
suivant
pour chaque k, v dans {x = 1, y = 2}    && clefs et valeurs
  ?? k + "=" + v, ""
suivant
?
pour i = 1 à 10
  si i % 2 = 0
    boucler                 && tour suivant
  finsi
  si i > 7
    sortir                  && quitte la boucle
  finsi
  ?? i, ""
suivant
?
```

`pour chaque` accepte aussi un **itérateur** : une procédure (souvent fournie par
un paquet, comme `es.lignes(chemin)`) appelée à chaque tour jusqu'à ce qu'elle
renvoie `nul`.

### 3.7 Procédures et fonctions

```lexis
? AIRE(3, 4), AIRE(5)       && un argument manquant vaut nul
faire SALUER avec "Ada"     && forme dBase de l'appel
SALUER("Bob")

fonction AIRE(l, h)
  si h = nul
    h = l
  finsi
retourner l * h

procédure SALUER(qui)
  ? "Bonjour", qui
retourner
```

- `procédure` et `fonction` sont équivalents ; `retourner [valeur]` renvoie une
  valeur (`nul` sinon).
- `paramètres a, b` relit les arguments dans des variables locales (style dBase).
- `@NOM` est une **référence** de procédure, à passer à `trier`, `appeler`, aux
  gestionnaires d'événements, aux tâches, aux métatables :

```lexis
locale notes = {12, 8, 17}
trier(notes, @DECROISSANT)
? joindre(notes, " "), appeler(@DECROISSANT, 2, 1)

fonction DECROISSANT(a, b)
retourner a > b
```

- Un appel avec une seule table d'options peut s'écrire sans parenthèses :
  `ui.fenêtre{titre = "x"}` équivaut à `ui.fenêtre({titre = "x"})`.
- La récursion est limitée à 200 niveaux (et à la pile disponible) : au-delà,
  l'erreur « profondeur d'appel maximale atteinte (récursion infinie ?) » arrête
  le programme proprement (dans l'atelier : message, ligne fautive, pile
  d'appels) ; elle s'intercepte comme toute erreur :

```lexis
essayer
  ? FACT(100000)
capturer e
  ? "trop profond :", e
finessayer
```

  Pour de grandes valeurs, préférez une boucle à la récursion.

#### Types déclarés (facultatifs)

Un type peut être déclaré après `:` pour une variable locale ou globale, un
paramètre ou le résultat d'une fonction. Rien n'est obligatoire : un programme
sans type fonctionne comme avant, et les deux styles se mélangent.

```lexis
fonction MOYENNE(t : table) : nombre
  locale s : nombre = 0
  pour chaque v dans t
    s += v
  suivant
retourner s / #t

procédure ETIQUETTE(n : entier, suffixe : chaîne?) : chaîne
retourner chaîne(n) .. sisinon(suffixe = nul, "", suffixe)

globale CONFIG : table = {}
```

| Type | Valeurs acceptées |
| --- | --- |
| `nombre`, `décimal` | entiers et décimaux |
| `entier` | entiers (et décimaux sans partie fractionnaire, 2.0) |
| `chaîne` (ou `texte`) | chaînes |
| `logique` | `vrai`, `faux` |
| `table`, `liste` | tables |
| `procédure` (ou `fonction`) | références `@NOM`, tables ou objets appelables |
| `objet` | tables et objets natifs |
| `tâche` | tâches (coroutines) |
| `quelconque` | tout (documentation seulement) |
| autre nom (`fenêtre`, `exécution`…) | objet natif de ce type |

- `?` après le type accepte `nul` : `suffixe : chaîne?`. Sans `?`, `nul` est
  refusé (un argument omis vaut `nul`).
- **À l'exécution**, le type est contrôlé à l'entrée de la procédure
  (paramètres), à chaque affectation d'une variable typée (`=`, `+=`, `stocker`),
  et au retour (résultat) ; une erreur ordinaire, interceptable par
  `essayer … capturer`, l'indique : « type incorrect pour le paramètre « t » de
  moyenne : attendu table, reçu chaine ("x") ». Une variable déclarée sans valeur
  (`locale x : nombre`) vaut `nul` jusqu'à sa première affectation.
- **Avant l'exécution**, l'atelier, `lexis.vérifier`, `wdlexisrt --verifier` et le
  serveur LSP signalent les littéraux incompatibles (`locale n : entier = 2.5`,
  `F("x")` pour un paramètre `nombre`, `retourner "deux"` dans une fonction
  `: nombre`), les arguments typés manquants et les noms de types inconnus.
- **Types déduits** : sans type déclaré, l'atelier et le LSP déduisent le type
  d'une variable locale de sa valeur initiale (`locale n = 0` : entier ;
  `locale l = longueur(s)` : entier, d'après le type du résultat de `longueur`),
  celui d'un compteur de `pour` de ses bornes, et l'affichent dans l'infobulle
  et la complétion (« entier (déduit) »). Quand une locale reste entière (ou
  décimale) dans toutes ses affectations, une **info** invite à déclarer son
  type : « « n » reste un entier : « locale n : entier = … » rend ses calculs
  plus rapides ». Pas d'invitation si une affectation change de type
  (`n = n + 0.5`), passe par `stocker … dans`, ou si la variable n'est pas lue.
- **Performance** : au premier appel, le corps d'une procédure est compilé en
  fermetures (une par instruction et par expression, dédiées à leur cas) ; les
  calculs entre constantes et variables déclarées `entier` (ou `décimal`), et
  les compteurs de `pour` à début et pas entiers, se font directement sur des
  entiers 64 bits (ou des flottants), sans valeur intermédiaire. Ordre de
  grandeur mesuré : boucles numériques 2 fois plus rapides sans type, 4 à 6
  fois avec des variables typées ; appels de procédures 1,5 fois. Le résultat
  est toujours celui de l'interprétation : une variable typée encore `nul`, ou
  un `entier` qui contient 3.0, font reprendre le calcul par le cas général.
  `LEXIS_ARBRE=1` (variable d'environnement) revient à l'interprétation par
  l'arbre (comparaison, diagnostic).
- Coût du contrôle : aucun pour le code sans type ; un test par affectation
  pour une variable typée.

### 3.8 Tables

Une table est à la fois une **liste** (index 1, 2, 3...) et une **fiche** (clefs).

```lexis
locale fruits = {"pomme", "poire"}
insérer "kiwi" dans fruits                  && à la fin
insérer "abricot" dans fruits position 1
retirer de fruits position 2 dans enlève    && enleve reçoit "pomme"
? joindre(fruits, ", "), #fruits, enlève

nouvelle table client
client.nom = "Durand"              && clef NOM (insensible à la casse et aux accents)
client["Ville"] = "Brest"          && clef exacte, sensible à la casse et aux accents
insérer "France" dans client clef "PAYS"
? client.NOM, client["Ville"], client.pays, aclef(client, "VILLE")

locale cmd = {numéro = 12, lignes = {{article = "stylo", qte = 3}}}
? cmd.lignes[1].article, json(cmd)
supprimer table client
```

Une table est partagée, pas copiée : `b = a` désigne la même table ; `copier(a)`
en fait une copie de premier niveau.

### 3.9 Objets et métatables

Une procédure peut être rangée dans une table (`t:procédure NOM comme méthode`) et
appelée avec `:` ; la table est alors passée en premier argument.

```lexis
Compte = {}
Compte.__index = Compte
Compte:procédure COMPTE_DEPOSER comme déposer
Compte:procédure COMPTE_TEXTE comme __tostring

c = fixermétatable({titulaire = "Ada", solde = 0}, Compte)
c:déposer(50)
c:déposer(25)
? texte(c)

procédure COMPTE_DEPOSER(soi, montant)
  soi.solde += montant
retourner

fonction COMPTE_TEXTE(soi)
retourner soi.titulaire + " : " + soi.solde + " €"
```

Métaméthodes reconnues : `__index`, `__newindex`, `__call`, `__tostring`, `__len`,
`__eq`, `__lt`, `__le`, `__add`, `__sub`, `__mul`, `__div`, `__mod`, `__pow`,
`__concat`, `__unm`. `lirebrut` / `écrirebrut` contournent les métaméthodes.

### 3.10 Erreurs

```lexis
essayer
  ? 1 / 0
capturer e
  ? "erreur :", e           && e reçoit le message, sans position
finessayer

essayer
  erreur "montant invalide"
capturer e
  ? "levée :", e
finessayer
```

Une erreur non interceptée arrête le programme : l'atelier affiche le message,
la pile d'appels, et place le curseur sur la ligne fautive. Les paquets signalent
leurs échecs (fichier introuvable, connexion refusée...) par des erreurs que l'on
intercepte de la même façon.

---

## 4. Base de données (DuckDB)

Le programme dispose d'une base **DuckDB**, ouverte à la première requête : par
défaut le fichier `donnees.duckdb` du dossier du programme. `ouvrirbase(chemin)`
en choisit une autre (`":memoire:"` : base en mémoire), `fermerbase()` la ferme,
`base()` donne son chemin.

### 4.1 En SQL

```lexis
ouvrirbase(":memoire:")
sql "create table produits(id integer primary key, libelle varchar, prix double)"
sql "insert into produits values (?, ?, ?)" avec 1, "Stylo", 1.5
sql "insert into produits values (?, ?, ?)" avec 2, "Cahier", 3.2
sql "select * from produits where prix > ? order by prix" avec 1 dans liste
pour chaque p dans liste
  ? p.id, p.libellé, p.PRIX       && colonnes en majuscules
suivant
? valeursql("select count(*) from produits"), #requête("select * from produits")
```

Toujours des paramètres `?` (avec `avec`), jamais de valeurs collées dans le
texte SQL.

Pendant qu'une requête s'exécute, l'interpréteur est libéré : les autres
gestionnaires d'événements et les minuteries continuent de tourner, l'interface
reste disponible. `interromprebase()` interrompt la requête en cours de la base
du programme (elle échoue alors avec « INTERRUPT »).

**Sessions SQL : requêtes simultanées.** `sessionsql()` ouvre une nouvelle
connexion sur la même base : mêmes tables et mêmes bases attachées, mais `USE`,
`SET` et tables temporaires propres. Chaque session exécute une requête à la
fois ; plusieurs sessions travaillent en même temps.

```lexis
s = sessionsql()
lignes = s:requête("select count(*) as n from ventes where ville = ?", "Lyon")
s:lancer("select * from grosse_table", @FIN)      && en arrière-plan
? s:occupée(), s:durée()                          && vrai, secondes écoulées
s:annuler()                                       && interrompt la requête

procédure FIN(ev)
  && ev.ok, ev.message, ev.duree, ev.sql, ev.lignes, ev.colonnes, ev.types, ev.changees
  ? sisinon(ev.ok, #ev.lignes + " ligne(s)", ev.message)
retourner
```

`s:fermer()` ferme la session (elle l'est aussi à la fin du programme).

**Types des valeurs lues.** Booléens, entiers et réels DuckDB deviennent des
logiques et des nombres ; `DECIMAL`, `HUGEINT` et `UBIGINT` des nombres, ou du
texte exact s'ils dépassent la précision d'un nombre Lexis+ (entier au-delà de
64 bits, plus de 15 chiffres significatifs). Les autres types sont lus en texte,
au format de DuckDB : `DATE`, `TIME`, `TIMESTAMP` (toutes précisions),
`TIMESTAMP WITH TIME ZONE` (heure locale du poste, `2026-11-19 14:31:00+01`),
`TIME WITH TIME ZONE`, `INTERVAL`, `UUID` (`6f1c2b1e-…`), `ENUM`, `BIT`, `LIST`
(`[1, 2]`), `ARRAY`, `STRUCT` (`{'a': 1}`), `MAP` (`{k=v}`), `UNION` ; un `BLOB`
garde ses octets. C'est vrai aussi des colonnes fournies par les extensions
(`mssql`, `postgres`, `sqlite`…), par exemple un `uniqueidentifier` de SQL Server.

### 4.2 Enregistrement par enregistrement (zones, à la manière de dBase)

```lexis
ouvrirbase(":memoire:")
sql "create table clients(code varchar primary key, nom varchar, ville varchar)"
sql "insert into clients values ('C1', 'Durand', 'Lyon'), ('C2', 'Martin', 'Brest')"

utiliser clients ordre "nom" alias cli
parcourir pour ville = "Brest"
  ? numenr(), code, nom              && champs lus directement par leur nom
finparcourir
chercher "Durand"                   && sur la première colonne de l'ordre
si trouve()
  remplacer ville par "Paris"
finsi
ajouter avec code par "C3", nom par "Petit", ville par "Lyon"
compter pour ville = "Lyon" dans n
? n, cli->ville, nbenr()
aller haut
? nom, m->n                         && m->x : la variable x (et non un champ)
fermer cli
```

| Instruction | Rôle (équivalent dBase) |
| --- | --- |
| `utiliser table [alias a] [ordre "sql"] [filtre "sql"]` | ouvre une zone (`USE`) |
| `sélectionner alias` / `fermer [alias \| tout]` | change de zone / ferme (`SELECT`, `CLOSE`) |
| `aller haut \| bas \| n`, `sauter [n]` | se déplacer (`GO`, `SKIP`) |
| `chercher valeur` / `localiser pour cond` / `continuer` | rechercher (`SEEK`, `LOCATE`, `CONTINUE`) |
| `ajouter [vide \| avec champ par v, ...]` | nouvel enregistrement (`APPEND`) |
| `remplacer champ par v, ...` / `effacer` | modifier / supprimer (`REPLACE`, `DELETE`) |
| `parcourir [pour cond] ... finparcourir` | boucle sur la zone (`SCAN`) |
| `compter [pour cond] dans x` / `rafraîchir` | compter (`COUNT`) / relire |
| `fdf() ddf() numenr() nbenr() trouve() alias()` | `EOF() BOF() RECNO() RECCOUNT() FOUND() ALIAS()` |
| `champ(nom [, alias])`, `enregistrement([alias])`, `alias->champ` | lecture de champs |

Dans une zone ouverte, un nom de champ se lit comme une variable ; `m->nom`
désigne explicitement la variable.

### 4.3 Autres bases : SQLite et Firebird

Les paquets `sqlite` et `firebird` donnent accès à d'autres bases, avec les
mêmes méthodes : `exécuter`, `requête`, `premier`, `lignes`, `transaction`,
`fermer` (paramètres `?`, lignes rendues comme des tables aux colonnes en
majuscules). SQLite passe par la bibliothèque du système ; Firebird par un pilote
natif intégré, qui parle directement le protocole réseau d'un serveur Firebird 3,
4 ou 5 (authentification SRP, flux chiffré Arc4) : aucune bibliothèque cliente
`fbclient` n'est nécessaire.

```lexis
db = firebird.connecter("localhost:/data/gestion.fdb", "SYSDBA", "masterkey")
db:exécuter("insert into client(nom, ville) values (?, ?)", "Dupont", "Brest")
r = db:premier("insert into client(nom) values (?) returning id", "Durand")
? "nouvel identifiant :", r.id
pour chaque c dans db:requête("select id, nom, credit from client where credit > ?", 100)
  ? c.id, c.nom, c.credit                 && NUMERIC -> nombre, DATE -> "AAAA-MM-JJ"
suivant
db:transaction(@VIREMENT)                 && validée, ou annulée en cas d'erreur
db:fermer()
```

Firebird : sans transaction explicite, chaque instruction est validée
automatiquement ; `db:début()` ... `db:valider()` / `db:annuler()` ou
`db:transaction(@proc)` regroupent plusieurs instructions. Les dates se passent
en texte (`"2024-03-12"`), les BLOB texte se lisent et s'écrivent comme des
chaînes. Une base désignée sans hôte (`/data/gestion.fdb`, alias) est ouverte
par le serveur local (`localhost`, port 3050) ; l'option `chiffrement` vaut
`vrai` (si le serveur le propose), `faux` ou `"exige"`. Les serveurs Firebird 2.5
et antérieurs (authentification `Legacy_Auth`) ne sont pas pris en charge.
Exemple complet : `exemples/firebird`.

### 4.4 Recherche plein texte : Lucene

Le paquet `lucene` crée et interroge des index de recherche plein texte avec
**Lucene++** (<https://github.com/luceneplusplus/LucenePlusPlus>), le portage C++
d'Apache Lucene 3.0 (double licence LGPL 3 / Apache 2.0). Il s'appuie sur une
seule bibliothèque, `wdlexis_lucene` (`libwdlexis_lucene.so`, `.dylib` ou
`wdlexis_lucene.dll`), qui contient Lucene++ et Boost liés statiquement : elle est
chargée à l'exécution, depuis le dossier `linOS`
(`macOS`, `winOS`) à côté de l'exécutable ou du programme, ou depuis le chemin
donné par la variable `WDLEXIS_LUCENE`. `sh outils/lucenepp.sh` (ou `nimble
lucenepp`) la construit. Une application générée l'emporte avec ses autres
bibliothèques.

```lexis
idx = lucene.ouvrir("index_livres", {analyseur = "francais",
                    schéma = {id = "cle", genre = "cle", année = "entier"}})
idx:remplacer({id = "verne-1870", titre = "Vingt mille lieues sous les mers",
               auteur = "Jules Verne", année = 1870, genre = "aventure"})
r = idx:chercher("verne annee:[1860 TO 1880]", {max = 20, tri = "annee"})
? r.total, "livre(s)"
pour chaque x dans r.résultats
  ? x.score, x.document.titre, x.document.année
suivant
? idx:analyser("mers")                    && titre:mer auteur:mer ... (racines françaises)
idx:fermer()
```

Les types du schéma : `texte` (analysé et stocké), `cle` (valeur exacte :
identifiant, filtre, tri), `entier` et `reel` (intervalles `année:[1800 TO 1900]`,
tri), `stocke` (rendu mais non indexé), `index` (analysé, non rendu). Un champ
absent du schéma prend son type à sa première valeur ; schéma et analyseur sont
enregistrés dans l'index. Les recherches voient aussitôt les ajouts ;
`idx:valider()` les écrit sur disque (fait aussi par `idx:fermer()` et à la fin du
programme). Les index sont au format Lucene 3.0. Exemple complet, avec recherche
pendant la frappe, tri et termes indexés : `exemples/lucene`.

---

## 5. Interface graphique

Le paquet `interface` donne accès à wdgui. Les **gestionnaires d'événements** sont
des procédures (`@NOM`) qui reçoivent l'événement ; les variables partagées entre
le programme et les gestionnaires sont donc **globales**.

```lexis-interface
ui = paquet("interface")
fen = ui.fenetre{titre = "Convertisseur", largeur = 360, hauteur = 180}
saisie = fen:ajouter(ui.saisie{indication = "Montant en euros"})
resultat = fen:ajouter(ui.etiquette("", "centre"))
bouton = fen:ajouter(ui.bouton("Convertir", {defaut = vrai}))
bouton.surclic = @CONVERTIR
ui.executer()

procedure CONVERTIR(ev)
  locale euros = nombre(saisie.valeur)
  si euros = nul
    ui.alerte("Montant invalide", "attention")
    retourner
  finsi
  resultat.valeur = chaine(euros * 1.08, 1, 2) + " $"
retourner
```

- Contrôles : `fenêtre`, `étiquette`, `bouton`, `saisie`, `cases`, `radio`,
  `liste`, `combo`, `tableau`, `arbre`, `grille`, `jauge`, `curseur`, `plage`,
  `ascenseur`, `compteur`, `notation`, `image`, `codebarre`, `graphe`,
  `calendrier`, `kanban`, `mosaïque`, `gantt`, `barremenu`, `onglets`,
  `séparateur`, `conteneur`, `colonne`, `rangée`, `superconteneur`, `cadre`,
  `panneau`, `pdf`, `markdown`, `éditeur`. Un contrôle s'ajoute avec `conteneur:ajouter(contrôle)` ; appliqué à un contrôle déjà placé, `ajouter` le déplace (avec son contenu), y compris vers une autre fenêtre.
- Propriétés : `valeur`, `num`, `libellé` (ou `titre`), `texte`, `visible`, `état`
  (`actif`, `grise`, `lecture`), `actif`, `infobulle`, `nom`, `x`, `y`, `largeur`,
  `hauteur`, `couleur`, `fond`, `bordure`, `accent`, `rayon`, `coche`, `min`, `max`,
  `ancrage` (`haut`, `bas`, `gauche`, `droite`, `centre`), `poids`, `largeurfixe`,
  `hauteurfixe`, `étirer`, `marge`, `espacement`, `colonnes`, `famille`, `genre`.
- Événements : `surclic`, `surdoubleclic`, `surclicdroit`, `surchangement`,
  `sursélection`, `surtouchebas`, `surtouchehaut`, `sursaisie`, `surfocus`,
  `surfinfocus`, `surentrée`, `sursortie`, `surdéplacement`, `surmolette`,
  `surdéploiement`, `surrepli`, `survalidation`, `surouverture`, `surfermeture`,
  `surredimension`, `suractivation`, `surdésactivation`, `surdépôt` (fenêtre : fichier
  déposé, `ev.texte` = chemin ; `ev.index` = 1 s'il est déposé sur la fenêtre, 0 s'il est
  ouvert par le système : déposé sur l'icône de l'application ou ouvert depuis le Finder sous
  macOS, voir `documents=` en 8.1), et `surévénement` pour tous. `surdéplacement` n'est émis que si la fenêtre a `suivisouris = vrai` (coûteux : à
  activer le temps d'un glisser) ; le contrôle saisi par un clic reçoit alors les mouvements
  jusqu'au relâchement (`surboutonbas` / `surboutonhaut`). L'événement `ev` a les champs `genre`, `id`, `courant`, `x`, `y`, `dx`,
  `dy`, `touche`, `modificateurs`, `index`, `colonne`, `bouton`, `texte`,
  `chemin` ; `ev:arrêter()` arrête sa propagation aux conteneurs.
- `ui.exécuter()` attend la fermeture des fenêtres ; dans le runtime, si le
  programme se termine sans l'appeler, la boucle de l'interface est lancée
  automatiquement.
- `ui.tracer(vrai)` affiche dans la console chaque événement reçu.

L'exemple `exemples/carnet` montre une grille, une barre de menus et une base.
Les fenêtres peuvent aussi se dessiner à la souris avec le **concepteur de
formulaires** de l'atelier (chapitre 8.3), qui génère ce code.

Le contrôle `markdown` affiche un texte Markdown mis en forme, en lecture seule :
titres, listes (imbriquées par l'indentation), citations, blocs de code, règles,
**gras**, *italique*, `code` et liens. Le texte revient à la ligne selon la largeur
du contrôle et un ascenseur vertical apparaît s'il déborde (molette, flèches,
Page préc./suiv., Début/Fin) ; Cmd/Ctrl+C copie le texte source. Un clic sur un
lien déclenche `sursélection` avec l'URL dans `ev.texte`.

```lexis-interface
ui = paquet("interface")
fen = ui.fenetre{titre = "Aide", largeur = 520, hauteur = 420}
aide = fen:ajouter(ui.markdown{fichier = "aide.md"})   && relatif au programme
aide.poids = 1
aide.surselection = @LIEN
aide:ajouter("---", "*Ajouté par le programme.*")
ui.executer()

procedure LIEN(ev)
  ? "lien :", ev.texte
retourner
```

`aide.valeur = "# Titre"` remplace tout le contenu ; `aide:défilera("fin")`
descend en bas (utile pour un journal alimenté par `aide:ajouter`).

Le contrôle `éditeur` est l'éditeur de code de l'atelier : onglets (un par
document), coloration de Lexis+, complétion, diagramme de structure, minicarte et
points d'arrêt. `ed:ouvrir(chemin)` ouvre un fichier ; `ed:texte()`,
`ed:enregistrer()`, `ed:aller(ligne)` agissent sur le document actif. Les
raccourcis de l'éditeur (Ctrl+S, Ctrl+R, F5...) arrivent dans `sursélection` sous
forme de signaux (`ev.texte` vaut `"cmd:save"`, `"cmd:run"`...), la position du
curseur sous la forme `"pos:L:C"` ; `surchangement` suit chaque modification.
`ed:diagnostics(lexis.vérifier(ed:texte()))` souligne les problèmes (paquet
`lexis`, chapitre 8.2).

### 5.1 Pages web dans une fenêtre : le paquet `webview`

Le paquet `webview` affiche une page **HTML / CSS / JavaScript** dans une fenêtre
native, avec le moteur web du système (WebView2 sous Windows, WKWebView sous
macOS, WebKitGTK sous Linux), et relie la page au programme dans les deux sens.

```lexis-interface
f = webview.fenetre{titre = "Factures", largeur = 800, hauteur = 600, fichier = "page.htm"}
f:lier("calculerTTC", @CALCULER_TTC)      && JavaScript -> Lexis+
f.surpret = @PRET                         && page chargée
f:executer()                              && jusqu'à la fermeture de la fenêtre

procedure PRET(ev)
  f:appeler("afficher", "Bonjour depuis Lexis+")     && Lexis+ -> JavaScript
  f:appeler("calculerTotal", {12.5, 30}, @TOTAL)     && avec résultat
retourner

fonction CALCULER_TTC(ht)
retourner arrondi(ht * 1.2, 2)

procedure TOTAL(valeur, erreur)
  ? "total calculé par la page :", valeur
retourner
```

```html
<script>
  function afficher(message) { document.body.textContent = message; }
  function calculerTotal(montants) { return montants.reduce((a, b) => a + b, 0); }
  async function demo() {
    const ttc = await calculerTTC(100);           // appelle CALCULER_TTC, renvoie 120
  }
</script>
```

**Lexis+ → JavaScript**

| Appel | Effet |
| --- | --- |
| `f:appeler("fonction", arg..., [@rappel])` | appelle `window.fonction(arg...)` ; un chemin `"app.maj"` est accepté |
| `f:évaluer("code", [@rappel])` | évalue du code JavaScript |
| `f:émettre("nom", données)` | déclenche les écouteurs `lexis.sur("nom", fn)` de la page |

Le **rappel** reçoit `(valeur, erreur)` : `erreur` vaut `nul` en cas de succès,
sinon le message de l'erreur JavaScript. La réponse arrive de façon **asynchrone**
(la page peut renvoyer une `Promise`) : on ne l'attend pas dans la procédure qui
appelle, on la traite dans le rappel. Les appels faits avant le chargement de la
page sont mis en attente et envoyés dès qu'elle est prête (`f.surprêt`).

**JavaScript → Lexis+**

| Côté Lexis+ | Côté JavaScript |
| --- | --- |
| `f:lier("nomjs", @PROC)` | `await nomjs(a, b)` : renvoie le retour de `PROC(a, b)` |
| `f:lier("nomjs")` | idem, procédure du même nom (`NOMJS`) |
| `f:autoriser("PROC", ...)` (`"*"` : toutes) | `await lexis.appeler("PROC", a, b)` |
| `f.surmessage = @PROC` | `lexis.envoyer(données)` (sans réponse) |
| console de l'atelier ou du runtime | `console.log(...)`, `lexis.journal(...)`, erreurs JavaScript |

Une erreur levée par la procédure (`erreur "..."`) **rejette** la `Promise`
JavaScript (à intercepter par `try { ... } catch (e) { ... }`) et s'affiche aussi
dans la console Lexis+. Seules les procédures liées ou autorisées sont
accessibles depuis la page.

- **Valeurs** : elles passent en JSON. Nombres, chaînes, logiques et `nul`
  sont conservés ; une liste devient un tableau, une fiche un objet. Les noms
  Lexis+ (`NOM`) deviennent `nom` en JavaScript ; une table vide devient `[]`.
  Dans l'autre sens, les clefs JavaScript deviennent des noms Lexis+ (`d.texte`).
- **Événements** : `f.surprêt` (page chargée, `ev.url`), `f.surmessage`,
  `f.surfermeture` (après la fermeture). Propriétés : `f.titre`, `f.prête`,
  `f.ouverte`.
- **Boucle** : `f:exécuter()` affiche la fenêtre et rend la main à sa fermeture
  (ou après `f:fermer()`). Pendant ce temps, les procédures appelées par la page
  s'exécutent normalement ; une procédure longue fige la page tant qu'elle
  n'a pas répondu. Le bouton **Arrêter** de l'atelier et `système.quitter()`
  ferment la fenêtre.
- **Outils de développement** : `webview.fenêtre{débogage = vrai}` (clic droit
  *Inspecter*).
- **Bibliothèque** : `webview.dll` (Windows), `webview.dylib` (macOS) ou
  `webview.so` (Linux, qui demande WebKitGTK 4.1 : paquet `libwebkit2gtk-4.1-0`)
  dans le dossier `winOS/`, `macOS/` ou `linOS/` à côté de l'exécutable ou du
  programme, ou chemin complet dans `WDLEXIS_WEBVIEW`. Elle n'est chargée que
  si le programme ouvre une fenêtre web ; `webview.disponible()` et
  `webview.erreur()` permettent de le vérifier.
- **macOS** : la fenêtre doit appartenir au fil principal du processus ;
  lancez ces programmes avec le runtime (`wdlexisrt programme.prg`). Dans
  l'atelier, `webview.fenêtre` le signale par une erreur explicite. Sous
  Windows et Linux, l'atelier et le runtime conviennent tous deux.
- `f:exécuter()` ne traite que la fenêtre web : mélanger dans un même
  programme une fenêtre `webview` et des fenêtres du paquet `interface` n'est
  pas prévu (chacune a sa propre boucle d'événements). Plusieurs fenêtres web
  s'ouvrent l'une après l'autre (une nouvelle `webview.fenêtre` après la
  fermeture de la précédente).

Quatre exemples sont dans `exemples/webview` : `01_bonjour` (le minimum),
`02_lexis_vers_js` (appels, évaluation, événements, rappels),
`03_js_vers_lexis` (fonctions liées, procédures autorisées, erreurs) et
`04_application` (une liste de tâches dont les données sont gérées par Lexis+).

---

## 6. Multitâche

- **Tâches** (`tâche`) : des procédures qui s'exécutent à tour de rôle dans le même
  programme ; une tâche rend la main par `tâche.céder()`, `tâche.attendre(s)` ou en
  attendant un canal. Une attente bloquante (réseau, `système.attendre`) bloque
  toutes les tâches : pour cela, utilisez un fil.
- **Fils d'exécution** (`fil`) : un vrai fil du système, avec son propre
  interpréteur et ses propres variables ; on échange des valeurs par messages.

```lexis
canal = tâche.canal()
tâche.lancer(@PRODUIRE)
tâche.lancer(@CONSOMMER)
tâche.exécuter()

f = fil.démarrer([[
locale s = 0
pour i = 1 a fil.recevoir()
  s += i
suivant
fil.envoyer({somme = s})
]])
f:envoyer(1000)
? "somme :", f:recevoir().SOMME
f:joindre()

procédure PRODUIRE
  pour i = 1 à 3
    canal:envoyer(i * 10)
    tâche.céder()
  suivant
  canal:envoyer("fin")
retourner

procédure CONSOMMER
  tantque vrai
    locale v = canal:recevoir()
    si v = "fin"
      sortir
    finsi
    ? "reçu", v
  fintantque
retourner
```

---

## 7. Paquets

Les fonctions intégrées (chapitre 11) sont toujours disponibles, ainsi que les
paquets `es` (entrées / sorties) et `système`. Les autres paquets s'utilisent
directement par leur nom - `fichier.lire(chemin)`, `json.encoder(t)` - ou se
rangent dans une variable : `ui = paquet("interface")`. Les deux formes coûtent
la même chose : le paquet est ouvert une fois, puis repris dans un cache
(`binaire.oux(a, b)` dans une boucle n'est plus pénalisé). Une variable ou une
procédure qui porte le nom d'un paquet le masque (le vérificateur le signale).

```lexis
locale chemin = fichier.joindre(fichier.dossiertemp(), "essai.txt")
fichier.écrire(chemin, "un" + car(10) + "deux" + car(10))
pour chaque l dans es.lignes(chemin)
  ? "ligne :", l
suivant
? système.date("%A %d %B %Y", 0)
locale lignes = csv.analyser("nom,age" + car(10) + "Ada,36", {entête = vrai})
? lignes[1].nom, lignes[1].AGE + 1, joindre(lignes.entête, "|")
? json.encoder({nom = "Ada", langages = {"Lexis+"}})
```

Les objets des paquets (fichiers, sockets, contrôles...) ont des méthodes qui
s'appellent avec `:` : `f:lire()`, `s:envoyer(données)`, `liste:ajouter("x")`.

### 7.1 Intelligence artificielle : modèles de langage

Six paquets, construits sur la bibliothèque **nimllm** (100 % Nim, intégrée à
l'atelier et au runtime, aucune bibliothèque externe), donnent accès aux grands
modèles de langage au format **GGUF** (celui de llama.cpp, Ollama et LM Studio :
Llama 3.x, Mistral, Qwen 2/3...), calculés sur le processeur :

| Paquet | Rôle |
| --- | --- |
| `llm` | charger un modèle, conversations, pièces jointes, réponses texte / JSON / image / audio / fichier, tokens, logits, embeddings |
| `gguf` | inspecter un fichier GGUF, quantifier un modèle, fusionner un adaptateur LoRA |
| `dessin` | images BMP / PNG / JPEG / GIF, rendu SVG, dessin sur une toile, tramage pour la gravure laser |
| `audio` | synthèse vocale (français, anglais), mélodies, fichiers WAV |
| `tenseur` | tenseurs à différentiation automatique, optimiseurs (bases de l'apprentissage) |
| `entraînement` | tokeniseur BPE, création d'un modèle, pré-entraînement, dialogue, LoRA, export GGUF |

```lexis
m = llm.charger("Llama-3.2-1B-Instruct-Q4_K_M.gguf")
c = m:conversation({système = "Tu es un assistant concis.", maxtokens = 300})
? c:demander("Quelle est la capitale du Japon ?")          && la réponse s'affiche comme son texte
r = c:demander("Quel produit rapporte le plus ?", {pieces = {"ventes.csv"}, flux = @AFFICHER})
? r.tokensgénérés, "tokens,", entier(r.vitesse), "tokens/s"
fiche = c:demanderjson("Extrais le nom et la ville : Julie Martin, Nantes", [[{"nom": str, "ville": str}]])
? fiche.nom, fiche.ville

fonction AFFICHER(morceau)
  es.écrire(morceau)                       && texte au fil de l'eau
retourner vrai                             && faux interrompt la réponse
```

- Une réponse est une fiche : `texte`, `brut`, `fichiers`, `json`,
  `tokensprompt`, `tokensgénérés`, `arrêt`, `secondes`, `vitesse` ; elle
  s'affiche et se concatène comme son texte.
- Options de `demander` : `pieces` (objets `llm.joindre(...)` ou chemins),
  `format` (`"texte"`, `"markdown"`, `"json"`, `"image"`, `"audio"`, `"fichier"`),
  `sortie` (fichier produit), `schéma` (structure JSON attendue), `maxtokens`,
  `flux` (procédure appelée à chaque morceau de texte).
- Les réglages de la conversation sont des propriétés : `c.système`,
  `c.maxtokens`, `c.échantillonnage = {température = 0.2}`, `c.arrêts`...
- Pendant un calcul, l'interpréteur est libéré : l'atelier et les fenêtres
  restent réactifs, et le bouton **Arrêter** interrompt la génération ou
  l'entraînement.
- Vingt exemples, des plus simples aux plus avancés (dialogue, flux, pièces
  jointes, JSON, image, audio, RAG, agents, autograd, tokeniseur, création d'un
  modèle de A à Z, LoRA, quantification, reprise d'entraînement) sont dans
  `exemples/llm`. Le modèle est indiqué en argument ou dans la variable
  `NIMLLM_MODEL` ; l'exemple 17 crée un petit modèle sans rien télécharger.
- Compilez toujours avec `-d:release` (10 à 30 fois plus rapide) ; pour un
  usage local, `--passC:-march=native` active en plus les instructions SIMD du
  processeur.

---

### 7.2 Archives : le paquet `archive`

Le paquet `archive`, écrit en Nim pur (sans zlib ni bibliothèque externe), lit
et écrit les archives **.zip** (deflate, Zip64, noms UTF-8, droits Unix),
**.tar**, **.tar.gz** et les fichiers **.gz**. Le format est reconnu au contenu ;
à l'extraction, les chemins dangereux (`..`, chemins absolus) sont refusés.

```lexis
&& tout un dossier en une fois (dossier de tête « bonjour »)
? archive.compresser("exemples/bonjour", "bonjour.zip", {niveau = 9})
&& lecture
a = archive.ouvrir("bonjour.zip")
pour chaque e dans a:liste()
  ? e.nom, e.taille, e.compresse
suivant
? a:lire("bonjour/principal.prg")
a:extraire("sortie", {motif = "*.prg"})
a:fermer()
&& écriture entrée par entrée (le format suit l'extension : .zip, .tar.gz…)
w = archive.créer("sauvegarde.tar.gz")
w:ajoutertexte("version.txt", "1.0")
w:ajouter("exemples/markdown", "doc")      && un dossier, rangé sous doc/
? w:fermer(), "octets"
&& données en mémoire
z = archive.gzip(répliquer("abc ", 1000))
? longueur(z), longueur(archive.gunzip(z))
```

L'exemple `exemples/archives` est un archiveur complet (ouvrir, créer depuis un
dossier ou des fichiers, ajouter, retirer, extraire tout ou la sélection, filtre,
aperçu des textes et des images, gzip / gunzip). L'atelier s'en sert pour
*Fichier > Exporter le projet (archive)…* et *Importer un projet (archive)…*.

### 7.3 Objets connectés : le paquet `mqtt`

Le paquet `mqtt`, en Nim pur, parle **MQTT 3.1.1**, le protocole de messagerie
des objets connectés : un **client** (TCP ou TLS ; QoS 0, 1 et 2 ; messages
retenus ; jokers `+` et `#` ; testament ; session persistante ; maintien de la
connexion ; reconnexion et réabonnement automatiques) et un **serveur**
(« broker ») intégré qui tourne sur son propre fil d'exécution.

```lexis
s = mqtt.serveur(0)                          && port libre ; mqtt.serveur(1883)
c = mqtt.connecter("127.0.0.1", s:port(), {id = "capteur", ;
                   testament = {sujet = "maison/capteur/etat", message = "hors ligne", retenu = vrai}})
c:abonner("maison/+/temperature", 1, @RECU)
c:publier("maison/salon/temperature", "21.5", {qos = 1, retenu = vrai})
c:attendre(0.5)                              && dans une fenêtre : c:traiter() par une minuterie
? s:statistiques().reçus, mqtt.correspond("maison/#", "maison/salon/lampe")
c:déconnecter()

procédure RECU(m)
  ? m.sujet, "=", m.message, "(QoS " + m.qos + ")"
retourner
```

Les attentes réseau libèrent l'interpréteur : les fenêtres restent réactives.
Un client se connecte aussi à un serveur externe (Mosquitto, EMQX, HiveMQ…),
en TLS avec `{tls = vrai}` (port 8883). L'exemple `exemples/mqtt` (« maison
connectée ») fait dialoguer capteurs, lampes, thermostat et tableau de bord à
travers le serveur intégré, ou à travers un serveur externe passé en argument.

### 7.4 Documents et recherche documentaire (RAG) : le paquet `document`

Le paquet `document`, en Nim pur, extrait le texte des documents et prépare
leur exploitation par une recherche plein texte ou un modèle de langage :

- **lecture** : PDF (objets et flux compressés, polices ToUnicode, encodages,
  polices composites ; ni pages scannées ni PDF chiffrés), HTML (contenu
  principal, sans scripts ni menus ; titre, liens), Markdown, texte, DOCX, ODT,
  PPTX, EPUB ; langue probable, nombre de mots ;
- **découpage** en passages qui se recouvrent, coupés entre paragraphes ou
  phrases ; **phrases** ; **mots** sans les mots vides ; clef de comparaison
  sans accents ni pluriel ;
- **mots-clés** (mots et expressions caractéristiques) et **carte des
  concepts** d'un ensemble de passages : concepts pondérés (TF-IDF équilibré
  entre documents) reliés par leurs cooccurrences, et **disposition** du graphe
  par forces, qui garde les positions connues ;
- **extraits** : phrases les plus proches d'une question, avec leur source.

```lexis
d = document.lire("rapport.pdf")
? d.titre, d.pages, d.langue, d.mots
passages = document.découper(d.texte, {taille = 900, chevauchement = 150})
pour chaque k dans document.motsclés(d.texte, 8)
  ? k.terme, k.nombre
suivant
c = document.concepts({{texte = d.texte, source = "rapport.pdf"}}, {max = 20})
? #c.concepts, #c.liens
pour chaque e dans document.extraits(d.texte, "Quel est le budget ?", 3)
  ? e.phrase
suivant
```


### 7.5 Contraintes et optimisation : le paquet `wdreka`

Le paquet `wdreka` intègre le solveur **CP-SAT** de wdreka (propagation, apprentissage
de clauses paresseux, recherche VSIDS avec redémarrages), écrit en Nim pur. Un modèle
s'écrit dans le langage **NCP** de wdreka : variables entières ou booléennes,
tableaux, `forall`, contraintes globales (`alldifferent`, `cumulative`,
`disjunctive`, `table`, `circuit`, `count`, `sum`…), puis
`solve satisfy`, `minimize`, `maximize` ou `all`. Le programme Lexis+ construit le
texte du modèle à partir de ses données, le résout et lit les valeurs trouvées.

```lexis
m = wdreka.modèle([[
  var x : 0..10;
  var y : 0..10;
  constraint x + 2 * y <= 14;
  constraint 3 * x - y >= 0;
  solve maximize 3 * x + 4 * y;
]])
r = m:résoudre({délai = 5})
? r.statut, r.objectif, m:valeur("x"), m:valeur("y")
```

La résolution libère l'interpréteur : une minuterie peut suivre `m:progression()`
et un bouton appeler `m:arrêter()` ; la procédure `solution` de `m:résoudre` reçoit
chaque solution améliorante. `m:vrais(nom)` donne directement les coordonnées des
éléments vrais d'un tableau booléen, la forme la plus efficace pour les problèmes
d'affectation (« la séance s commence au créneau t », « l'élève e va en classe k »).

L'exemple `exemples/etablissement` est une application de **gestion d'un
établissement scolaire** (base DuckDB, données d'un collège fictif) qui enchaîne
quatre modèles wdreka :

- **répartition des élèves** dans les classes de chaque niveau : effectifs, filles
  et garçons, profils fort / moyen / faible équilibrés, élèves à séparer, affinités
  respectées autant que possible, options regroupées ou réparties ;
- **services des enseignants** : chaque cours (classe ou groupe d'option) reçoit un
  enseignant compétent pour la matière et le niveau, dans la limite de son service
  et des heures d'une même classe ;
- **emploi du temps** de la semaine type : volumes horaires par niveau et par
  classe, groupes d'options en barrette, indisponibilités des enseignants,
  fermetures, limites par jour, capacité des salles par profil d'équipement ;
- **salles** : places, équipements exigés par matière (matrice), salle attitrée de
  la classe, salles en préparation ou en travaux.

Le calendrier projette ensuite la semaine type sur l'année (jours ouvrables,
vacances par niveau, classe ou enseignant, absences, travaux) ; les plannings des
classes, enseignants et salles se consultent par semaine type ou par date, et une
séance peut être épinglée ou déplacée à la main avec contrôle des conflits.

### 7.6 Piloter un périphérique : les paquets `usb` et `trame`

Le paquet `usb` donne accès aux périphériques USB par **libusb-1.0**, chargée
à la demande. Il sert à écrire un pilote « en espace utilisateur » directement
en Lexis+ : lister et ouvrir un périphérique, puis faire des transferts de
contrôle, bulk et d'interruption. Les transferts libèrent l'interpréteur, si
bien que l'interface reste réactive pendant les attentes. `p:tracer(fichier)`
journalise chaque transfert, par exemple pour comparer avec une capture faite
sous le pilote du fabricant. Les nombres hexadécimaux (`0x83`) et les
opérations bit à bit du paquet `binaire` (`et`, `ou`, `décaler`, `masquer`…)
simplifient l'écriture des registres.

```lexis
p = usb.ouvrir(0x04a9, 0x190e)                       && nul s'il est absent
r = p:contrôle(0xc0, 0x04, 0x8e, 0x22 + binaire.décaler(0x06, 8), 2)
? "registre 0x06 :", binaire.octet(r, 1), "accusé :", binaire.octet(r, 2)
p:contrôle(0x40, 0x04, 0x83, 0, binaire.depuisoctets({0x0f, 0x01}))
d = p:lire(0x81, 61424)                               && bulk entrant
```

Le paquet `trame` traite les images de 8 ou 16 bits :

- assemblage des lignes reçues, y compris les lignes R, G, B séparées d'un
  capteur CIS ;
- recadrage, mise à l'échelle, niveaux, gris, trait et rotation ;
- enregistrement en PNG, JPEG, TIFF ou PDF (une page ou plusieurs).

`t:capter` simule le capteur d'un scanner qui lirait une image : il permet de
mettre un pilote au point sans le matériel.


### 7.7 Ports série : le paquet `série`

Le paquet `série` ouvre les ports série du système : adaptateurs USB-série (CH340,
CP210x, FTDI), cartes USB « ACM » (Arduino), ports COM de Windows. Il sert à piloter
un graveur laser ou une CNC sous GRBL, une imprimante 3D, un modem, un instrument…
Le port est ouvert en mode brut, sans contrôle de flux ; la lecture ne bloque pas par
défaut, ce qui permet de l'appeler depuis une minuterie de l'interface. Avec un délai,
l'attente libère l'interpréteur.

```lexis
pour chaque p dans série.ports()
  ? p.chemin, p.description          && /dev/ttyUSB0  USB-série CH340
suivant
s = série.ouvrir("/dev/ttyUSB0", 115200)   && "COM3" sous Windows
s:écrire("$I" + car(10))
? s:lire(4096, 500)                        && au plus 500 ms d'attente
s:fermer()
```

Sous Linux, l'utilisateur doit appartenir au groupe `dialout` ; un port déjà ouvert
par un autre programme est signalé par une erreur explicite. L'application
`laser/` (Laser Lexis+, pilotage d'un graveur GRBL) en est un exemple complet.

### 7.8 Gestion de la gestuelle : le paquet  `vision` 

| Paquet | Rôle |
| --- | --- |
| `vision` | caméra (SDL3), détection des mains (MediaPipe Hands en ONNX, ONNX Runtime), dessin sur une image |

Ce paquet Nim donne à Lexis+ une caméra et la détection des mains, **sans Python ni OpenCV**.

- **Caméra** : l'API caméra de SDL3, chargée à l'exécution depuis la bibliothèque SDL3 de
  l'interface.
- **Réseaux de neurones** : ONNX Runtime, par son API C, chargé à l'exécution, sans en-tête ni
  édition de liens.
- **Détection des mains** : le pipeline de MediaPipe Hands, écrit en Nim. Il comprend le
  détecteur de paume, le recadrage tourné, le modèle de la main et le suivi d'une image à
  l'autre.
- **Dessin** : traits et cercles lissés, polygones, et texte accentué avec une petite police
  intégrée.

#### Fichiers

| Fichier | Rôle |
| --- | --- |
| `src/paquets/pkg_vision.nim` | le paquet : API Lexis+, fil de capture |
| `src/paquets/vision/ort.nim` | ONNX Runtime (API C, table OrtApi, version 16) |
| `src/paquets/vision/mains.nim` | détecteur de paume, modèle de la main, suivi |
| `src/paquets/vision/camera.nim` | caméra SDL3 |
| `src/paquets/vision/trace.nim` | dessin sur une image RVB |
| `src/paquets/vision/police.nim` | police intégrée, produite par `police_vision.py` |
| `src/paquets/vision/vision_reference.py` | le même pipeline en Python (onnxruntime), pour vérifier |
| `src/paquets/tous.nim`, `tous_sans_interface.nim` | ajout de `pkg_vision` (une ligne chacun) |

#### À l'exécution

- **ONNX Runtime** : à prendre sur <https://github.com/microsoft/onnxruntime/releases>.
  - Linux : `libonnxruntime.so.<version>`, à copier dans `linOS/`. Le nom versionné est
    reconnu.
  - macOS : `libonnxruntime.<version>.dylib`, à copier dans `macOS/`.
  - Windows : `onnxruntime.dll`, à copier dans `winOS/`.

  On peut aussi indiquer son chemin avec la variable `WDLEXIS_ONNXRUNTIME`.
- **Modèles** : `palm_detection_barracuda.onnx` et `hand_landmark.onnx` (Apache 2.0), dans le
  dossier `modeles/` de l'archive `mains_lexis`.

#### Vérifications faites

- **API C d'ONNX Runtime.** Testée sur ONNX Runtime 1.29 : mêmes sorties que Python sur la
  même entrée.
- **Pipeline.** Comparé au prototype `vision_reference.py` sur trois photos de mains : mêmes
  points, au dixième de pixel près.
- **Fil de capture.** Essayé sur un dossier de 90 images en mouvement, sans perte. Il tient
  environ 33 ms par vue sur 2 cœurs, image annotée comprise. Le côté de la main est stable,
  avec et sans miroir.
- **Tests de la bibliothèque `mains`.** Les 40 tests passent, dont ceux du moteur natif : sur
  une image unie, sur un dossier d'images, et sur trois photos (détection et côté de la main).

**Non essayé** : la caméra elle-même. Aucune caméra n'était disponible ; le code suit l'API
caméra de SDL 3.2. Rien n'a été essayé sous macOS ni sous Windows.

## 8. L'atelier

L'atelier ouvre **deux fenêtres** :

- la **fenêtre d'outils**, à gauche, avec trois pages :
  - **Projet** : les fichiers du dossier du projet (clic : ouvrir ;
    double-clic sur un `form_*.prg` ou un `etat_*.prg` : son concepteur) ;
  - **Structure** : les entités du fichier édité, en arbre — procédures et
    fonctions (avec leurs variables locales), variables globales ; clic : aller
    à la ligne (et au nœud dans la fenêtre Blueprint quand elle montre ce fichier) ;
  - **Référence** : un champ de **recherche** (tous les mots saisis, dans le nom,
    le paquet ou la description, sans tenir compte des accents ; résultats
    dépliés), l'arbre des paquets et de leurs fonctions **par ordre alphabétique**
    en haut, la fiche Markdown de l'élément sélectionné en bas, séparés par un
    **séparateur horizontal** que l'on fait glisser ;

  fermée, elle se rouvre par *Affichage > Projet - Structure - ... : afficher / masquer* (ou *fenêtre dédiée*) ;
- la **fenêtre principale** : menus, barre d'outils, **un onglet par document
  ouvert**, puis les panneaux Problèmes, Console, Variables et Pile d'appels.
  L'onglet indique le nom du document et, par une **pastille de couleur**, sa
  nature :

  | Pastille | Document | Clic sur la pastille |
  | --- | --- | --- |
  | rouge | code Lexis+ (`.prg`) | ouvre le code dans la **fenêtre Blueprint** (chapitre 8.6) |
  | orange | formulaire (`form_*.prg`) | ouvre le concepteur de formulaires |
  | jaune | état (`etat_*.prg`) | ouvre l'éditeur d'états |
  | grise | autre texte (`.md`, `.json`, `.sql`...) | — |

| Touche | Action |
| --- | --- |
| Ctrl+R | exécuter (sans débogueur, plus rapide) |
| F5 | déboguer (s'arrête aux points d'arrêt) / continuer |
| F9, clic dans la marge | point d'arrêt |
| F11 / F10 / Maj+F11 | pas à pas / pas principal / sortir de la procédure |
| Maj+F5 | arrêter |
| Ctrl+Espace | complétion |
| Ctrl+B | commenter / décommenter (`&&`) |
| F12 ou Ctrl+clic | aller à la définition (procédure, variable locale ou globale, paramètre) |
| Maj+F12 | lister les usages du symbole (page **Usages**) |
| Ctrl+Maj+F | formater le document (conventions du projet) |
| Ctrl+T | lancer les tests unitaires (page **Tests**) |
| Ctrl++ / Ctrl+- / Ctrl+0 | agrandir / réduire la police / taille par défaut (aussi *Affichage*) |

- **Taille de la police** : *Affichage > Agrandir la police*, *Réduire la
  police* et *Taille de police par défaut* agissent sur l'éditeur et sur
  toute l'interface (menus, listes, console) ; le réglage est mémorisé.

- **Analyse en continu** : erreurs de syntaxe (le vrai analyseur de
  l'interpréteur), appels de procédures inconnues, variables non déclarées dans
  les procédures, **collisions de noms** et **types déclarés** (voir
  ci-dessous). Onglet **Problèmes** ; double-clic pour aller à la ligne.
  *Affichage > Signaler les collisions de noms* et *Contrôler les types
  déclarés* activent ou coupent ces deux contrôles.
  Une **info** invite aussi à déclarer le type des locales qui restent entières
  ou décimales (chapitre 3.2, types déduits).
- **Infobulles** : le survol d'un nom affiche sa définition — signature et
  commentaires d'une procédure (et son fichier), type (déclaré, ou déduit de sa
  valeur initiale) et portée d'une variable,
  documentation d'une fonction intégrée ou d'une fonction de paquet
  (`binaire.oux`) ; sur un problème signalé, son message.
- **Aller à la définition** (F12, Ctrl+clic) et **usages** (Maj+F12) : résolution
  comme l'interpréteur — une variable déclarée dans la procédure est locale, tout
  autre nom est global (variable, procédure) ; les usages couvrent tous les
  fichiers du projet et les documents ouverts non enregistrés. Page **Usages** :
  fichier, ligne, genre (déclaration, appel, lecture, affectation, référence
  `@NOM`) et code ; clic pour y aller.
- **Structure** : les procédures, fonctions et variables du fichier.
- **Référence** : toutes les fonctions intégrées et les paquets ; double-clic pour
  insérer l'appel (dans la fenêtre Blueprint, la palette des entités propose
  les mêmes fonctions, à glisser sur le graphe).
- **Diagramme de structure** dans la marge : procédures, `si`, boucles,
  `faire cas`, `essayer`.
- **Console** : sortie du programme ; la ligne de saisie répond à `saisir()` et
  `es.lire()`.
- En pause : ligne courante surlignée, **Variables** (paramètres, locales,
  globales et zone de base de données courante), **Pile d'appels** (cliquer un
  niveau affiche ses variables).
- **Contenu des tables en pause** : dans la page Variables, une table est
  marquée `▸` ; double-clic pour voir ses entrées (partie liste `[1]`, `[2]`…
  puis clefs), et ainsi de suite dans les tables imbriquées (le chemin
  `config › valeurs` est rappelé sous la liste). Une entrée choisie se modifie
  dans le champ du bas (Entrée) : même type que l'ancienne valeur, ou un
  littéral pour en changer — `12`, `1.5`, `"texte"`, `vrai`, `faux`, `nul`,
  `{}` (table vide). Boutons : **Remonter** (table parente, puis variables),
  **Ajouter** une entrée (clef : nombre, nom, ou `"texte exact"`), **Supprimer**
  l'entrée choisie. Le programme reprend avec les valeurs modifiées.
- Les documents ouverts sont exécutés tels qu'à l'écran, même non enregistrés.
- *Fichier > Exporter le projet (archive)…* : le projet en `.zip` ou `.tar.gz`
  (dossier de tête au nom du projet ; sans fichiers cachés, session ni dossier
  `distribution`, mais avec les réglages de génération) ; *Importer un projet
  (archive)…* l'extrait dans le dossier choisi (sans écraser un projet
  existant) puis l'ouvre.

#### Collisions de noms

Lexis+ ne distingue pas les majuscules des minuscules et résout un nom non local
dans l'ordre : variable globale, procédure, paquet. Le vérificateur signale :

| Cas | Exemple | Gravité |
| --- | --- | --- |
| même variable écrite avec des casses ou des accents différents | `S = 1` puis `s = s + 1` ; `durée = 1` puis `? duree` | avertissement |
| variable qui porte le nom d'une procédure du projet | `locale calcul` et `procédure CALCUL` | avertissement |
| variable qui masque un paquet | `ES = ...`, `fichier = 3` (`fichier.lire` ne marche plus) | avertissement |
| variable qui porte le nom d'une fonction intégrée | `locale code`, `car = ...` | info |
| locale ou paramètre qui masque une globale du projet | `procédure AIDE(total)` avec `TOTAL` global | info |
| procédure qui remplace une fonction intégrée ou masque un paquet | `procédure MIN(a, b)` | avertissement |
| procédure définie deux fois | dans le même fichier (la dernière l'emporte) ; dans deux fichiers (erreur au chargement) | avertissement / erreur |

Ces contrôles s'appliquent aussi à `lexis.vérifier` (options `collisions` et
`types`), à `wdlexisrt --verifier` et au serveur LSP.

#### Formateur de code

*Édition > Formater le document* (Ctrl+Maj+F) réindente les blocs, normalise
les espaces (`a = b`, `x += 1`, `a + b`, `f(a, b)`, `? x`) et retire les espaces
de fin de ligne ; Ctrl+Z annule. Les chaînes longues `[[ … ]]` ne sont jamais
modifiées, les lignes de suite (`;` en fin de ligne, parenthèses ouvertes)
gardent leur alignement, et le résultat est refusé s'il n'était plus
syntaxiquement correct. Les **conventions** du projet sont dans son fichier
`.lexisformat` (*Édition > Conventions de formatage du projet…* le crée) :

```
indentation = 2                  espaces par niveau
tabulations = non
corps_procedure = indente        indente | colonne0
retour_final = conserver         « retourner » final en colonne 0 gardé
espaces_operateurs = oui
espace_apres_virgule = oui
lignes_vides_max = 1
ligne_vide_avant_procedure = oui
noms_procedures = conserver      conserver | majuscules | minuscules
casse_variables = conserver      conserver | declaration (orthographe de la déclaration)
cas_indentes = oui               « cas » indentés sous « faire cas »
fin_de_fichier = oui
accents = conserver              conserver | accentuer (procédure, à, jusqu'à, système…)
```

En ligne de commande : `wdlexisrt --formater [--ecrire] fichier.prg|dossier…`
(sans `--ecrire`, le résultat est écrit sur la sortie standard).

*Édition > Accentuer le document* et `wdlexisrt --accentuer [--ecrire] fichier.prg|dossier…`
écrivent les mots-clés et les noms connus avec leurs accents (`procedure` → `procédure`,
`pour i = 1 a 3` → `pour i = 1 à 3`, `jusqua` → `jusqu'à`, `systeme.executer` →
`système.exécuter`, `inserer` → `insérer`…) sans rien changer d'autre : chaînes et
commentaires sont laissés tels quels, et le sens du programme ne change pas, puisque
Lexis+ ne distingue pas les accents.

#### Tests unitaires

Les fichiers `test_*.prg`, `*_test.prg` ou placés dans un dossier `tests/`
contiennent des procédures `TEST_…` qui utilisent les assertions du paquet
`test` (chapitre 11) :

```lexis
&& tests/test_calcul.prg
procédure TEST_ADDITION()
  test.égal(ADDITIONNER(2, 3), 5)

procédure TEST_DIVISION_PAR_ZERO()
  locale m = test.erreur(@DIVISER, 1, 0)
  test.contient(m, "zéro")
```

*Exécuter > Lancer les tests* (Ctrl+T), ou *Lancer les tests du fichier
courant* : chaque fichier de test s'exécute dans un interpréteur neuf, avec
les procédures des autres fichiers du projet (sans leur programme principal) ;
ses instructions en tête servent de préparation, `AVANT_TEST` et `APRES_TEST`
encadrent chaque test. Page **Tests** : résultat (réussi, échec, erreur,
ignoré), durée, nombre d'assertions et message ; double-clic : va à l'échec
(ou au test). Les fichiers de test ne sont pas chargés quand on exécute le
programme. En ligne de commande : `wdlexisrt --tests [dossier|fichier]
[--filtre nom] [--json]` (code de retour 1 si un test échoue).

#### Profileur

*Exécuter > Profiler le programme* exécute le programme en mesurant : page
**Profil**, à gauche les procédures (appels, temps total — procédures
appelées comprises —, temps propre, part du temps, tables créées), à droite
les lignes les plus coûteuses (temps propre, passages, code) ; en tête, la
durée et la mémoire résidente du processus (départ, fin, pic) ; double-clic
pour aller au code. Sans l'atelier : `wdlexisrt --profil programme.prg`
(rapport sur la sortie d'erreur), ou le paquet `profileur` dans le programme.

#### Git

Menu **Git** (le dossier du projet doit être un dépôt ; `git` installé) :
*Statut du dépôt* (page **Git**), *Comparer le fichier / le projet avec la
dernière validation* (document en lecture seule), *Annotations du fichier
(blame)*, *Historique du fichier*, *Fusionner une branche…* (les fichiers en
conflit sont listés et le premier est ouvert), *Conflits : garder la version
locale / la version fusionnée / les deux* (traite les marques `<<<<<<<`,
`=======`, `>>>>>>>` du document actif), *Abandonner la fusion*, *Valider
(commit)…*.

#### Serveur LSP (VS Code, Neovim, JetBrains, Zed, Helix…)

`wdlexisrt --lsp` est un serveur Language Server Protocol (entrée et sortie
standard) : diagnostics (syntaxe, appels inconnus, collisions, types),
infobulles, complétion (`.` et `:` proposent les fonctions du paquet et les
méthodes), aide à la signature, aller à la définition, usages, renommage
(procédures, variables globales et locales du projet), symboles du document et
de l'espace de travail, formatage (`.lexisformat`). Déclarer dans l'éditeur la
commande `wdlexisrt --lsp` pour les fichiers `*.prg` ; exemple pour Neovim :

```lua
vim.filetype.add({ extension = { prg = "lexis" } })
vim.lsp.start({ name = "lexis", cmd = { "wdlexisrt", "--lsp" },
                root_dir = vim.fs.root(0, { "principal.prg", ".git" }) })
```

### 8.1 Générer une application (Zig embarqué)

*Exécuter > Générer l'application…* transforme le projet en application
autonome pour Linux, macOS et Windows, depuis n'importe lequel de ces systèmes.
Aucun outil n'est à installer : wdlexis+ embarque le compilateur **Zig**
(dossiers `linZG/`, `macZG/`, `winZG/`) et le **runtime Lexis+ déjà transpilé
en C** pour chaque cible (dossier `rtc/`).

**Onglet Projet**

| Option | Valeurs |
| --- | --- |
| Type d'application | **Console**, **Graphique**, **Service**, **Bibliothèque Lexis+** (fichier `.lxb` chargé par `paquet("nom")`), **Bibliothèque OS (.so/.dylib/.dll)** (pour C, Python, C#…). Si le projet utilise le paquet `interface`, seuls *Graphique* et *Bibliothèque Lexis+* sont possibles. Pour une bibliothèque Lexis+, les cibles, la distribution et les bibliothèques sont sans objet (grisées). |
| Icône de l'application | (type *Graphique*) une image PNG, JPEG, BMP, GIF ou TGA ; le cadre carré choisit la partie retenue (glisser le cadre, molette ou poignée du coin pour la taille, flèches du clavier). |
| Générer un exécutable pour | Linux x64, Linux arm64, macOS x64, macOS Mx (Apple Silicon), Windows x64, Windows arm64. |
| Distribution | *Fichiers dans un dossier* ou *Archive* : `.zip` pour Windows, `.tar.gz` pour Linux et macOS, rangée dans le dossier `distribution/` du projet. |
| Intégrer les bibliothèques requises | copie dans la distribution le dossier `linOS/`, `macOS/` ou `winOS/` de wdlexis+ (selon la cible ; un sous-dossier `x64/` ou `arm64/` est préféré s'il existe), les bibliothèques posées à côté de l'exécutable de wdlexis+ et les polices (archive `ttf.7z` si elle existe, sinon dossier `ttf/`). Une bibliothèque d'une autre architecture que la cible est signalée en orange. |

**[Sauver]** enregistre ces choix dans le projet (`.wdlexis/application.ini`) ;
**[Annuler]** ferme la boîte ; **[Compiler]** lance la génération : l'onglet
**Détails** devient accessible et s'affiche, les options de l'onglet *Projet*
sont grisées, ainsi que [Sauver] et [Compiler]. Au-dessus des boutons, le
libellé de l'étape en cours, la jauge et le temps écoulé. [Annuler] interrompt
alors la compilation (les processus de Zig sont arrêtés) et ferme la boîte ; la
compilation terminée, il devient [Fermer].

**Onglet Détails** : les commandes lancées et leurs retours, dans une zone de
type shell (retour à la ligne automatique, ascenseur ; Ctrl+C ou clic droit
copie tout le journal). Libellés d'étape en **jaune**, messages en blanc,
avertissements en **orange**, erreurs en **rouge**, fin de chaque étape en
**vert** avec sa durée entre crochets, puis « Génération terminée [durée
totale] ». Une erreur arrête la génération sans fermer la boîte.

**Étapes, pour chaque cible**

1. *Transpilation du projet en C* : `projet.c` contient l'**arbre syntaxique**
   de chaque fichier `.prg` (déjà analysé par wdlexis+ : ni le texte des sources,
   ni les commentaires, ni la mise en forme ne sont dans l'exécutable, et le
   programme démarre sans analyse syntaxique), le type d'application et le point
   d'entrée. L'ensemble est **embrouillé avec une graine tirée au hasard à chaque
   génération** (et pour chaque cible) : deux générations du même projet ne
   donnent pas les mêmes octets. C'est un masquage, pas un chiffrement. Le
   runtime vérifie que l'arbre vient de sa version de Lexis+ ; il lit toujours les
   applications générées avant ce format (sources embrouillées).
2. *Compilation C par Zig* : le runtime (`rtc/`) et `projet.c`, en parallèle.
   Les objets du runtime sont gardés en cache (dossier de cache de
   l'utilisateur, `wdlexis/obj`) : les générations suivantes ne recompilent que
   `projet.c` et ne prennent que quelques secondes. La toute première
   génération pour Windows est plus longue : Zig prépare une fois pour toutes les
   bibliothèques C de la cible.
3. *Icône Windows* (`.ico` lié à l'exécutable).
4. *Édition des liens*.
5. *Distribution* : exécutable (paquet `.app` avec icône `.icns` pour une
   application graphique macOS ; `.png` et `.desktop` sous Linux), autres
   fichiers du projet (pages, données...), bibliothèques, `LICENCES/`,
   `LISEZMOI.txt`.

**Selon le type**

- *Console* : exécutable en ligne de commande ; `système.args` reçoit les
  arguments.
- *Graphique* : sous Windows, pas de fenêtre de console (les erreurs
  s'affichent dans une boîte de message) ; sous macOS, un paquet `.app`.
- *Service* : arrêt propre sur demande du système (SIGTERM sous Linux et macOS,
  gestionnaire de services Windows : le drapeau d'arrêt est levé, comme le bouton
  *Arrêter* de l'atelier). Fichiers fournis : unité systemd
  (`installer-service.sh`), LaunchDaemon (`installer-service.sh`), ou
  `installer-service.cmd` (`sc create`) ; sous Windows, les sorties du programme
  vont dans `<nom>.log`.
- *Bibliothèque Lexis+* : un seul fichier `distribution/lib/<nom>.lxb`, valable
  pour tous les systèmes (arbre syntaxique embrouillé, graine propre à chaque
  génération ; ni Zig ni runtime C). Copiez-le dans le dossier `lib/` du projet
  qui s'en sert :

  ```lexis
  malib = paquet("malib")          && lib/malib.lxb
  ? malib.CARRE(12)                 && 144
  ```

  `paquet("nom")`, quand aucun paquet intégré ne porte ce nom, cherche `<nom>.lxb`
  dans le dossier `lib/` du programme (en développement : celui du projet ; dans
  une application générée : à côté de l'exécutable, ou dans
  `Contents/Resources/lib` d'une application graphique macOS, là où la génération
  copie le dossier `lib/` du projet), puis dans `lib/` à côté de l'exécutable.
  La table renvoyée a pour champs les procédures et fonctions de la bibliothèque.
  Celles-ci s'appellent entre elles par leur nom, avant celles du programme :
  deux bibliothèques, ou une bibliothèque et le programme, peuvent avoir des
  procédures de même nom. Les variables globales sont partagées. Les
  instructions en tête du fichier principal de la bibliothèque s'exécutent au
  premier `paquet("nom")` (initialisation) ; les appels suivants renvoient la même
  table. La génération d'une application signale chaque `paquet("nom")` sans
  paquet intégré ni `lib/<nom>.lxb` dans le projet.
- *Bibliothèque OS (.so/.dylib/.dll)* : `lib<nom>.so`, `lib<nom>.dylib` ou `<nom>.dll` et l'en-tête
  `<nom>.h`. Les procédures du projet s'appellent par leur nom, arguments et
  résultat en JSON :

  ```c
  #include "monprojet.h"
  char *r = wdlexis_appeler("CARRE", "[12]");   /* "144" ; NULL en cas d'erreur */
  if (r == NULL) puts(wdlexis_derniere_erreur());
  wdlexis_liberer(r);
  wdlexis_terminer();
  ```

  `wdlexis_initialiser()` (facultatif, appelé sinon au premier appel) exécute les
  instructions en tête du fichier principal. Voir ci-dessous les exemples en C,
  Zig, Nim, Python, Go, Java et C#.

#### Exemple complet : la bibliothèque `geometrie`

Le même projet sert aux deux types de bibliothèque. Ses paramètres typés sont
vérifiés à chaque appel, qu'il vienne d'un programme Lexis+ ou d'un autre
langage.

```lexis
&& geometrie/principal.prg
&& En tête : initialisation (exécutée au premier appel).
version_geometrie = "1.0"

fonction SURFACE(largeur : nombre, hauteur : nombre) : nombre
retourner largeur * hauteur

fonction CERCLE(rayon : nombre) : table
retourner {perimetre = 2 * pi() * rayon, surface = pi() * rayon ^ 2}

fonction SALUER(nom : chaine) : chaine
retourner "Bonjour " + nom + " !"

fonction TOTAL(valeurs : table) : nombre
  locale s : decimal = 0.0
  pour chaque v dans valeurs
    s = s + v
  suivant
retourner s

fonction VERSION() : chaine
retourner version_geometrie

fonction ETIQUETTE(article : table) : chaine
  && clefs reçues telles quelles du JSON : article["nom"] (article.nom lit la clef NOM)
retourner article["nom"] + " : " + chaine(article["prix"]) + " €"
```

**En bibliothèque Lexis+** (`wdlexisgen geometrie --type=bibliotheque-lexis`,
puis `distribution/lib/geometrie.lxb` copié dans `lib/` du projet appelant) :

```lexis
locale geo = paquet("geometrie")          && charge, initialise, renvoie ses fonctions
? geo.surface(3, 4.5)                     && 13.5
locale c = geo.cercle(2)
? arrondi(c.surface, 2), arrondi(c.perimetre, 2)   && 12.57 12.57
? geo.saluer("Ada")                       && Bonjour Ada !
? geo.total({1, 2, 3.5}), geo.version()   && 6.5 1.0
essayer
  ? geo.saluer(42)
capturer e
  ? "erreur :", e   && type incorrect pour le paramètre « nom » de saluer : attendu chaine, reçu entier (42)
finessayer
pour chaque b dans bibliotheques()        && bibliothèques .lxb disponibles (nom, chemin, icone)
  ? b.nom, b.chemin
suivant
? paquet("geometrie") = geo               && vrai : chargée une seule fois
```

**En bibliothèque OS** (`wdlexisgen geometrie --type=bibliotheque`) : la
distribution contient `libgeometrie.so` (Linux), `libgeometrie.dylib` (macOS)
ou `geometrie.dll` (Windows) et `geometrie.h`.

| Fonction C | Rôle |
| --- | --- |
| `int wdlexis_initialiser(void)` | facultatif : exécute l'en-tête de `principal.prg` ; 0 = succès |
| `char *wdlexis_appeler(const char *procedure, const char *arguments_json)` | appelle une procédure ; résultat JSON à libérer, `NULL` en cas d'erreur |
| `void wdlexis_liberer(char *resultat)` | libère un résultat de `wdlexis_appeler` |
| `const char *wdlexis_derniere_erreur(void)` | message de la dernière erreur (fichier, ligne, texte) |
| `void wdlexis_terminer(void)` | libère l'interpréteur |
| `const char *wdlexis_version(void)` | version de Lexis+ de la bibliothèque |

Règles de l'échange :

- les arguments forment **un tableau JSON** : `[3, 4.5]` ; une liste passée en
  argument est un seul élément : `[[1, 2, 3.5]]` ; un objet JSON devient une
  table ;
- le nom de la procédure ignore majuscules et accents (`"saluer"`,
  `"SALUER"`) ;
- le résultat est du JSON : nombre, chaîne entre guillemets, `null`, liste ou
  objet ; les clefs d'une table produite par Lexis+ reviennent **en
  majuscules** (`{"PERIMETRE":…,"SURFACE":…}`) ;
- les clefs d'un objet reçu arrivent telles quelles : lisez-les avec
  `article["nom"]` (`article.nom` lit la clef `NOM`) ;
- une erreur (type de paramètre, procédure inconnue, erreur d'exécution) renvoie
  `NULL` : `wdlexis_derniere_erreur()` donne le message ;
- les appels sont sérialisés (un à la fois) : la bibliothèque peut être appelée
  depuis plusieurs fils, sans parallélisme.

Sortie commune des exemples (ici le programme C) :

```text
surface[3, 4.5] = 13.5
cercle[2] = {"PERIMETRE":12.566370614359172,"SURFACE":12.566370614359172}
saluer["Ada"] = "Bonjour Ada !"
total[[1, 2, 3.5]] = 6.5
etiquette[{"nom": "Stylo", "prix": 2.5}] = "Stylo : 2.5 €"
SALUER : erreur : …/principal.prg:11: type incorrect pour le paramètre « nom » de saluer : attendu chaine, reçu entier (42)
inconnue : erreur : procédure inconnue : inconnue
```

**C** (`cc appel.c -I. -L. -lgeometrie -Wl,-rpath,'$ORIGIN' -o appel`) :

```c
#include <stdio.h>
#include "geometrie.h"

static void montrer(const char *proc, const char *args) {
  char *r = wdlexis_appeler(proc, args);          /* résultat JSON, ou NULL */
  if (r == NULL) {
    printf("%s : erreur : %s\n", proc, wdlexis_derniere_erreur());
    return;
  }
  printf("%s%s = %s\n", proc, args, r);
  wdlexis_liberer(r);                              /* chaîne allouée par la bibliothèque */
}

int main(void) {
  if (wdlexis_initialiser() != 0) {                /* facultatif : en-tête de principal.prg */
    fprintf(stderr, "%s\n", wdlexis_derniere_erreur());
    return 1;
  }
  montrer("surface", "[3, 4.5]");
  montrer("cercle", "[2]");
  montrer("saluer", "[\"Ada\"]");
  montrer("total", "[[1, 2, 3.5]]");               /* une liste = un seul argument */
  montrer("etiquette", "[{\"nom\": \"Stylo\", \"prix\": 2.5}]");
  montrer("SALUER", "[42]");                       /* erreur de type, interceptée */
  montrer("inconnue", "[]");
  wdlexis_terminer();
  return 0;
}
```

**Zig** (`zig build-exe appel.zig -lc -L. -lgeometrie -rpath '$ORIGIN'`) :

```zig
const std = @import("std");

extern fn wdlexis_appeler(procedure: [*:0]const u8, args: [*:0]const u8) ?[*:0]u8;
extern fn wdlexis_liberer(r: [*:0]u8) void;
extern fn wdlexis_derniere_erreur() [*:0]const u8;
extern fn wdlexis_terminer() void;

fn montrer(procedure: [*:0]const u8, args: [*:0]const u8) void {
    if (wdlexis_appeler(procedure, args)) |r| {
        defer wdlexis_liberer(r);
        std.debug.print("{s}{s} = {s}\n", .{ procedure, args, r });
    } else {
        std.debug.print("{s} : erreur : {s}\n", .{ procedure, wdlexis_derniere_erreur() });
    }
}

pub fn main() void {
    montrer("surface", "[3, 4.5]");
    montrer("cercle", "[2]");
    montrer("saluer", "[\"Ada\"]");
    montrer("total", "[[1, 2, 3.5]]");
    montrer("saluer", "[42]");
    wdlexis_terminer();
}
```

**Nim** (`nim c -r appel.nim`) :

```nim
import std/json

const lib = when defined(windows): "geometrie.dll"
            elif defined(macosx): "libgeometrie.dylib"
            else: "./libgeometrie.so"

proc wdlexis_appeler(procedure, args: cstring): cstring {.importc, dynlib: lib, cdecl.}
proc wdlexis_liberer(r: cstring) {.importc, dynlib: lib, cdecl.}
proc wdlexis_derniere_erreur(): cstring {.importc, dynlib: lib, cdecl.}
proc wdlexis_terminer() {.importc, dynlib: lib, cdecl.}

proc appeler(procedure: string, args: JsonNode): JsonNode =
  let r = wdlexis_appeler(procedure, $args)
  if r.isNil: raise newException(ValueError, $wdlexis_derniere_erreur())
  result = parseJson($r)
  wdlexis_liberer(r)

echo appeler("surface", %*[3, 4.5])                 # 13.5
echo appeler("cercle", %*[2])["SURFACE"].getFloat   # 12.566...
echo appeler("saluer", %*["Ada"]).getStr
echo appeler("total", %*[[1, 2, 3.5]])
try: discard appeler("saluer", %*[42])
except ValueError as e: echo "erreur : ", e.msg
wdlexis_terminer()
```

**Python** (module standard `ctypes`, aucune installation) :

```python
import ctypes, json, sys

nom = {"win32": "geometrie.dll", "darwin": "libgeometrie.dylib"}.get(sys.platform, "./libgeometrie.so")
lib = ctypes.CDLL(nom)
lib.wdlexis_appeler.argtypes = [ctypes.c_char_p, ctypes.c_char_p]
lib.wdlexis_appeler.restype = ctypes.c_void_p          # pointeur brut : à libérer
lib.wdlexis_liberer.argtypes = [ctypes.c_void_p]
lib.wdlexis_derniere_erreur.restype = ctypes.c_char_p

def appeler(procedure, *args):
    """Appelle une procédure Lexis+ ; arguments et résultat en JSON."""
    p = lib.wdlexis_appeler(procedure.encode(), json.dumps(args).encode())
    if not p:
        raise RuntimeError(lib.wdlexis_derniere_erreur().decode())
    try:
        return json.loads(ctypes.string_at(p).decode())
    finally:
        lib.wdlexis_liberer(p)

print(appeler("surface", 3, 4.5))              # 13.5
c = appeler("cercle", 2)                       # clefs en majuscules
print(round(c["SURFACE"], 2), round(c["PERIMETRE"], 2))
print(appeler("saluer", "Ada"))
print(appeler("total", [1, 2, 3.5]))
print(appeler("etiquette", {"nom": "Stylo", "prix": 2.5}))
try:
    appeler("saluer", 42)
except RuntimeError as e:
    print("erreur :", e)
lib.wdlexis_terminer()
```

**Go** (cgo ; `CGO_LDFLAGS="-L. -lgeometrie -Wl,-rpath,\$ORIGIN" go run appel.go`,
`geometrie.h` à côté) :

```go
package main

/*
#include <stdlib.h>
#include "geometrie.h"
*/
import "C"

import (
	"encoding/json"
	"errors"
	"fmt"
	"unsafe"
)

// appeler appelle une procédure Lexis+ : arguments et résultat en JSON.
func appeler(procedure string, args ...any) (any, error) {
	a, _ := json.Marshal(args)
	cp, ca := C.CString(procedure), C.CString(string(a))
	defer C.free(unsafe.Pointer(cp))
	defer C.free(unsafe.Pointer(ca))
	r := C.wdlexis_appeler(cp, ca)
	if r == nil {
		return nil, errors.New(C.GoString(C.wdlexis_derniere_erreur()))
	}
	defer C.wdlexis_liberer(r)
	var v any
	err := json.Unmarshal([]byte(C.GoString(r)), &v)
	return v, err
}

func main() {
	s, _ := appeler("surface", 3, 4.5)
	fmt.Println(s) // 13.5
	c, _ := appeler("cercle", 2)
	fmt.Printf("%.2f\n", c.(map[string]any)["SURFACE"])
	t, _ := appeler("saluer", "Ada")
	fmt.Println(t)
	n, _ := appeler("total", []float64{1, 2, 3.5})
	fmt.Println(n)
	if _, err := appeler("saluer", 42); err != nil {
		fmt.Println("erreur :", err)
	}
	C.wdlexis_terminer()
}
```

**Java 22+** (API *Foreign Function & Memory*, sans JNI ;
`javac Appel.java && java --enable-native-access=ALL-UNNAMED Appel`. En
Java 21, l'API est en préversion : `allocateUtf8String`/`getUtf8String` et
`--enable-preview`) :

```java
import java.lang.foreign.*;
import java.lang.invoke.MethodHandle;
import java.nio.file.Path;
import static java.lang.foreign.ValueLayout.ADDRESS;

public class Appel {
    static final Linker LINKER = Linker.nativeLinker();
    static final SymbolLookup LIB =
        SymbolLookup.libraryLookup(Path.of("./libgeometrie.so"), Arena.global());   // .dylib, .dll

    static MethodHandle fonction(String nom, FunctionDescriptor fd) {
        return LINKER.downcallHandle(LIB.find(nom).orElseThrow(), fd);
    }
    static final MethodHandle APPELER = fonction("wdlexis_appeler", FunctionDescriptor.of(ADDRESS, ADDRESS, ADDRESS));
    static final MethodHandle LIBERER = fonction("wdlexis_liberer", FunctionDescriptor.ofVoid(ADDRESS));
    static final MethodHandle ERREUR = fonction("wdlexis_derniere_erreur", FunctionDescriptor.of(ADDRESS));
    static final MethodHandle TERMINER = fonction("wdlexis_terminer", FunctionDescriptor.ofVoid());

    /** Appelle une procédure Lexis+ : arguments et résultat en JSON (texte). */
    static String appeler(String procedure, String argsJson) throws Throwable {
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment r = (MemorySegment) APPELER.invokeExact(
                arena.allocateFrom(procedure), arena.allocateFrom(argsJson));
            if (r.equals(MemorySegment.NULL)) {
                MemorySegment e = (MemorySegment) ERREUR.invokeExact();
                throw new RuntimeException(e.reinterpret(Long.MAX_VALUE).getString(0));
            }
            try {
                return r.reinterpret(Long.MAX_VALUE).getString(0);
            } finally {
                LIBERER.invokeExact(r);
            }
        }
    }

    public static void main(String[] args) throws Throwable {
        System.out.println(appeler("surface", "[3, 4.5]"));       // 13.5
        System.out.println(appeler("cercle", "[2]"));             // {"PERIMETRE":...,"SURFACE":...}
        System.out.println(appeler("saluer", "[\"Ada\"]"));       // "Bonjour Ada !"
        System.out.println(appeler("total", "[[1, 2, 3.5]]"));    // 6.5
        try {
            appeler("saluer", "[42]");
        } catch (RuntimeException e) {
            System.out.println("erreur : " + e.getMessage());
        }
        TERMINER.invokeExact();
    }
}
```

**C#** (.NET 6+, P/Invoke ; `dotnet run`, la bibliothèque à côté du
programme) :

```csharp
using System;
using System.Runtime.InteropServices;
using System.Text.Json;

static class Geometrie
{
    const string Lib = "geometrie";        // .NET ajoute lib…so / lib…dylib / ….dll

    [DllImport(Lib, CallingConvention = CallingConvention.Cdecl)]
    static extern IntPtr wdlexis_appeler([MarshalAs(UnmanagedType.LPUTF8Str)] string procedure,
                                         [MarshalAs(UnmanagedType.LPUTF8Str)] string argsJson);
    [DllImport(Lib, CallingConvention = CallingConvention.Cdecl)]
    static extern void wdlexis_liberer(IntPtr resultat);
    [DllImport(Lib, CallingConvention = CallingConvention.Cdecl)]
    static extern IntPtr wdlexis_derniere_erreur();
    [DllImport(Lib, CallingConvention = CallingConvention.Cdecl)]
    public static extern void wdlexis_terminer();

    /// Appelle une procédure Lexis+ : arguments et résultat en JSON.
    public static JsonElement Appeler(string procedure, params object[] args)
    {
        IntPtr r = wdlexis_appeler(procedure, JsonSerializer.Serialize(args));
        if (r == IntPtr.Zero)
            throw new InvalidOperationException(Marshal.PtrToStringUTF8(wdlexis_derniere_erreur()));
        try { return JsonDocument.Parse(Marshal.PtrToStringUTF8(r)!).RootElement.Clone(); }
        finally { wdlexis_liberer(r); }
    }
}

class Programme
{
    static void Main()
    {
        Console.WriteLine(Geometrie.Appeler("surface", 3, 4.5));                  // 13.5
        Console.WriteLine(Geometrie.Appeler("cercle", 2).GetProperty("SURFACE")); // 12.566…
        Console.WriteLine(Geometrie.Appeler("saluer", "Ada").GetString());
        Console.WriteLine(Geometrie.Appeler("total", new[] { 1, 2, 3.5 }));
        try { Geometrie.Appeler("saluer", 42); }
        catch (InvalidOperationException e) { Console.WriteLine("erreur : " + e.Message); }
        Geometrie.wdlexis_terminer();
    }
}
```

Sous Windows, `geometrie.dll` se pose à côté de l'exécutable appelant (Python :
`ctypes.CDLL(r".\geometrie.dll")`) ; sous macOS, `libgeometrie.dylib` se
cherche à côté (`-Wl,-rpath,@loader_path` au lieu de `$ORIGIN`).

**Paquets d'IA** : si le projet utilise `llm`, `gguf` ou `entraînement`, la
distribution contient un dossier `models/` avec pour seul contenu
`models.txt` : la liste des modèles GGUF présents dans le dossier `models/` de
wdlexis+ et, en pied, le lien vers https://huggingface.co (création d'un compte,
usage dans le cadre de la licence de chaque modèle après avoir déclaré la nature
de l'usage, accepté la licence et obtenu l'accord des propriétaires). Les
modèles eux-mêmes ne sont pas copiés.

**Nom affiché et documents** (`.wdlexis/application.ini`, à écrire à la main) :
`nom=Action!` donne le nom affiché (paquet macOS `Action!.app`, entrée `.desktop` sous
Linux), l'exécutable gardant un nom de fichier portable tiré du dossier ;
`documents=act,xyz` associe ces extensions à l'application : macOS (Info.plist,
CFBundleDocumentTypes) accepte alors le dépôt d'un tel fichier sur l'icône et l'ouverture
depuis le Finder, qui arrivent en événement `surdépôt` de la première fenêtre (même s'ils
précèdent son ouverture) ; sous Linux, l'entrée `.desktop` reçoit le fichier (`%f`) ; sous
Windows, un fichier déposé sur l'exécutable arrive en paramètre (`système.args`).

**macOS** : les exécutables pour macOS sont signés « ad hoc » par Zig. Une
application téléchargée (navigateur, messagerie) est mise en quarantaine par le
système ; `xattr -dr com.apple.quarantine MonAppli.app` la débloque. Si le
Zig du dossier `macZG` (archive téléchargée) refuse de démarrer pour la même
raison, wdlexis+ lui retire cet attribut et le signale en orange.

**En ligne de commande** : `wdlexisgen <dossier_du_projet> [--type=...]
[--cibles=linux-x64,windows-x64,...|toutes] [--archive] [--icone=image]` fait la
même chose sans interface (utile pour l'intégration continue) ; sans option, il
reprend les paramètres enregistrés par [Sauver]. Types : `--type=console`,
`graphique`, `service`, `bibliotheque-lexis` (bibliothèque Lexis+) ou
`bibliotheque` (bibliothèque OS). Avec `--journal`, la sortie est
faite pour un programme qui la suit : une ligne `J<tab>genre<tab>texte` par
message (genre : `etape`, `ok`, `final`, `commande`, `avertissement`, `erreur`,
`texte` ; `suite` pour les lignes suivantes d'un message) et
`P<tab>fraction<tab>libellé` pour la progression ; une ligne `annuler` sur son
entrée standard interrompt la génération. C'est ainsi que la boîte de l'atelier
en Lexis+ affiche le journal au fil de l'eau.

### 8.2 L'atelier écrit en Lexis+

`exemples/atelier` est l'atelier wdlexis+ réécrit en Lexis+, avec la même
disposition en deux fenêtres : à gauche la fenêtre d'outils (**Projet**,
**Structure** en arbre, **Référence** avec recherche, arbre des paquets par ordre
alphabétique et fiche sous un séparateur horizontal), à droite la fenêtre des
documents (onglets à pastille de couleur, fenêtre Blueprint, vue projet) avec **Problèmes**,
**Console**, **Variables**, **Pile d'appels**, **Usages**, **Tests**, **Profil** et
**Git** en bas. Mêmes menus (Git compris) et barre d'outils ; débogueur (points
d'arrêt, pas à pas, pas principal, sortie de procédure, pause, tables
consultables et modifiables en pause), recherche et remplacement, aller à la
ligne et à la définition, usages, infobulles, formateur, tests unitaires,
profileur, collisions de noms et types déclarés, réglages et session conservés,
boîte « Générer l'application ».

```
wdlexisrt exemples/atelier/principal.prg [dossier_du_projet]
```

| Fichier | Rôle |
| --- | --- |
| `principal.prg` | les deux fenêtres (outils, documents), réglages, démarrage |
| `projet.prg` | projet, fichiers, session (`.wdlexis/atelier.json` du projet) |
| `edition.prg` | analyse pendant la frappe, problèmes, structure (arbre), pastilles et fenêtre Blueprint, recherche, définition |
| `vueprojet.prg` | vue projet : graphe de tout le projet, une colonne par fichier (`lexis.graphe`, `ui.diagramme`) |
| `execution.prg` | exécution, débogage, console, variables, pile d'appels |
| `reference.prg` | référence des fonctions et paquets : recherche, tri alphabétique, fiches Markdown |
| `generation.prg` | boîte « Générer l'application », même aspect que l'atelier natif : pages *Projet* et *Détails* (journal `ui.journal`), étape, jauge et chronomètre, [Annuler] devenant [Fermer] ; outil `wdlexisgen --journal` lancé par `systeme.lancer` ; icône avec aperçu et cadrage (`ui.cadrage`) |
| `concepteur.prg` | concepteur de formulaires (menu *Conception*, chapitre 8.3) |
| `etats.prg` | éditeur d'états PDF (menu *Conception*, chapitre 8.4) |
| `concepteurbase.prg` | concepteur de bases DuckDB (menu *Conception*, clic sur un `.duckdb`, chapitre 8.9) ; même fichier que celui embarqué dans wdlexis+ |
| `concepteurrad.prg` | concepteur RAD (menu *Conception*, chapitre 8.10) ; même fichier que celui embarqué dans wdlexis+ |
| `outils.prg` | usages, formateur et conventions, tests unitaires, profileur, git |
| `menus.prg` | menus, raccourcis, à propos |

Il s'appuie sur des briques natives : le contrôle `ui.éditeur` (chapitre 5), sa
fenêtre Blueprint `ui.blueprint`, le cadrage d'image `ui.cadrage`, le diagramme
`ui.diagramme` et le paquet `lexis`, qui met le langage à la portée des programmes.

`ui.blueprint` enveloppe l'éditeur : on ajoute la vue, et non l'éditeur, à son
conteneur. Elle donne aux onglets leur pastille de couleur et ouvre le code dans
la fenêtre Blueprint (chapitre 8.6) ; le programme décide de la nature de chaque
document et de ce que fait un clic sur sa pastille (signal `cmd:dot:UID` de
l'éditeur) :

```lexis
ed = ui.éditeur{minicarte = vrai}
ed.sursélection = @SIGNAL                   && « doc:UID », « cmd:dot:UID »...
vb = cote:ajouter(ui.blueprint(ed, {sombre = vrai, densité = "compacte"}))   && éditeur (+ fenêtre Blueprint)
vb.sursélection = @SIGNAL_BLUEPRINT         && « code:UID », « statut:... », « entite:NOM:UID »
vb:projet(dossier)                          && procédures du projet : palette, liens entre fichiers

ed:nature("formulaire", uid)                && pastille orange (code, formulaire, etat, texte)
vb:ouvrir(uid)                              && fenêtre Blueprint sur le code uid
vb:courant()                                && -> uid du code affiché (nul : fenêtre fermée)
vb:suivre(uid)                              && code modifié dans l'éditeur : la vue le reprend
vb:afficherligne(32)                        && centre la vue sur le nœud de la ligne 32
vb:fermer(uid)                              && retire la vue de ce code ; vb:fermer() ferme la fenêtre
```

Sans uid, `ed:texte()`, `ed:chemin()`, `ed:enregistrer()`… s'appliquent au
document actif. Une seule `ui.blueprint` par programme (elle est réservée à
l'atelier natif dans les programmes qu'il exécute).

Le service de langage de l'atelier natif est accessible de la même façon :
`ed:infobulles(vrai, dossier)` (infobulles au survol), `lexis.définition`,
`lexis.usages`, `lexis.infobulle` (source, ligne, colonne, {nom, projet}),
`lexis.formater`, `lexis.accentuer` et `lexis.conventions` ; `lexis.exécuter{surprofil = @P}`
transmet le rapport du profileur, et en pause `x:table`, `x:modifiertable`,
`x:supprimerentrée` parcourent et modifient les tables du programme.

`lexis.graphe(dossier)` donne la vue projet : les fichiers `.prg` triés, leurs
procédures et fonctions (ligne, paramètres) et, pour chacune, les procédures du
projet qu'elle appelle. `ui.cadrage()` affiche une image avec un cadre carré à
déplacer et redimensionner (`cd:charger(chemin, "gauche,haut,cote")`,
`cd.valeur`) : c'est le choix de l'icône de la boîte « Générer l'application ».
`ui.cadrage` est écrit en Nim pur (images PNG, JPEG, GIF) : il fonctionne aussi
dans les applications générées. `ui.journal()` est la zone de type shell de la
page *Détails* (`j:ajouter(texte, "etape")`, couleurs par genre de ligne), et
`systeme.lancer(commande, @LIGNE, @FIN)` lance `wdlexisgen --journal` en
arrière-plan : chaque ligne de sortie arrive dans `LIGNE(ev)` (`ev.ligne`),
`p:ecrire("annuler")` interrompt la génération, `FIN(ev)` reçoit `ev.code`.

Le paquet `lexis` met le langage lui-même à la portée des programmes :

```lexis
pbs = lexis.vérifier(ed:texte(), {nom = "principal.prg", projet = dossier})
ed:diagnostics(pbs)                         && soulignés dans l'éditeur
x = lexis.exécuter("principal.prg", {sursortie = @SORTIE, surdemande = @DEMANDE, surfin = @FIN, ;
                                     pointsarrêt = {{source = chemin, lignes = {12}}}, surpause = @PAUSE})

procédure PAUSE(ev)                         && ev.source, ev.ligne, ev.pile, ev.globales
  ed:lignexécution(ev.ligne)
  x:passer()                                && ou x:continuer(), x:pas(), x:sortir()
retourner
```

`lexis.exécuter` lance le programme dans un interpréteur neuf, sur son propre
fil : l'appelant reste réactif. Sortie, demandes de saisie, pauses du débogueur
et fin arrivent dans les procédures données, appelées comme des gestionnaires
d'événements.

Les gestionnaires d'événements s'exécutent chacun sur leur fil, dans un ordre qui
n'est pas garanti : relisez l'état réel (`ed:curseur()`) plutôt que de vous fier
à l'ordre d'arrivée, et évitez de refaire un travail coûteux déjà fait par un
gestionnaire précédent (l'atelier n'analyse pas deux fois le même texte).

### 8.3 Concepteur de formulaires

*Conception > Nouveau formulaire pour le fichier courant…* ouvre le concepteur
pour le fichier `.prg` affiché (à défaut, le fichier principal) : c'est lui qui
recevra les procédures des événements. *Conception > Ouvrir un formulaire…*, ou
un **double-clic** sur un `form_<nom>.prg` dans l'arbre du projet, rouvre un
formulaire existant (avec le fichier de code qui lui est associé).

La fenêtre du concepteur a quatre parties.

**Palette (à gauche).** Les contrôles du paquet `interface`, sous leurs noms
Lexis+ :

| Catégorie | Contrôles |
| --- | --- |
| Dispositions | `conteneur`, `cadre`, `panneau`, `séparateur`, `onglets`, `page` |
| Contrôles | `étiquette`, `bouton`, `saisie`, `cases`, `radio`, `combo`, `liste`, `compteur`, `curseur`, `plage`, `jauge`, `notation`, `ascenseur`, `image`, `codebarre` |
| Données | `calendrier`, `graphe`, `arbre`, `tableau`, `grille`, `kanban`, `mosaïque`, `gantt`, `markdown`, `barremenu` |

- Glisser un élément sur le formulaire, ou cliquer dessus pour l'ajouter à la fin
  du conteneur sélectionné (une `page` va dans les `onglets` sélectionnés ; des
  onglets commencent avec une page).
- **Contrôle personnalisé…** ajoute un contrôle créé par une fonction Lexis+ du
  projet : son nom, le contrôle dont il dérive (pour l'aperçu, les propriétés et
  les événements) et l'expression qui le crée, par exemple
  `BOUTONROND($libellé)` (`$propriété` est remplacé par la valeur de la
  propriété). Il est rangé dans `wdlexis_palette.json`, à la racine du projet ;
  on peut y ajouter des propriétés :
  `"props": [{"name": "rayon", "type": "nombre", "default": "12"}]`.

**Canevas (au centre).** Un aperçu construit avec les vrais contrôles de wdgui,
tels que les crée le paquet `interface`, dans un cadre de fenêtre.

- Clic pour sélectionner (Échap sélectionne le parent, Suppr supprime) ; les
  poignées redimensionnent, celles de la fenêtre changent sa taille.
- Un clic sur l'en-tête d'une page d'onglets l'affiche : les contrôles ajoutés
  vont dans la page affichée.
- Glisser un contrôle le déplace :
  - dans une disposition verticale, horizontale, grille ou flux, une barre bleue
    montre où il sera inséré ;
  - dans une disposition bordure, la zone en surbrillance donne son ancrage
    (haut, bas, gauche, droite, centre) ;
  - lâché sur un autre conteneur, il y entre ;
  - dans une disposition absolue, il se place librement (flèches : 1 pixel,
    Maj : 10).
- **Repères** (magenta) pendant un déplacement ou un redimensionnement :
  - bords et centres alignés sur les autres contrôles et sur le conteneur ;
  - largeur ou hauteur égale à celle d'un autre contrôle (« = btn1 ») ;
  - proportions du conteneur (« 1/4 », « 1/3 », « 1/2 », « 2/3 », « 3/4 », « tout »).

  Une pastille donne la position ou la taille.

**Hiérarchie (à droite, en haut).** L'arbre du formulaire ; sélectionner un nœud
sélectionne le contrôle (et affiche sa page d'onglets). La barre d'outils donne
**Monter / Descendre** (ordre d'affichage, et superposition en disposition
absolue), **Sortir** (du conteneur), **Supprimer** et **Formulaire** (sélectionne
la fenêtre).

**Inspecteur (à droite).**

- **Propriétés**, modifiées sur place, avec leurs noms Lexis+ : `nom`, `libellé`,
  `texte`, `indication`, `options` et `éléments` (`a;b;c`), colonnes de tableau
  (`Nom;Valeur`) et de grille (`nom:Titre;…`), nœuds d'arbre (`Racine;Racine/Enfant`),
  menus (`Fichier/Ouvrir;…`), `disposition`, `marge`, `espacement`, `colonnes`,
  `min`, `max`, `valeur`, `état`, `infobulle`, `largeurfixe`, `hauteurfixe`,
  `x` / `y` (disposition absolue), `poids`, `étirer`, `ancrage` (disposition
  bordure), `couleur` et `fond` (avec un sélecteur de couleur).
- Le `nom` s'applique par **Entrée** (ou à la sortie du champ). Pour la fenêtre,
  c'est le nom du formulaire : `titre`, `largeur`, `hauteur`, `disposition`,
  `thème`, `sombre`, `compacte` (coché : `densité = "compacte"` dans la création
  de la fenêtre, marges et hauteurs de contrôle réduites).
- **Événements** : chaque événement du contrôle (`surclic`, `surchangement`,
  `sursélection`, `surdoubleclic`… ; `surouverture`, `surfermeture`… pour la
  fenêtre) a une liste :
  - **(aucune)** retire l'association ;
  - une procédure du projet à un paramètre (`procédure NOM(ev)`) l'associe ;
  - **+ nouvelle procédure…** écrit `procédure BTN1_CLIC(ev) … finprocédure` dans
    le code édité, l'associe et place le curseur dedans.

  Une procédure associée mais introuvable dans le projet est signalée dans la
  barre d'état du concepteur.

#### Fichiers produits

Le formulaire est enregistré à chaque modification dans **`form_<nom>.prg`**, à
la racine du projet. `<nom>` est le nom de la fenêtre ; un nouveau formulaire
prend le premier numéro libre (1, 2…). Renommer le formulaire renomme le fichier
et suit dans le code (marques, appel, variable).

`form_<nom>.prg` ne contient qu'une fonction, comme tout fichier secondaire d'un
projet (le runtime charge tous les `.prg` du dossier : rien à importer) :

```lexis
fonction FORMCLIENT_OUVRIR()
  globale formclient
  locale f = {}
  f.fenêtre = interface.fenêtre{titre = "Fiche client", largeur = 560, hauteur = 480, disposition = "bordure"}
  f.nom = f.identité:ajouter(interface.saisie{indication = "Dupont"})
  ...
  f.enregistrer.surclic = @CLIENT_ENREGISTRER
  formclient = f
retourner f
finfonction
```

suivi du dessin lui-même, en commentaires `&&§`, que le concepteur relit.

Le code édité reçoit, à la fin, un bloc marqué avec les procédures créées :

```lexis
&& ---- formulaire « client » : début (généré par le concepteur, gardez ces marques) ----
&& FORMCLIENT_OUVRIR() ouvre le formulaire ; ses contrôles sont dans formclient (formclient.fenetre…).

procédure CLIENT_ENREGISTRER(ev)
  && surclic de enregistrer (formulaire « client »)
  ? formclient.nom.valeur
finprocédure

&& ---- formulaire « client » : fin ----
```

**Câbler le code** ajoute ce bloc s'il manque et, dans le programme principal,
l'appel `FORMCLIENT_OUVRIR()` suivi de `interface.exécuter()` (avant
`ui.exécuter()` s'il y en a déjà un). Les contrôles s'utilisent ensuite par la
variable globale : `formclient.nom.valeur`, `formclient.enregistrer.actif = faux`.

L'exemple `exemples/formulaire` est une fiche client dessinée avec le concepteur.

L'atelier écrit en Lexis+ (chapitre 8.2) a le même concepteur, dans
`concepteur.prg` : le canevas `ui.concepteur` et la palette `ui.palette` sont
natifs (avec le modèle et la génération de `form_<nom>.prg`, au même format que
l'atelier natif : un formulaire s'ouvre dans l'un ou l'autre) ; la fenêtre, la
hiérarchie, l'inspecteur, les procédures écrites dans le code, le câblage et le
renommage sont en Lexis+.

### 8.4 États PDF (éditeur d'états et paquet `rapport`)

*Conception > Nouvel état…* ouvre l'éditeur d'états ; *Conception > Ouvrir un
état…*, ou un **double-clic** sur un `etat_<nom>.prg` dans l'arbre du projet,
rouvre un état. Comme le concepteur de formulaires, l'éditeur a une palette, une
page de dessin, une hiérarchie et un inspecteur.

Un état est une suite de **zones horizontales** :

| Zone | Rôle |
| --- | --- |
| `entete` | en haut de chaque page générée |
| `pied` | en bas de chaque page générée |
| tout autre nom (`titre`, `ligne`, `total`…) | ajoutée par le programme, autant de fois qu'il le faut, les unes sous les autres ; une zone qui ne tient plus dans la page passe à la suivante, qui reçoit à son tour l'en-tête et le pied |

Chaque zone contient des éléments placés au millimètre : **textes** (police
Helvetica, Times ou Courier, taille, gras, italique, souligné, alignements,
couleur, fond, bordure, retour à la ligne), **rectangles** (bordure, fond, coins
arrondis), **lignes** (pleines ou pointillées) et **images** (PNG ou JPEG,
ajustées, étirées ou centrées ; un JPEG progressif figure bien dans le PDF, mais
l'éditeur l'affiche comme un simple cadre).

Le paquet `rapport` est écrit entièrement en Nim, sans bibliothèque C : il est
disponible dans toutes les applications générées, avec ou sans interface
graphique (console, service, bibliothèque).

- **Palette** : zone nommée, en-tête, pied ; texte, champ (`{variable}`),
  rectangle, lignes horizontale et verticale, image, numéro de page, date. À
  glisser sur une zone, ou à cliquer pour l'ajouter à la zone sélectionnée.
- **Page** : les zones à la largeur de la page (marges déduites), à l'échelle
  (*Zoom +* / *Zoom −*), avec une règle en millimètres. Glisser un élément le
  déplace, y compris d'une zone à l'autre ; ses poignées le redimensionnent.
  Les repères magenta alignent ses bords et son centre sur ceux des autres
  éléments et de la zone, sinon les positions vont de 0,5 mm en 0,5 mm. Le
  **bord bas** d'une zone règle sa hauteur. Le texte est mis en page avec les
  mêmes métriques que le PDF. Suppr supprime, les flèches déplacent de 0,5 mm
  (Maj : 5 mm), Échap sélectionne la zone puis l'état.
- **Inspecteur** : l'état (format A4, A5, A3, Lettre, Legal ; portrait ou
  paysage ; marges), la zone (hauteur ; **extensible** : ses textes l'agrandissent
  et les éléments placés dessous descendent d'autant ; **sautavant** : toujours
  sur une nouvelle page ; fond), ou l'élément (position, taille, propriétés).
  Le nom s'applique par Entrée.
- **Aperçu PDF** génère l'état avec chaque zone trois fois, les variables
  affichées telles quelles (`{nom}`), et l'ouvre dans la visionneuse PDF.
- **Insérer le code** écrit dans l'éditeur, au curseur, le code qui remplit
  l'état, avec les variables de chaque zone.

Dans les textes (et le chemin d'une image), `{nom}` est remplacé par la valeur
donnée par le programme ; `{prix:2}` affiche un nombre avec 2 décimales
(`1 234,50`). Variables calculées : `{page}`, `{nombre de page}` (ou
`{nombre de pages}`), `{date}`, `{heure}`.

L'état est enregistré à chaque modification dans `etat_<nom>.prg`, une fonction
`ETAT_<NOM>()` qui renvoie sa description : il est chargé avec les autres
fichiers du projet et embarqué dans les applications générées.

```lexis
r = rapport.début("facture.pdf")          && état « facture » (etat_facture.prg)
r.entête("entete", {numéro = "2026-0142", client = "Librairie du Port"})
r.pied("pied", {société = "Atelier Kerlann"})
r.ajoute("colonnes", {})
r.entête("suite", {numéro = "2026-0142"})  && en-tête des pages suivantes
pour chaque a dans articles
  r.ajoute("ligne", {désignation = a.désignation, quantité = a.quantité, prix = a.prix})
suivant
r.ajoute("total", {ttc = total})
? r.fin()                                  && écrit le PDF, renvoie son chemin
```

- `rapport.début(pdf, [état])` : l'état est `etat_<état>.prg` ; sans `état`, le
  nom du PDF sans `.pdf`. Un chemin relatif est pris dans le dossier du programme.
- `r.ajoute(zone, {variable = valeur, ...})` : ajoute une zone à la suite.
- `r.entête(zone, {...})` : remplace l'en-tête, pour la page en cours si rien n'y
  est encore placé, sinon à partir de la page suivante ; `r.entête(nul)` le retire.
- `r.pied(zone, {...})` : remplace le pied, pour la page en cours et les suivantes.
- `r.fin()` : calcule `{page}` et `{nombre de page}` et écrit le PDF.
- `début` et `entête` s'écrivent aussi avec leurs accents ; `r:ajoute(...)` est
  accepté comme `r.ajoute(...)` ; `{{variable = valeur}}` comme `{variable = valeur}`.

Le PDF est écrit sans bibliothèque extérieure : les polices standard des PDF
(Helvetica, Times, Courier) couvrent tous les caractères du français (é, ç, œ,
«, », €…). L'exemple `exemples/etats` produit une facture de deux pages.

L'atelier écrit en Lexis+ (chapitre 8.2) a le même éditeur, dans `etats.prg` : le
canevas `ui.état`, la palette `ui.paletteétat`, le modèle, la mise en page et le
PDF sont natifs (mêmes fichiers `etat_<nom>.prg` que l'atelier natif) ; la
fenêtre, la hiérarchie, l'inspecteur, le renommage, l'aperçu et l'insertion du
code sont en Lexis+.

### 8.5 DuckDB Studio, un atelier SQL écrit en Lexis+

`exemples/duckdbstudio` est un atelier de conception, d'administration,
d'optimisation et d'exploitation autour de DuckDB, bâti comme l'atelier
Lexis+ : explorateur des connexions à gauche (avec une palette d'outils et
l'historique), vues en onglets à droite (**Requêtes**, **Schéma**, **Profil**,
**Recommandations**, **Cartographie**, **Tableau de bord**, **Pipelines**,
**Planification**, **BI**, plus celles des extensions), résultats, messages et
**Assistant** en bas.

```
wdlexisrt exemples/duckdbstudio/principal.prg [dossier_du_projet]
```

Le moteur est une base DuckDB en mémoire ; chaque connexion y est attachée sous
son nom, si bien qu'une requête peut joindre plusieurs sources. Les connecteurs
sont des greffons JSON (`connecteurs/*.json` : DuckDB, mémoire, Quack, SQLite,
PostgreSQL, MySQL, SQL Server, ODBC, CSV, Parquet, JSON, Excel) ; on en ajoute
en déposant un fichier dans le dossier `connecteurs` du programme ou du projet.
Le menu *Fichier ▸ Créer la base de démonstration* prépare une base de 1,5
million de ventes, un fichier CSV et un script d'exemples (dont une requête
fédérée).

| Fichier | Rôle |
| --- | --- |
| `principal.prg` | fenêtre, barre d'outils, réglages, démarrage |
| `projet.prg` | projet (`duckstudio.json`), historique, scripts |
| `connecteurs.prg` | greffons, attachement, introspection et cache du catalogue (`.duckstudio/`) |
| `connexions.prg` | concepteur de connexions (paramètres, options, aperçu de l'ATTACH, test et ping) |
| `taches.prg` | connexions numérotées, onglets (connexion, session, résultat), opérations en cours et arrêt |
| `explorateur.prg` | arbre connexions / schémas / tables / vues / macros ; palette |
| `requetes.prg` | éditeur SQL, exécution, résultats, validation pendant la frappe, export |
| `profil.prg` | `EXPLAIN (ANALYZE, FORMAT JSON)` en graphe, tableau et histogramme |
| `expertise.prg` | moteur de règles : recommandations Critique / Important / Opportunité, gains estimés |
| `mutualisation.prg` | empreintes syntaxiques des requêtes : jointures communes, grains d'agrégation partagés |
| `schema.prg` | concepteur entité-relation, modèle → SQL et script → modèle, analyse d'impact |
| `sqlast.prg` | arbre syntaxique de DuckDB (`json_serialize_sql`) et réécriture exacte des expressions |
| `pipelines.prg` | concepteur de pipelines, pipeline → SQL et SQL → pipeline, aperçu par étape |
| `planificateur.prg` | travaux planifiés, dépendances, reprises, journal, Gantt |
| `bi.prg` | tableau de bord BI (graphiques, indicateurs, mosaïques, tableaux) |
| `assistant.prg` | assistant : règles intégrées, modèle local GGUF ou serveur compatible OpenAI |
| `extensions.prg` | extensions du projet (`extensions/*.prg`) : règles, onglets, menus |
| `carto.prg` | cartographie des sources, tables et vues (dépendances fédérées) |
| `tableau.prg` | tableau de bord technique |
| `menus.prg`, `demo.prg` | menus et raccourcis ; base de démonstration |

**Pipelines.** Un pipeline est un graphe d'étapes — sources (table, fichier,
requête), transformations (filtre, colonnes, colonne calculée, agrégation,
jointure, union, tri, limite, dédoublonnage, SQL libre), cibles (table, fichier,
vue) — dessiné dans un `ui.diagramme`. La génération fusionne chaque chaîne
d'étapes en un bloc `SELECT … FROM … WHERE … GROUP BY … HAVING … ORDER BY …
LIMIT` dans l'ordre des clauses SQL ; une étape partagée devient une expression
de table commune (`WITH`). Dans l'autre sens, un script est analysé par DuckDB
lui-même (`json_serialize_sql`) et découpé de la même façon : l'aller-retour
SQL → pipeline → SQL redonne le même texte. Chaque expression est réécrite par
DuckDB (`json_deserialize_sql`) : rien n'est perdu, quelles que soient les
fonctions employées.

**Planification.** Un travail exécute un pipeline, une requête ou un script ;
il est déclenché à la main, toutes les N minutes, chaque jour à heure fixe ou
après d'autres travaux, attend ses dépendances, et retente après un échec. Une
`ui.minuterie` examine les échéances ; les exécutions sont journalisées et
affichées dans un `ui.gantt` horaire.

**Assistant.** Sans modèle, il explique plans et erreurs, propose une forme
normalisée et des conseils de réécriture, et génère un modèle à partir d'une
description (`clients : nom, ville ; commandes : date date, montant decimal ->
clients`). Avec un modèle GGUF local (paquet `llm`) ou un serveur compatible
OpenAI (Ollama, llama.cpp, LM Studio…), il reçoit le schéma, la requête, le plan
et l'erreur : jamais les données. La clé d'API reste dans une variable
d'environnement.

**Extensions.** Les fichiers `.prg` du dossier `extensions/` du projet sont
chargés par `lexis.charger` (après confirmation, la première fois) ; chaque
fonction `EXTENSION_xxx()` déclare ses règles d'expertise, son onglet et ses
entrées du menu *Extensions*. Modèle commenté : *Extensions ▸ Nouvelle
extension…* (`modeles/extension.txt`).

**Onglets et requêtes simultanées.** Les connexions sont numérotées (`2 ·
ventes`). Chaque onglet de requêtes a sa connexion par défaut (liste au-dessus
de l'éditeur, numéro dans la pastille de l'onglet) et sa propre `sessionsql()` :
`USE` est appliqué avant chaque exécution, et plusieurs onglets exécutent leurs
requêtes en même temps (pastille orange pendant l'exécution) ; chaque onglet
garde son dernier résultat. L'interface reste disponible pendant les opérations
longues ; au-delà de 15 s, une barre d'arrêt apparaît (« ■ Arrêter », touche
Échap).

Les mots de passe ne sont jamais écrits dans le projet. Sur demande (case
*Mémoriser sur ce poste*), ils sont gardés chiffrés dans
`~/.duckdbstudio/secrets.json` (droits 0600, clé locale aléatoire) ; sinon ils
sont redemandés à la connexion suivante. Voir `LISEZMOI.md` dans le dossier de
l'exemple.

### 8.6 Vue blueprint et vue projet

Un clic sur la **pastille rouge** d'un onglet de code (ou *Conception > Vue
blueprint du fichier courant*) ouvre la fenêtre **Blueprint** : le même code
présenté en graphe, à la manière des blueprints d'Unreal, et modifiable.

La fenêtre suit l'ergonomie des fenêtres Concepteur : une **barre d'outils** à
symboles (libellés en infobulle : voir le code, annuler, rétablir, supprimer,
réorganiser, tout voir, zoom, recharger, tout plier / déplier, appels), la
**liste des fichiers** ouverts en blueprint (Ctrl+Tab : fichier suivant), la
**palette des entités** à gauche, le **graphe** au centre, les **détails** à
droite et une barre d'état. Comme la palette du concepteur de formulaires, la
palette des entités se **masque** ou s'**affiche** (bouton `<<` / `>>` à droite
de la barre) et s'ouvre dans une **fenêtre dédiée** (bouton voisin ; fermer
cette fenêtre, ou le même bouton, la rattache). Fermer la fenêtre Blueprint
conserve les vues (positions, zoom, annulation) pour sa prochaine ouverture ;
fermer l'onglet d'un fichier retire sa vue.

La vue se compose de la **palette** (à gauche), du **graphe** et du panneau des **détails** (à droite) :

- **Entrées** (rouge) : le *Programme principal* et un nœud par `procédure` ou
  `fonction`, ses paramètres en sorties de données.
- **Instructions** reliées par des liens d'**exécution** (blancs) dans l'ordre
  du code : *Afficher* (`?`, `??`), *Affecter* (`=`, `+=`, `-=`), *Locale*,
  *Globale*, appels de procédures et de méthodes, *Retourner*, *Sortir*,
  *Boucler*, *Commentaire*. Les blocs ont une sortie par corps et une sortie
  **suite** : *Si* (alors, sinon — `sinonsi` est conservé), *Faire cas* (cas 1,
  cas 2..., autrement), *Tant que*, *Pour* (sa variable en sortie),
  *Pour chaque*, *Parcourir*, *Essayer* (essayer, capturer).
- **Expressions** reliées par des liens de **données** (en couleur) : appels de
  fonctions (vert), opérateurs, variables, membres `objet.nom`, index
  `objet[clé]`. Une valeur littérale (`12`, `"texte"`, `vrai`, `{...}`,
  `@PROCEDURE`) se saisit directement dans la **case** de l'entrée.
- Une instruction que la vue ne décompose pas (`sql`, `utiliser`, `stocker`,
  `insérer`...) devient un nœud **Code Lexis+** dont on modifie le texte.

Édition :

| Geste | Effet |
| --- | --- |
| glisser un élément de la **palette** sur le graphe | crée le nœud à cet endroit |
| clic sur un élément de la palette | l'ajoute après l'instruction sélectionnée (ou sur la première entrée libre du nœud sélectionné pour une expression) |
| glisser d'une broche à une autre | relie (un lien existant se reprend en glissant depuis son entrée) |
| Alt+clic sur une broche | rompt ses liens |
| clic, Maj+clic, cadre de sélection | sélectionne ; glisser déplace les nœuds |
| double-clic sur un nœud | va à sa ligne dans le code ; sur une case : l'édite dans les détails |
| clic droit | menu (ajouter, dupliquer, supprimer, instruction / expression...) |
| clic droit ou milieu glissé, molette | déplace la vue ; Ctrl+molette : zoom |
| Suppr, Ctrl+D, Ctrl+Z / Ctrl+Y, Ctrl+A | supprimer, dupliquer, annuler / rétablir, tout sélectionner |
| F ou Origine | tout voir (ou centrer le nœud sélectionné) |

**Plier / déplier.** Chaque entrée (procédure, fonction, programme principal)
porte une icône à deux états : **−** (dépliée, contenu affiché) ou **+**
(pliée : seul le nœud d'entrée reste, avec le nombre de nœuds masqués ; les
procédures situées dessous remontent). *Tout plier* / *Tout déplier* dans la
barre d'outils, *Plier* / *Déplier* au clic droit ; déplacer une procédure
pliée emporte son contenu.

**Liens d'appel.** Un appel (`NOM(...)`) ou une référence (`@NOM`) à une
procédure du même fichier est relié, en pointillés violets, à l'entrée de cette
procédure : le lien part de l'instruction qui appelle si la procédure appelante
est dépliée, de son entrée si elle est pliée (bouton *Appels* : afficher ou
masquer ces liens). Quand la procédure appelée est définie dans **un autre
fichier** du projet, une **icône fichier** apparaît sur l'instruction (ou sur
l'entrée pliée) ; l'infobulle donne le fichier, et un **double-clic** sur l'icône
ouvre ce fichier et l'affiche en blueprint, la procédure sélectionnée (plusieurs
procédures externes : un menu permet de choisir).

La **palette** propose, par catégorie et avec une recherche : les procédures
du projet, les instructions, les blocs de contrôle, les valeurs et opérateurs,
puis **toutes les fonctions** intégrées, des paquets et des objets (méthodes).
Le panneau **Détails** modifie le nœud sélectionné : nom et paramètres d'une
procédure, cible d'une affectation, variable d'une boucle, valeurs des entrées,
appel utilisé comme *instruction* ou comme *expression*, entrées
supplémentaires (*+ entrée*)...

**Le code reste la référence.** Chaque modification du graphe réécrit le code
de l'onglet rouge (annulable dans le graphe par Ctrl+Z, ou dans l'éditeur) ; seule
l'instruction touchée est régénérée : les autres lignes, les commentaires, les
lignes vides et l'indentation sont conservés à l'identique. Une instruction qui
n'est reliée à aucune entrée est signalée en bas du graphe et ignorée dans le
code. Inversement, le code modifié dans son onglet est repris par la fenêtre Blueprint
après une courte pause de la frappe, et quand elle redevient active (positions
des nœuds conservées quand la structure n'a pas changé ; *Réorganiser* refait la
mise en page). Un fichier dont la structure
des blocs est incorrecte (`finsi` manquant...) s'affiche avec le message
d'erreur : on le corrige dans l'onglet du code.

**Vue projet.** *Conception > Vue projet…* (premier élément du menu) ouvre une
fenêtre qui montre **tout le projet** en graphe : une **colonne par fichier**
`.prg` (dans l'ordre des chemins, dossiers cachés exclus), le fichier en tête
(son code de premier niveau), puis ses procédures (bleu) et fonctions (violet)
dans l'ordre du source, avec leur ligne. Des liens pointillés relient chaque
appelant aux procédures du projet qu'il appelle (ou référence par `@NOM`), en
bleu clair quand l'appel change de fichier. Un **clic** met en évidence les
procédures appelées (orange) et les appelants (vert), les autres liens
s'estompent, et la barre d'état donne la définition et ses appelants ; un
**double-clic** (ou *Ouvrir le code*) ouvre le fichier à la définition ;
*Ouvrir en blueprint* l'affiche dans la fenêtre Blueprint, centrée sur la
procédure. Barre d'outils : *Actualiser*, *Tout voir*, zoom, *Appels* (afficher
ou masquer les liens). La vue se met à jour à chaque enregistrement.

### 8.7 Atlas SQL, cartographie et analyse du patrimoine SQL Server

`exemples/atlassql` inventorie un ou plusieurs serveurs SQL Server (extension
DuckDB `mssql`, ODBC ou dossier de scripts `.sql`), analyse tout le code T-SQL
et range le résultat dans une base DuckDB locale par projet
(`<projet>/atlas.duckdb`).

```
wdlexisrt exemples/atlassql/principal.prg [dossier_du_projet]
```

Une campagne est découpée en travaux dépendants (extractions, normalisation,
lots d'analyse, résolution, dictionnaire, duplications, performances,
patrimoine). Ils sont exécutés en parallèle par **3 à 10 agents**, chacun avec
sa `sessionsql()`, et une limite par serveur protège les bases interrogées.

Quinze vues complètent la file : accueil, cartographie à cinq niveaux,
dépendances et impact, dictionnaire intelligent (RGPD), types métier, éditeur
T-SQL avec synoptique et débogueur symbolique, flux et Sankey, doublons, SQL
dynamique, performances, patrimoine, refactoring avec aperçu, interception des
appels, assistant et constats.

*Sources ▸ Ajouter la démonstration* simule trois serveurs. Le détail est dans
`exemples/atlassql/LISEZMOI.md` et `ARCHITECTURE.md`.

### 8.8 Ardoise, éditeur multi-usage piloté par une palette de commandes

`exemples/ardoise` est un éditeur de texte et de code écrit en Lexis+, sans menu :
tout passe par la **palette de commandes** (F1 ou Ctrl+Maj+P), que les extensions
enrichissent. Il reprend le contrôle `ui.éditeur` de l'atelier (onglets, coloration,
diagramme de structure dans la marge, minicarte) et l'ouvre à d'autres langages.

```
wdlexisrt exemples/ardoise/principal.prg [fichier ...]
```

- **Palette** : `>` commandes (les plus récentes d'abord), sans préfixe les fichiers
  récents et du dossier de travail (Ctrl+P), `@` les symboles du document
  (Ctrl+Maj+O), `:` aller à une ligne (`:120`, `:50%`, `:#1048576` pour un octet).
  La recherche ignore la casse et les accents.
- **Langages** : Python, C/C++, Java/Kotlin/C#, JavaScript/TypeScript, Go, Rust, Nim,
  PHP, Ruby, Lua, shell, PowerShell, Pascal, Visual Basic, HTML/XML/SVG, CSS, JSON,
  YAML, TOML/INI, Makefile/CMake/Dockerfile, R, journaux, CSV, diff ; Lexis+, SQL et
  Markdown sont intégrés à l'éditeur. Chaque langage est décrit par
  `ui.définirlangage` : coloration et blocs de la marge (accolades, indentation,
  mots-clés de début et de fin, balises).
- **Structure** : à gauche, un **graphe** (classes avec leurs membres, routines,
  appels entre routines) et un **plan** en arbre, filtrables ; un clic amène le
  curseur sur le symbole, et le graphe suit le curseur.
- **Grand fichier** : au-delà de 64 Mo (ou pour un fichier binaire), le fichier est
  consulté par blocs de 4 Mo en lecture seule (`fichier.lirebloc`) ; descendre
  au-delà du bloc enchaîne sur la suite sans couture. Une barre donne la position,
  un curseur pour s'y rendre, *Aller…* (ligne, %, octet), *Chercher…* dans tout le
  fichier en arrière-plan et *Suivre* la fin d'un journal qui grandit. Les lignes
  sont indexées en arrière-plan : la marge affiche alors les vrais numéros.
- **Extensions** : un `.prg` de `plugins/` (ou de `~/.ardoise/plugins`) définit
  `EXTENSION_<NOM>()`, qui appelle `ARDOISE_ENREGISTRER{genre = "commande" |
  "langage" | "structure" | "formateur" | "surouverture" | …}`.
- Fins de ligne CRLF et tabulations d'indentation conservées à l'enregistrement ;
  session (onglets, positions) et réglages dans `~/.ardoise/reglages.json`.

Le détail est dans `exemples/ardoise/LISEZMOI.md`.

### 8.9 Concepteur de bases DuckDB

*Conception > Nouvelle base DuckDB…* et *Conception > Ouvrir base DuckDB…*, ou un
clic sur un fichier `.duckdb` dans l'arbre du projet, ouvrent le **concepteur de
bases**. Il est écrit en Lexis+ (`concepteurbase.prg`) : le même fichier sert à
l'atelier Lexis+ et, embarqué, à wdlexis+, où il tourne dans son propre
interpréteur (un programme peut s'exécuter ou se déboguer en même temps). Une
seule fenêtre, mise au premier plan une fois la base choisie (`fen:premierplan()`) ;
les boîtes de fichiers s'ouvrent dans le dossier du projet ; ouvrir une autre base
la remplace. La base est attachée à une base
DuckDB en mémoire (`ATTACH … AS cbN`) et deux sessions SQL y travaillent (le
concepteur, l'onglet SQL).

- **Arbre** (à gauche, filtrable) : tables (avec leurs colonnes et leur nombre de
  lignes), vues, index, séquences, macros et schémas ; la fiche de l'objet
  sélectionné en dessous. Clic : structure ; double-clic : données.
- **Structure** : nom, schéma et commentaire de la table ; ses colonnes (nom,
  type, requis, clé primaire, unique, défaut, vérification `CHECK`, commentaire),
  ajoutées, supprimées, déplacées ; ses **index**, ses **clés étrangères** et ses
  contraintes sur plusieurs colonnes. **Aperçu SQL** montre les instructions,
  **Appliquer** les exécute dans une transaction : `ALTER TABLE` quand c'est
  possible, sinon (clé primaire, unicité, contraintes, clés étrangères ou ordre
  des colonnes modifiés) **reconstruction** de la table (nouvelle table, copie des
  données, échange, index), après confirmation. Une erreur annule tout.
- **Données** : 500 lignes par page, filtre (`WHERE`) et tri (`ORDER BY`),
  saisie dans la grille, ajout et suppression de lignes ; rien n'est écrit avant
  **Enregistrer** (Ctrl+S), qui exécute les `UPDATE`, `INSERT` et `DELETE` dans
  une transaction. Une cellule vide vaut `NULL`. Les vues sont en lecture seule.
- **SQL** : éditeur de scripts (instructions séparées par `;`), exécution du
  script ou de la sélection (F9, Ctrl+Entrée), plan (`EXPLAIN`), arrêt, résultat
  (1 000 lignes) exportable en CSV, scripts ouverts et enregistrés.
- **Schéma** : diagramme entité-relation (tables, colonnes, clés primaires et
  étrangères, vues en option) ; double-clic : la structure de la table.
- **DDL** : définition SQL de l'objet sélectionné, copiable dans l'onglet SQL.
- **Informations** : version de DuckDB, tailles du fichier, de la base et du
  journal, blocs, mémoire, tableau des tables ; **Compacter** (point de contrôle) ;
  **Statistiques de la table** (`SUMMARIZE`).
- Menus **Base** (nouvelle, ouvrir, fermer, actualiser F5, informations,
  compacter, exporter la base dans un dossier — `EXPORT DATABASE`, Parquet —,
  importer un dossier exporté, exporter le schéma en SQL), **Table** (nouvelle,
  structure, renommer, dupliquer avec ses contraintes et ses données, vider,
  supprimer, importer CSV / Parquet / JSON dans une table nouvelle ou existante,
  exporter en CSV / Parquet / JSON), **Objets** (vue, index, séquence, macro,
  schéma ; supprimer), **Données**, **Requête**, **Affichage**.

Limite de DuckDB : modifier une colonne indexée d'une ligne revient à la supprimer
puis la réinsérer, ce qui est refusé quand une autre table la référence par une
clé étrangère ; le concepteur l'explique quand cela arrive.

### 8.10 Concepteur RAD

*Conception > Concepteur RAD…* produit une application de gestion à partir d'une
base DuckDB : fenêtres de saisie, fiches de consultation, formulaires de
recherche, états imprimés, menus et code d'accès aux données, le tout en Lexis+
lisible et modifiable, dans le dossier `RAD/` du projet. Comme le concepteur de
bases, il est écrit en Lexis+ (`concepteurrad.prg`, même fichier dans l'atelier
Lexis+) et tourne dans son propre interpréteur.

**Analyse.** Le bouton **Base…** choisit la base (ouverte en lecture seule) ;
l'arbre de gauche en montre les tables et les vues, leurs champs (type, clé,
obligatoire, valeur par défaut, clé étrangère), leurs relations (mère, filles
1.n) et la liste des relations ; la fiche dessous résume l'objet sélectionné.

**Choix.** Un double-clic (ou **Ajouter ›**) place une table ou une vue dans la
grille de droite ; **Tout ajouter** y met toutes les tables ; **Retirer** enlève
la ligne sélectionnée. Une table mère d'une relation 1.n amène ses tables filles,
en lignes décalées (« ↳ lignes (numero) »). Chaque ligne a quatre options, en
colonnes : *Saisir* (fenêtre de saisie), *Voir* (fiche de consultation), *Trouver*
(formulaire de recherche), *Éditer* (état imprimé), chacune avec sa case et son
bouton **\***. Le bouton ouvre la liste des champs de la table à cocher pour
cette option (tous par défaut) : il affiche alors `*` si tous sont retenus, sinon
le nombre retenu sur le total (`4/7`). Une vue se consulte, se recherche et
s'édite, mais ne se saisit pas.

**Annuler** abandonne les choix et ferme le concepteur ; **Générer**, après
confirmation (avec les points à vérifier : champs obligatoires non retenus dans
une saisie, filles sans fenêtre mère), remplace les fichiers `rad-*.prg` du
dossier `RAD/` et garde les choix dans `RAD/rad-config.json` (repris à la
prochaine ouverture de la même base).

**Fichiers générés** (option : `saisir`, `voir`, `trouver`, `editer`) :

| Fichier | Contenu |
| --- | --- |
| `rad-<table>-<option>-form.prg` | fenêtre (saisie, fiche, recherche) : `RAD_<TABLE>_<OPTION>_FORM()` |
| `rad-<table>-<option>-code.prg` | son code : `RAD_<TABLE>_<OPTION>(…)` l'ouvre ; gestionnaires, description des champs |
| `rad-<table>-editer-etat.prg` | état imprimé (paquet `rapport`) : `ETAT_RAD_<TABLE>_EDITER()` |
| `rad-<table>-editer-code.prg` | `RAD_<TABLE>_EDITER(filtre, lignes)` : PDF affiché dans une fenêtre |
| `rad-<table>-crud-code.prg` | accès aux données : `_CLES`, `_LIRE`, `_LISTE`, `_CLE_DE`, `_CREER`, `_MODIFIER`, `_SUPPRIMER`, listes des clés étrangères `_CHOIX_<COLONNE>` |
| `rad-<mère>-<fille>-<option>-….prg` | options d'une table fille, ouvertes depuis sa mère |
| `rad-menu-form.prg`, `rad-menu-code.prg` | fenêtre principale : un menu (et une rangée de boutons) par table |
| `rad-commun-code.prg` | moteur commun (navigation, champs, filles, recherche, états) et `RAD_OUVRE` |

`RAD_OUVRE()` ouvre la fenêtre principale sur la base analysée (cherchée d'abord
dans le dossier du programme) ; `RAD_OUVRE(chemin)` sur une autre base de même
structure ; *Fichier > Ouvrir une autre base…* en change en cours de route. Les
noms des procédures suivent ceux des fichiers (`rad-clients-saisir-code.prg` :
`RAD_CLIENTS_SAISIR`).

**Saisie.** Barre de navigation (`<<`, `<`, position, `>`, `>>`), **Ajouter**,
**Modifier**, **Supprimer** (après confirmation), **Enregistrer** et **Annuler** ;
les champs ne sont modifiables qu'en ajout ou en modification (la clé, en
modification, et une clé à valeur par défaut restent en lecture) ; les champs
obligatoires sont marqués « * » ; une clé étrangère se choisit dans une liste
déroulante (valeur et premier champ texte de la table mère) ; un nombre accepte la
virgule décimale ; une modification n'écrit que les colonnes changées. Sous les
champs, **une grille par table fille** montre les enregistrements rattachés à
celui qui est affiché, avec les boutons des options retenues pour la fille :
*Ajouter* (saisie d'une nouvelle fille, colonnes de la relation remplies et
verrouillées), *Saisir*, *Voir* (la fille sélectionnée), *Trouver* (recherche
parmi les filles), *Éditer* (état des filles) ; double-clic : saisie, sinon
fiche. La fiche de consultation montre les mêmes grilles (sans saisie).

**Recherche.** Un critère par champ retenu (texte : contient ; autres : commence
par ; logique : oui / non), **Chercher**, **Effacer**, résultats en grille (1000
au plus) ; **Saisir**, **Voir** (ou double-clic) ouvrent l'enregistrement
sélectionné, **Éditer la liste** imprime les résultats.

**États.** En-tête (titre, date, nombre d'enregistrements, titres des colonnes),
une ligne par enregistrement (paysage au-delà de six champs), pied paginé ; le PDF
s'ouvre dans la visionneuse PDFium.

Une table sans clé primaire est parcourue par son `rowid` ; les tables d'un autre
schéma que `main` sont préfixées (`rad-ventes_factures-…`). `RAD_OUVRE` ouvre la
base comme base du programme (`ouvrirbase`).

## 9. Le runtime

```
wdlexisrt programme.prg [arguments...]   exécute (avec les .prg du dossier, sauf les tests)
wdlexisrt --verifier fichier.prg|dossier  syntaxe, appels inconnus, collisions, types
wdlexisrt --formater [--ecrire] fichiers  formate (conventions : .lexisformat)
wdlexisrt --accentuer [--ecrire] fichiers accentue mots-clés et noms (procédure, à, système…)
wdlexisrt --tests [dossier|fichier] [--filtre nom] [--json]   tests unitaires
wdlexisrt --profil programme.prg [args]  exécute et affiche le profil (temps, mémoire)
wdlexisrt --lsp                          serveur LSP (entrée / sortie standard)
wdlexisrt -e "? 1 + 1"                   exécute du code
wdlexisrt --paquets                      liste les paquets
```

`--verifier` affiche `fichier:ligne:colonne: genre : message` (format reconnu
par les éditeurs) et rend 2 s'il y a une erreur.

Les arguments sont dans `système.args` (`système.args[0]` est le chemin du
programme). `système.quitter(code)` termine le programme avec un code de retour.

## 10. Différences avec le serveur wdGestion V

| Sur le serveur | Sur le poste (wdlexis+) |
| --- | --- |
| Fichiers `.prg` du dossier `PROG`, appelés par le navigateur | Fichiers `.prg` du projet ; programme principal en tête de `principal.prg` |
| `SESSION` : mémoire du visiteur | `SESSION` : variables globales du programme |
| Pages, `envoyer`, `rediriger`, `statut`, `entête`, `déconnecter`, `REQUETE` | non disponibles (erreur de syntaxe explicite) |
| Base configurée dans le JSON du serveur | `donnees.duckdb` du dossier du programme, ou `ouvrirbase()` |
| Limites d'instructions et de durée par requête | pas de limite (bouton **Arrêter**) |
| - | paquets (interface, fichiers, réseau...), `saisir()`, appels `f{...}`, itérateurs dans `pour chaque` |

---

## 11. Référence des fonctions intégrées et des paquets

Les signatures indiquent les types quand ils sont connus : `longueur(s : chaine) :
entier` prend une chaîne et renvoie un entier ; `?` (`chaine?`) : le résultat peut
être `nul` ; un paramètre ou un résultat sans type accepte ou renvoie une valeur de
genre variable. Ces types sont indicatifs (l'atelier, la Référence et le LSP les
affichent, et s'en servent pour déduire le type des variables) : les fonctions
contrôlent elles-mêmes leurs arguments.

### Fonctions intégrées

Fonctions intégrées de Lexis+

| Appel | Rôle |
| --- | --- |
| `majuscule(s : chaine) : chaine` | Texte en majuscules (accents compris). |
| `minuscule(s : chaine) : chaine` | Texte en minuscules. |
| `rogner(s : chaine) : chaine` | Retire les espaces aux deux bouts (ALLTRIM). |
| `rognerg(s : chaine) : chaine` | Retire les espaces à gauche (LTRIM). |
| `rognerd(s : chaine) : chaine` | Retire les espaces à droite (RTRIM). |
| `longueur(s : chaine) : entier` | Nombre de caractères (ou d'éléments d'une liste). |
| `souschaîne(s : chaine, début : entier, [n : entier]) : chaine` | Extrait n caractères à partir de début (SUBSTR) ; positions à partir de 1. |
| `caractères(s : chaine) : table` | Liste des caractères de s (un élément par caractère UTF-8), en un seul parcours. |
| `gauche(s : chaine, n : entier) : chaine` | Les n premiers caractères. |
| `droite(s : chaine, n : entier) : chaine` | Les n derniers caractères. |
| `position(sous : chaine, s : chaine) : entier` | Position de sous dans s, 0 si absente (AT). |
| `chaîne(v, [largeur : entier], [décimales : entier]) : chaine` | Texte d'une valeur ; avec largeur : nombre aligné à droite (STR). |
| `texte(v) : chaine` | Texte d'une valeur (utilise __tostring). |
| `valeur(s : chaine) : nombre` | Nombre d'un texte (virgule décimale admise), 0 si impossible (VAL). |
| `nombre(s : chaine) : nombre?` | Nombre d'un texte, nul si impossible. |
| `espace(n : entier) : chaine` | n espaces (SPACE). |
| `répliquer(s : chaine, n : entier) : chaine` | s répété n fois (REPLICATE). |
| `remplacertexte(s : chaine, a : chaine, b : chaine) : chaine` | Remplace toutes les occurrences de a par b (STRTRAN). |
| `contient(s : chaine, sous : chaine) : logique` | Vrai si s contient sous ; avec une table : vrai si la valeur y figure. |
| `commencepar(s : chaine, début : chaine) : logique` | Vrai si s commence par début. |
| `finitpar(s : chaine, fin : chaine) : logique` | Vrai si s finit par fin. |
| `découper(s : chaine, [séparateur : chaine]) : table` | Liste des morceaux (séparateur « , » par défaut). |
| `joindre(liste : table, [séparateur : chaine]) : chaine` | Texte des éléments d'une liste. |
| `html(s : chaine) : chaine` | Échappe < > & " ' pour le HTML. |
| `url(s : chaine) : chaine` | Encode un texte pour une URL. |
| `car(code : entier, ...) : chaine` | Caractères à partir de leurs codes Unicode. |
| `code(s : chaine, [i : entier]) : entier?` | Code Unicode du i-ème caractère. |
| `abs(x : nombre) : nombre` | Valeur absolue. |
| `entier(x : nombre) : nombre` | Partie entière, vers zéro (INT). |
| `arrondi(x : nombre, [décimales : entier]) : nombre` | Arrondi (0 décimale par défaut). |
| `plancher(x : nombre) : nombre` | Entier inférieur. |
| `plafond(x : nombre) : nombre` | Entier supérieur. |
| `racine(x : nombre) : nombre` | Racine carrée. |
| `mod(a : nombre, b : nombre) : nombre` | Reste de la division, du signe du diviseur. |
| `max(a, b, ...)` | Plus grande valeur (nombres ou chaînes). |
| `min(a, b, ...)` | Plus petite valeur. |
| `aléatoire([n : entier]) : nombre` | Réel entre 0 et 1, ou entier entre 1 et n. |
| `sin(x : nombre) : decimal` | Sinus (radians). |
| `cos(x : nombre) : decimal` | Cosinus. |
| `tan(x : nombre) : decimal` | Tangente. |
| `asin(x : nombre) : decimal` | Arc sinus. |
| `acos(x : nombre) : decimal` | Arc cosinus. |
| `atan(y : nombre, [x : nombre]) : decimal` | Arc tangente (atan2 avec deux arguments). |
| `exp(x : nombre) : decimal` | Exponentielle. |
| `log(x : nombre, [base : nombre]) : decimal` | Logarithme (népérien par défaut). |
| `pi() : decimal` | π. |
| `type(v) : chaine` | "nul", "logique", "nombre", "chaine", "table", "procedure", "objet" ou "tache". |
| `estnul(v) : logique` | Vrai si v vaut nul. |
| `vide(v) : logique` | Vrai pour nul, faux, 0, une chaîne blanche ou une table sans élément (EMPTY). |
| `sisinon(condition, si_vrai, si_faux)` | Valeur selon la condition ; seule la branche choisie est calculée (IIF). |
| `date() : chaine` | Date du jour, AAAA-MM-JJ. |
| `heure() : chaine` | Heure, HH:MM:SS. |
| `maintenant() : chaine` | Date et heure. |
| `horodatage() : decimal` | Secondes depuis le 1er janvier 1970 (avec décimales). |
| `taille(t : table) : entier` | Nombre d'éléments de la partie liste (#t). |
| `nbéléments(t : table) : entier` | Nombre total d'éléments. |
| `clefs(t : table) : table` | Liste des clefs. |
| `valeurs(t : table) : table` | Liste des valeurs. |
| `aclef(t : table, k) : logique` | Vrai si la clef existe. |
| `copier(t : table) : table` | Copie de premier niveau. |
| `fixermétatable(t : table, mt : table?)` | Donne une métatable ; renvoie t. |
| `obtenirmétatable(t : table) : table?` | La métatable ou nul. |
| `lirebrut(t : table, k)` | Lecture sans métaméthode. |
| `écrirebrut(t : table, k, v)` | Écriture sans métaméthode ; renvoie t. |
| `insérer(t : table, v, [position : entier])` | Ajoute v (à la fin ou à la position) ; renvoie t. |
| `retirer(t : table, [position : entier])` | Enlève et renvoie un élément (le dernier par défaut). |
| `trier(t : table, [@comparer])` | Trie la liste sur place ; renvoie t. |
| `appeler(@proc, ...)` | Appelle une procédure référencée. |
| `json(v) : chaine` | Texte JSON d'une valeur. |
| `dejson(s : chaine)` | Valeur d'un texte JSON (clefs d'objets en majuscules). |
| `requête(sql : chaine, ...) : table` | Liste des lignes d'une requête DuckDB (paramètres « ? », un par argument ou tous dans une liste construite par le programme : `requête(sql, {a, b})`) ; l'interpréteur est libéré pendant l'exécution. |
| `valeursql(sql : chaine, ...)` | Première valeur de la première ligne, ou nul. |
| `sessionsql()` | Nouvelle session SQL (sa propre connexion sur la base) : `s:requête(sql, ...)`, `s:lancer(sql, @FIN, [params])`, `s:annuler()`, `s:occupée()`, `s:durée()`, `s:sql()`, `s:fermer()` (voir 4.1). |
| `interromprebase()` | Interrompt la requête en cours de la base du programme. |
| `ouvrirbase(chemin : chaine) : chaine` | Ouvre une base DuckDB (":memoire:" pour une base en mémoire) ; par défaut donnees.duckdb du dossier du programme. |
| `fermerbase() : logique` | Ferme la base et les zones. |
| `base() : chaine` | Chemin de la base ouverte ("" si aucune). |
| `hachage(s : chaine) : chaine` | Empreinte SHA-256 en hexadécimal (pas pour les mots de passe). |
| `hachermdp(mdp : chaine) : chaine` | Empreinte PBKDF2-SHA256 salée d'un mot de passe. |
| `vérifiermdp(mdp : chaine, empreinte : chaine) : logique` | Vérifie un mot de passe (temps constant). |
| `mdpaléatoire([n : entier]) : chaine` | Mot de passe aléatoire (16 caractères par défaut). |
| `chiffrer(texte : chaine, clé : chaine) : chaine` | Chiffre et authentifie un texte (flux SHA-256 en mode compteur, HMAC-SHA256, nonce aléatoire) ; résultat `"lx1:…"` en base64. |
| `déchiffrer(texte : chaine, clé : chaine) : chaine?` | Texte d'origine d'un `chiffrer()`, ou nul si la clé est mauvaise ou le texte altéré. |
| `uuid() : chaine` | Identifiant unique aléatoire. |
| `fdf([alias : chaine]) : logique` | Fin de fichier de la zone (EOF). |
| `ddf([alias : chaine]) : logique` | Début de fichier (BOF). |
| `numenr([alias : chaine]) : entier` | Numéro de l'enregistrement courant (RECNO). |
| `nbenr([alias : chaine]) : entier` | Nombre d'enregistrements (RECCOUNT). |
| `trouve([alias : chaine]) : logique` | Résultat du dernier chercher / localiser (FOUND). |
| `alias() : chaine` | Alias de la zone courante. |
| `champ(nom : chaine, [alias : chaine])` | Valeur d'un champ par son nom (FIELD). |
| `enregistrement([alias : chaine]) : table` | L'enregistrement courant sous forme de table. |
| `paquet(nom : chaine) : objet` | Charge un paquet : interface, fichier, json, csv, http, reseau, tache... ; à défaut, la bibliothèque Lexis+ `lib/<nom>.lxb` (chapitre 8.1). |
| `bibliothèques() : table` | Bibliothèques Lexis+ disponibles pour `paquet(nom)`, dans l'ordre de recherche : liste de `{nom, chemin, icone}` (`icone` : `<nom>.png` à côté du `.lxb`, ou `""`). |
| `saisir([invite : chaine]) : chaine?` | Lit une ligne saisie (console de l'atelier ou terminal) ; nul en fin d'entrée. |
| `pileerreur() : chaine` | Message et pile d'appels (lignes « source.prg:ligne dans … ») de la dernière erreur capturée par `essayer … capturer`. |

### Paquet `es`

Entrées / sorties : console et fichiers - toujours disponible.

| Appel | Rôle |
| --- | --- |
| `es.écrire(...) : objet` | Écrit les valeurs (sans séparateur ni fin de ligne) sur la sortie : console de l'atelier ou terminal. |
| `es.lire([format : chaine])` | Lit l'entrée : "l" une ligne (défaut), "n" un nombre, "L" une ligne avec sa fin ; nul en fin d'entrée. |
| `es.lignes([chemin : chaine])` | Itérateur sur les lignes d'un fichier (ou de l'entrée) : pour chaque l dans es.lignes(chemin). |
| `es.ouvrir(chemin : chaine, [mode])` | Ouvre un fichier : "l" lecture (défaut), "e" écriture, "a" ajout, "l+", "e+". |
| `es.type(v) : chaine?` | "fichier", "fichier fermé" ou nul. |
| `es.sortie` | Sortie standard. |
| `es.erreur` | Sortie d'erreur. |
| `es.entrée` | Entrée standard. |
| `f:lire([format : chaine])` | Lit : "l", "L", "n", "t" (tout) ou un nombre d'octets ; nul en fin de fichier. |
| `f:écrire(...) : objet` | Écrit des valeurs ; renvoie le fichier. |
| `f:lignes()` | Itérateur sur les lignes restantes. |
| `f:position([origine : chaine], [décalage : entier]) : entier` | Déplace la position ("debut", "courant", "fin") et la renvoie. |
| `f:vider()` | Vide les tampons. |
| `f:fermer() : logique` | Ferme le fichier. |

### Paquet `système`

Système d'exploitation - toujours disponible.

| Appel | Rôle |
| --- | --- |
| `système.temps([date]) : entier` | Heure actuelle (secondes Unix), ou date d'une table {annee, mois, jour, heure, minute, seconde}. |
| `système.horloge() : decimal` | Temps écoulé depuis le lancement, en secondes (horloge monotone). |
| `système.date([format : chaine], [t : table])` | Date formatée : %Y %m %d %H %M %S %A (jour) %B (mois) %F %T %x... ; "*t" renvoie une table ; "!" en tête pour l'heure UTC. |
| `système.écart(t2, t1) : decimal` | Différence en secondes. |
| `système.env(nom : chaine) : chaine?` | Variable d'environnement (nul si absente). |
| `système.fixerenv(nom : chaine, valeur)` | Définit une variable d'environnement. |
| `système.exécuter(commande : chaine) : entier` | Exécute une commande système ; renvoie son code de retour. |
| `système.capturer(commande : chaine) : table` | Exécute une commande ; renvoie {sortie, code}. |
| `système.lancer(commande : chaine, [@LIGNE], [@FIN])` | Lance une commande en arrière-plan (sans fenêtre d'invite sous Windows) ; LIGNE(ev) reçoit chaque ligne de sortie (ev.ligne), FIN(ev) le code de retour (ev.code, ev.arrete). Renvoie un processus : p:ecrire(texte) (entrée standard), p:arreter(), p:actif(), p:code(). |
| `système.supprimer(chemin : chaine) : logique` | Supprime un fichier ou un dossier. |
| `système.renommer(ancien : chaine, nouveau : chaine) : logique` | Renomme un fichier. |
| `système.nomtemporaire() : chaine` | Nom de fichier temporaire. |
| `système.quitter([code : chaine])` | Termine le programme. |
| `système.attendre(secondes : entier)` | Pause (les fenêtres restent réactives). |
| `système.plateforme() : chaine` | "linux", "macosx", "windows"... |
| `système.dossierprogramme() : chaine` | Dossier du programme principal. |
| `système.args` | Arguments du programme ; système.args[0] est le chemin du programme. |

### Paquet `fichier`

Fichiers et dossiers (texte et binaire) - disponible par son nom (`fichier.…`) ou par `paquet("fichier")`.

| Appel | Rôle |
| --- | --- |
| `fichier.lire(chemin : chaine)` | Contenu complet d'un fichier (texte ou binaire). |
| `fichier.lireoctets(chemin : chaine)` | Contenu binaire (les chaînes sont des suites d'octets). |
| `fichier.écrire(chemin : chaine, données) : logique` | Remplace le contenu d'un fichier. |
| `fichier.écrireoctets(chemin : chaine, données)` | Écrit des octets. |
| `fichier.ajouter(chemin : chaine, données)` | Ajoute à la fin d'un fichier. |
| `fichier.lignes(chemin : chaine) : table` | Liste des lignes d'un fichier. |
| `fichier.écrirelignes(chemin : chaine, lignes : table)` | Écrit une liste de lignes. |
| `fichier.existe(chemin : chaine) : logique` | Vrai si le fichier ou le dossier existe. |
| `fichier.estfichier(chemin : chaine) : logique` | Vrai pour un fichier. |
| `fichier.estdossier(chemin : chaine) : logique` | Vrai pour un dossier. |
| `fichier.taille(chemin : chaine) : entier` | Taille en octets. |
| `fichier.liste([dossier : chaine], [recursif : logique])` | Noms contenus dans un dossier (les dossiers finissent par /). |
| `fichier.créerdossier(chemin : chaine) : logique` | Crée un dossier (et ses parents). |
| `fichier.supprimer(chemin : chaine) : logique` | Supprime un fichier ou un dossier (récursif). |
| `fichier.copier(source, destination) : logique` | Copie (dossiers récursivement). |
| `fichier.déplacer(source, destination) : logique` | Déplace ou renomme. |
| `fichier.infos(chemin : chaine)` | Table {taille, genre ("fichier" ou "dossier"), modifie, cree} ou nul. |
| `fichier.courant() : chaine` | Dossier courant. |
| `fichier.changer(dossier : chaine) : logique` | Change de dossier courant. |
| `fichier.joindre(a, b, ...) : chaine` | Assemble des chemins. |
| `fichier.nom(chemin : chaine) : chaine` | Nom du fichier. |
| `fichier.dossier(chemin : chaine) : chaine` | Dossier parent. |
| `fichier.extension(chemin : chaine) : chaine` | Extension. |
| `fichier.absolu(chemin : chaine) : chaine` | Chemin absolu. |
| `fichier.dossiertemp() : chaine` | Dossier temporaire. |
| `fichier.dossierperso() : chaine` | Dossier personnel. |
| `fichier.protéger(chemin : chaine) : logique` | Réserve le fichier à son propriétaire (droits 0600 sous Linux et macOS). |
| `fichier.lirebloc(chemin : chaine, position : entier, taille : entier, [{lignes=, texte=, coupe=}])` | Lit au plus `taille` octets à partir de `position` (octets, à partir de 0) sans charger le fichier : `{texte, début, fin, lignes, taille, coupées, nuls}`. `lignes = vrai` (défaut) : le bloc commence et finit sur des débuts de ligne ; `texte = vrai` (défaut) : UTF-8 assaini (octets invalides → U+FFFD, NUL → « · ») ; `coupe = n` : lignes de plus de n octets coupées ; `nuls` : nombre d'octets nuls (fichier binaire). |
| `fichier.compterlignes(chemin : chaine, [début : entier], [longueur : entier])` | Nombre de fins de ligne dans une zone du fichier (lecture par blocs de 4 Mo). |
| `fichier.positionligne(chemin : chaine, ligne, [octet], [ligne_de_départ])` | Position (octet) du début d'une ligne, en partant d'un point connu (défaut : début du fichier, ligne 1) ; nul au-delà de la fin. |
| `fichier.rechercher(chemin : chaine, motif : chaine, [début : entier], [{casse=, arrière=, limite=}])` | Cherche un texte dans un fichier de toute taille : `{position, suite}` ; `position` nul si le motif est absent de la zone parcourue, `suite` : où reprendre (nul à la fin) ; `limite` : octets parcourus au plus par appel (recherche progressive). |

### Paquet `binaire`

Données binaires - disponible par son nom (`binaire.…`) ou par `paquet("binaire")`.

| Appel | Rôle |
| --- | --- |
| `binaire.coder(format : chaine, ...) : chaine` | Code des valeurs en binaire. Format : < petit-boutiste, > gros-boutiste, b/B 8 bits, h/H 16, i/I 32 (iN : N octets), l/L/j/J 64, f flottant 32, d flottant 64, z chaîne terminée par zéro, s chaîne préfixée par sa longueur, cN chaîne de N octets, x octet nul. |
| `binaire.décoder(format : chaine, données, [position : entier])` | Décode ; renvoie la liste des valeurs, avec le champ suite (position suivante). |
| `binaire.taille(format : chaine) : entier` | Taille d'un format fixe. |
| `binaire.hex(données) : chaine` | Représentation hexadécimale. |
| `binaire.dehex(hex) : chaine` | Octets à partir de l'hexadécimal. |
| `binaire.et(a, b, ...) : entier` | Et bit à bit (entiers). |
| `binaire.ou(a, b, ...) : entier` | Ou bit à bit. |
| `binaire.oux(a, b, ...) : entier` | Ou exclusif bit à bit. |
| `binaire.non(a, [bits]) : entier` | Complément bit à bit, limité à bits bits (64 par défaut) : binaire.non(0x10, 8) vaut 0xef. |
| `binaire.décaler(a, n : entier) : entier` | Décalage : à gauche si n > 0, à droite (logique) si n < 0. |
| `binaire.bit(a, n : entier) : logique` | Vrai si le bit n (0 = poids faible) de a vaut 1. |
| `binaire.masquer(a, valeur, masque) : entier` | Remplace dans a les bits du masque par ceux de valeur. |
| `binaire.longueur(données) : entier` | Longueur en octets (#chaine compte les caractères UTF-8). |
| `binaire.octet(données, [i : entier]) : entier?` | Valeur (0-255) de l'octet i (à partir de 1) ; nul hors limites. |
| `binaire.crc32(données) : entier` | Somme de contrôle CRC-32 (celle de zip et PNG). |
| `binaire.extraire(données, début : entier, [n : entier]) : chaine` | Sous-chaîne d'octets : n octets (tous par défaut) à partir de l'octet début (à partir de 1). |
| `binaire.octets(données, [début : entier, n : entier]) : table` | Liste des valeurs des octets. |
| `binaire.depuisoctets(liste : table) : chaine` | Chaîne d'octets à partir d'une liste de valeurs (0-255). |
| `binaire.mots(données) : table` | Liste des mots de 16 bits petit-boutistes. |
| `binaire.depuismots(liste : table) : chaine` | Mots de 16 bits petit-boutistes à partir d'une liste. |

### Paquet `json`

JSON - disponible par son nom (`json.…`) ou par `paquet("json")`.

| Appel | Rôle |
| --- | --- |
| `json.encoder(valeur, [joli]) : chaine` | Texte JSON ; une liste 1..n devient un tableau, sinon un objet (joli = vrai : indenté). |
| `json.décoder(texte : chaine, [exact : logique])` | Valeur Lexis+ ; les clefs d'objets sont mises en majuscules sauf si exact = vrai. |
| `json.lire(chemin : chaine, [exact : logique])` | Lit et décode un fichier JSON. |
| `json.écrire(chemin : chaine, valeur, [joli]) : logique` | Encode et écrit un fichier JSON (indenté par défaut). |
| `json.nul` | Valeur représentant null dans les données à encoder. |

### Paquet `csv`

Fichiers CSV - disponible par son nom (`csv.…`) ou par `paquet("csv")`.

| Appel | Rôle |
| --- | --- |
| `csv.analyser(texte : chaine, [options : table])` | Liste des lignes d'un texte CSV. options : sep (","), entete (faux : lignes = listes ; vrai : lignes = tables par nom de colonne, et lignes.entête donne les noms), convertir (vrai : nombres convertis). |
| `csv.lire(chemin : chaine, [options : table])` | Lit un fichier CSV (mêmes options). |
| `csv.encoder(lignes : table, [options : table]) : chaine` | Texte CSV. options : sep, entete (liste des colonnes, ou vrai pour les déduire). |
| `csv.écrire(chemin : chaine, lignes : table, [options : table]) : logique` | Écrit un fichier CSV. |

### Paquet `réseau`

Sockets TCP/UDP - disponible par son nom (`réseau.…`) ou par `paquet("reseau")`.

| Appel | Rôle |
| --- | --- |
| `réseau.connecter(hôte : chaine, port : entier, [options : table])` | Connexion TCP. options : tls (vrai pour TLS, -d:ssl), delai (secondes). |
| `réseau.écouter(port : entier, [hôte : chaine])` | Socket serveur TCP. |
| `réseau.udp([port : entier], [hôte : chaine])` | Socket UDP, éventuellement lié à un port. |
| `réseau.résoudre(hôte : chaine) : chaine` | Adresse IP d'un nom. |
| `réseau.nomhôte() : chaine` | Nom de la machine. |
| `s:envoyer(données)` | Envoie des octets ; renvoie le nombre envoyé. |
| `s:recevoir([mode]) : chaine?` | Reçoit : "l" une ligne (défaut), "t" tout jusqu'à la fermeture, ou un nombre d'octets ; nul si la connexion est fermée. |
| `s:délai(secondes : entier)` | Délai maximal des réceptions (nul = aucun). |
| `s:accepter()` | Attend un client (socket serveur) ; renvoie son socket. |
| `s:envoyervers(données, port : entier, hôte : chaine) : logique` | Envoi UDP. |
| `s:recevoirde([taille : entier]) : table` | Réception UDP : {donnees, adresse, port}. |
| `s:distant() : table` | {adresse, port} de l'autre extrémité. |
| `s:fermer() : logique` | Ferme le socket. |

### Paquet `http`

Client HTTP/HTTPS - disponible par son nom (`http.…`) ou par `paquet("http")`.

| Appel | Rôle |
| --- | --- |
| `http.lire(url : chaine, [entêtes : table])` | Requête GET ; renvoie le corps de la réponse. |
| `http.envoyer(url : chaine, corps : chaine, [entêtes : table])` | Requête POST ; renvoie le corps de la réponse. |
| `http.requête{méthode=, url=, entêtes=, corps=, délai=} : table` | Requête quelconque ; renvoie {statut, raison, corps, entêtes} (en-têtes en minuscules : r.entêtes["content-type"]). |
| `http.télécharger(url : chaine, chemin : chaine)` | Télécharge dans un fichier ; renvoie le statut. |
| `http.encoder(texte \| table) : chaine` | Encodage d'URL (une table devient a=1&b=2). |
| `http.décoder(texte : chaine) : chaine` | Décodage d'URL. |

### Paquet `ftp`

Client FTP - disponible par son nom (`ftp.…`) ou par `paquet("ftp")`.

| Appel | Rôle |
| --- | --- |
| `ftp.connecter{hôte=, port=21, utilisateur="anonymous", motdepasse=""}` | Ouvre une session FTP (mode passif). |
| `c:liste([chemin : chaine], [détail]) : table` | Noms des fichiers (détail = vrai : format détaillé). |
| `c:lire(distant, [local])` | Télécharge : renvoie les données, ou les écrit dans le fichier local. |
| `c:envoyer(local_ou_donnees, [distant], [sontdesdonnees])` | Envoie un fichier local (ou des données). |
| `c:dossier(chemin : chaine) : logique` | Change de dossier distant. |
| `c:courant() : chaine` | Dossier distant courant. |
| `c:créerdossier(chemin : chaine) : logique` | Crée un dossier. |
| `c:supprimerdossier(chemin : chaine) : logique` | Supprime un dossier. |
| `c:supprimer(chemin : chaine) : logique` | Supprime un fichier. |
| `c:renommer(ancien : chaine, nouveau : chaine) : logique` | Renomme. |
| `c:fermer() : logique` | Ferme la session. |

### Paquet `ssh`

SSH (client OpenSSH) - disponible par son nom (`ssh.…`) ou par `paquet("ssh")`.

| Appel | Rôle |
| --- | --- |
| `ssh.connecter{hôte=, utilisateur=, port=22, clef=, motdepasse=, options={}}` | Ouvre une session (vérifie la connexion). Authentification par clef ; motdepasse demande sshpass. |
| `ssh.exécuter{hôte=, utilisateur=, commande=, ...}` | Exécute une commande sans garder de session : {sortie, code}. |
| `session:exécuter(commande : chaine)` | Exécute une commande distante : {sortie, code}. |
| `session:lire(distant, [local])` | Télécharge un fichier ou dossier (scp). |
| `session:envoyer(local, [distant])` | Envoie un fichier ou dossier (scp). |
| `session:liste([chemin : chaine]) : table` | Noms d'un dossier distant (sftp). |
| `session:créerdossier(chemin : chaine) : logique` | Crée un dossier distant (sftp). |
| `session:supprimerdossier(chemin : chaine) : logique` | Supprime un dossier distant (sftp). |
| `session:supprimer(chemin : chaine) : logique` | Supprime un fichier distant (sftp). |
| `session:renommer(ancien : chaine, nouveau : chaine) : logique` | Renomme (sftp). |

### Paquet `sftp`

SFTP : mêmes sessions que ssh - disponible par son nom (`sftp.…`) ou par `paquet("sftp")`.

| Appel | Rôle |
| --- | --- |
| `sftp.connecter{hôte=, utilisateur=, port=22, clef=, motdepasse=}` | Ouvre une session de transfert (identique à ssh.connecter). |

### Paquet `sqlite`

Bases SQLite - disponible par son nom (`sqlite.…`) ou par `paquet("sqlite")`.

| Appel | Rôle |
| --- | --- |
| `sqlite.ouvrir(chemin : chaine)` | Ouvre (ou crée) une base ; ":memoire:" pour une base en mémoire. |
| `sqlite.version() : chaine` | Version de la bibliothèque SQLite. |
| `db:exécuter(sql, ...)` | Exécute une instruction avec paramètres « ? » ; renvoie le nombre de lignes modifiées. Sans paramètre, accepte plusieurs instructions séparées par « ; ». |
| `db:requête(sql : chaine, ...) : table` | Liste des lignes ; chaque ligne est une table colonne (majuscules) -> valeur. |
| `db:premier(sql, ...)` | Première ligne ou nul. |
| `db:lignes(sql : chaine, ...)` | Itérateur sur les lignes : pour chaque r dans db:lignes(sql) ... suivant. |
| `db:dernierid() : entier` | Identifiant de la dernière ligne insérée. |
| `db:modifications() : entier` | Lignes modifiées par la dernière instruction. |
| `db:transaction(@proc)` | Appelle proc(db) dans une transaction (annulée en cas d'erreur). |
| `db:fermer() : logique` | Ferme la base. |

### Paquet `firebird`

Bases Firebird 3 à 5 (pilote réseau natif, sans fbclient) - disponible par son nom (`firebird.…`) ou par `paquet("firebird")`.

| Appel | Rôle |
| --- | --- |
| `firebird.connecter(base, utilisateur : chaine, motdepasse : chaine[, options : table])` | Connexion : "serveur:/chemin/base.fdb", "serveur/3050:alias" ou fichier local. Accepte aussi une table {base=, hote=, port=, utilisateur=, motdepasse=, role=, jeu="UTF8", isolation=, attente=, chiffrement=vrai\|faux\|"exige"}. Sans hôte, le serveur local (localhost:3050) est utilisé. |
| `firebird.créer(base, utilisateur : chaine, motdepasse : chaine[, {taillepage=8192, jeu="UTF8"}])` | Crée une base puis s'y connecte. |
| `firebird.version() : chaine` | Version du pilote natif. |
| `firebird.disponible() : logique` | Toujours vrai : le pilote est intégré (aucune bibliothèque cliente requise). |
| `db:exécuter(sql, ...)` | Exécute une instruction avec paramètres « ? » ; renvoie le nombre de lignes modifiées. Sans paramètre, accepte un script d'instructions séparées par « ; » (hors blocs PSQL). |
| `db:requête(sql : chaine, ...) : table` | Liste des lignes ; chaque ligne est une table colonne (majuscules) -> valeur. Accepte INSERT ... RETURNING et EXECUTE PROCEDURE. |
| `db:premier(sql, ...)` | Première ligne ou nul. |
| `db:valeur(sql : chaine, ...)` | Première colonne de la première ligne ou nul. |
| `db:résultat(sql : chaine, ...) : table` | Résultat complet d'une instruction : {colonnes = noms dans l'ordre, lignes, modifications, genre = "selection", "procedure", "modification", "definition" ou "autre", tronque}. |
| `db:lignes(sql : chaine, ...)` | Itérateur sur les lignes : pour chaque r dans db:lignes(sql) ... suivant. |
| `db:modifications() : entier` | Lignes modifiées par le dernier executer(). |
| `db:séquence(nom : chaine[, pas=1])` | Valeur suivante d'une séquence (générateur). |
| `db:transaction(@proc[, options : table])` | Appelle proc(db) dans une transaction (validée, ou annulée en cas d'erreur). |
| `db:début([{isolation="lecturevalidee"\|"instantane"\|"serialisable", lecture=faux, attente=vrai\|faux\|secondes}]) : logique` | Commence une transaction explicite. |
| `db:valider() : logique` | Valide la transaction explicite. |
| `db:annuler() : logique` | Annule la transaction explicite. |
| `db:entransaction() : logique` | Vrai si une transaction explicite est en cours. |
| `db:tables() : table` | Tables de l'utilisateur. |
| `db:colonnes(table)` | Colonnes d'une table : {nom=, type=, longueur=, echelle=, obligatoire=}. |
| `db:serveur()` | Version du serveur. |
| `db:fermer() : logique` | Ferme la connexion (une transaction explicite non validée est annulée). |

### Paquet `lucene`

Index de recherche plein texte (Lucene++) - disponible par son nom (`lucene.…`) ou par `paquet("lucene")`.

| Appel | Rôle |
| --- | --- |
| `lucene.ouvrir([dossier : chaine], [{analyseur=, schéma=, créer=vrai}])` | Ouvre (ou crée) l'index Lucene du dossier (relatif : au dossier du programme) ; sans dossier, index en mémoire. analyseur : "standard" (défaut), "francais", "anglais", "allemand", "espagnol", "italien", "portugais", "neerlandais", "russe", "bresilien", "simple", "espaces". schéma : {champ = type} avec les types "texte" (analysé, stocké), "cle" (valeur exacte, identifiant, tri), "entier", "reel" (intervalles, tri), "stocke" (non indexé), "index" (analysé, non stocké). Un champ absent du schéma prend son type à la première valeur (texte, entier, reel). Schéma et analyseur sont enregistrés dans l'index. |
| `lucene.configurer({bibliothèque=}) : logique` | Avant le premier usage : chemin (ou dossier) de la bibliothèque wdlexis_lucene. Faux si elle est déjà chargée. |
| `lucene.disponible() : logique` | Vrai si la bibliothèque Lucene++ (wdlexis_lucene) est trouvée. |
| `lucene.erreur()` | Pourquoi Lucene n'est pas disponible (nul sinon). |
| `lucene.version()` | Version de Lucene++ (ex. "Lucene++ 3.0.9"). |
| `idx:ajouter(document) : logique` | Ajoute un document : table champ = valeur (texte, nombre, booléen, ou liste pour un champ à plusieurs valeurs). |
| `idx:remplacer(document, [champ]) : logique` | Remplace le document de même clé (premier champ « cle » du schéma, ou champ) ou l'ajoute. |
| `idx:supprimer(requête : chaine) \| idx:supprimer(champ, valeur) : logique` | Supprime les documents trouvés par la requête, ou ceux dont le champ vaut exactement valeur. |
| `idx:chercher([requête : chaine], [{max=10, début=0, tri=, inverse=faux, champs=}])` | Recherche (syntaxe Lucene : mots, "phrase exacte", champ:mot, ET/OU via AND OR NOT + -, joker* et ?, flou~, intervalles annee:[1800 TO 1900], annee:{1800 TO *}). Tous les mots sont requis par défaut ; sans champ, les champs « texte » sont interrogés (ou ceux de champs). Renvoie {total, resultats} ; chaque résultat : {score, numero, document}. tri : champ cle, entier ou reel (défaut : pertinence). |
| `idx:compter([requête : chaine])` | Nombre de documents trouvés. |
| `idx:analyser(requête : chaine)` | Requête Lucene produite (après analyse), pour comprendre un résultat. |
| `idx:termes(champ, [préfixe : chaine], [max=20])` | Termes indexés d'un champ (après analyse) avec leur nombre de documents : {terme, documents} ; utile pour l'autocomplétion. |
| `idx:nombre()` | Nombre de documents de l'index. |
| `idx:schéma()` | Types des champs : {champ = type}. |
| `idx:valider()` | Enregistre les modifications sur disque (commit) ; les recherches les voient déjà. |
| `idx:vider()` | Supprime tous les documents. |
| `idx:optimiser()` | Fusionne les segments (index plus compact, recherches plus rapides). |
| `idx:fermer() : logique` | Valide puis ferme l'index (automatique à la fin du programme). |

### Paquet `archive`

Archives zip, tar, tar.gz et gzip, en Nim pur - disponible par son nom (`archive.…`) ou par `paquet("archive")`.

| Appel | Rôle |
| --- | --- |
| `archive.ouvrir(chemin : chaine)` | Ouvre une archive .zip, .tar, .tar.gz (.tgz) ou .gz (format reconnu au contenu) ; renvoie une archive. |
| `archive.créer(chemin : chaine, [{format=, niveau=6, commentaire=}])` | Crée une archive à remplir (format d'après l'extension : .zip, .tar, .tar.gz, .tgz, .gz ; ou format = "zip", "tar", "targz", "gzip") ; niveau de compression 0 (stocké) à 9. Renvoie un archiveur, à fermer par w:fermer(). |
| `archive.compresser(sources, chemin : chaine, [{format=, niveau=, racine=, motif=}]) : entier` | Crée une archive en une fois à partir d'un fichier, d'un dossier ou d'une liste ; racine : dossier de tête dans l'archive ; motif : "*.prg" ou liste de motifs (fichiers des dossiers retenus). Renvoie le nombre d'entrées. |
| `archive.extraire(chemin : chaine, [dossier : chaine], [motif \| {noms} \| {motif=, écraser=vrai, aplatir=faux}])` | Extrait tout ou partie d'une archive (dossier courant par défaut) ; renvoie la liste des fichiers écrits. Les chemins dangereux (.., absolus) sont refusés, les liens ignorés. |
| `archive.liste(chemin : chaine) : table` | Contenu d'une archive : liste de {nom, chemin, taille, compresse, date, dossier, mode, lien}. |
| `archive.format(chemin : chaine) : chaine` | "zip", "tar", "targz", "gzip" ou nul. |
| `archive.gzip(données, [niveau : entier]) : chaine` | Compresse des données au format gzip. |
| `archive.gunzip(données) : chaine` | Décompresse des données gzip (membres successifs acceptés). |
| `archive.gzipfichier(source, [destination], [niveau : entier]) : chaine` | Compresse un fichier (destination : source.gz) ; renvoie la destination. |
| `archive.gunzipfichier(source, [destination]) : chaine` | Décompresse un fichier .gz ; renvoie la destination. |
| `archive.deflate(données, [niveau : entier]) : chaine` | Flux deflate brut (RFC 1951). |
| `archive.inflate(données) : chaine` | Décompresse un flux deflate brut. |
| `archive.zlib(données, [niveau : entier]) : chaine` | Flux zlib (RFC 1950). |
| `archive.dezlib(données) : chaine` | Décompresse un flux zlib. |
| `archive.crc32(données) : entier` | Somme CRC-32 (entier). |
| `archive.adler32(données) : entier` | Somme Adler-32 (entier). |
| `archive.correspond(motif : chaine, nom : chaine) : logique` | Vrai si le nom correspond au motif (* et ?, sans distinction de casse ; un motif sans / s'applique aussi au seul nom du fichier). |
| `a:liste([motif : chaine]) : table` | Entrées : liste de {nom, chemin, taille, compresse, date (secondes Unix), dossier, mode, lien}. |
| `a:noms()` | Noms des fichiers (sans les dossiers). |
| `a:nombre() : entier` | Nombre d'entrées. |
| `a:existe(nom : chaine) : logique` | Vrai si l'entrée existe. |
| `a:infos(nom : chaine)` | Fiche d'une entrée ou nul. |
| `a:lire([nom : chaine])` | Contenu d'une entrée (texte ou octets), nul si elle n'existe pas ; sans nom pour un .gz. |
| `a:extraire([dossier : chaine], [motif \| {noms} \| {motif=, écraser=, aplatir=}])` | Extrait tout ou partie ; renvoie la liste des fichiers écrits. |
| `a:extrairefichier(nom : chaine, chemin : chaine) : logique` | Extrait une entrée vers un fichier ; faux si elle n'existe pas. |
| `a:format() : chaine` | "zip", "tar", "targz" ou "gzip". |
| `a:chemin() : chaine` | Chemin de l'archive. |
| `a:commentaire() : chaine` | Commentaire d'une archive zip. |
| `a:fermer()` | Ferme l'archive (automatique à la fin du programme). |
| `w:ajouter(source \| {sources}, [nom_dans_archive \| {nom=, motif=}]) : entier` | Ajoute un fichier, ou un dossier et son contenu ; renvoie le nombre d'entrées ajoutées. |
| `w:ajoutertexte(nom : chaine, contenu : chaine, [date]) : logique` | Ajoute une entrée à partir d'un texte ou d'octets. |
| `w:ajouterdossier(nom : chaine) : logique` | Ajoute un dossier vide. |
| `w:nombre() : entier` | Nombre d'entrées ajoutées. |
| `w:contient(nom : chaine) : logique` | Vrai si l'entrée a déjà été ajoutée. |
| `w:fermer()` | Écrit l'archive et la ferme ; renvoie sa taille en octets (fait aussi à la fin du programme). |

### Paquet `mqtt`

Protocole MQTT 3.1.1 (client et serveur), en Nim pur - disponible par son nom (`mqtt.…`) ou par `paquet("mqtt")`.

| Appel | Rôle |
| --- | --- |
| `mqtt.connecter([hôte : chaine], [port : entier], [{id=, utilisateur=, motdepasse=, tls=, maintien=60, propre=vrai, testament=, reconnecter=, délai=10}])` | Connexion à un serveur MQTT (port 1883, 8883 en TLS) ; renvoie un client. id : identifiant (aléatoire par défaut) ; maintien : secondes entre deux signes de vie ; propre = faux : session persistante (abonnements et messages QoS 1-2 gardés par le serveur) ; testament = {sujet=, message=, qos=, retenu=} : publié par le serveur si la connexion se perd ; reconnecter = vrai : reconnexion et réabonnement automatiques ; délai : attente maximale des réponses (secondes). |
| `mqtt.serveur([port=1883], [{hôte="0.0.0.0", utilisateurs={nom=motdepasse}, anonymes=vrai, file=1000}])` | Démarre un serveur MQTT (broker) sur son propre fil d'exécution : messages retenus, testaments, QoS 0 à 2, sessions persistantes (file : messages gardés par client absent), comptes (anonymes = faux : compte obligatoire). Port 0 : port libre choisi par le système. Arrêté à la fin du programme. |
| `mqtt.correspond(filtre, sujet : chaine) : logique` | Vrai si le sujet correspond au filtre (+ : un niveau, # : tous les niveaux suivants). |
| `c:publier(sujet : chaine, message : chaine, [{qos=0, retenu=faux, attendre=vrai}]) : logique` | Publie un message (texte, octets ; une table est encodée en JSON). QoS 1 et 2 : attend l'accusé du serveur (attendre = faux : sans attendre). retenu : le serveur garde le dernier message du sujet pour les futurs abonnés (message vide : l'efface). Aussi c:publier(sujet, message, qos, retenu). |
| `c:abonner(filtre \| {filtres}, [qos], [@procédure]) : table` | S'abonne (jokers + et #) ; la procédure reçoit chaque message {sujet, message, qos, retenu, doublon, horodatage} lors de c:traiter() ou c:attendre(). Renvoie la QoS accordée (faux si refusé), une liste pour plusieurs filtres. |
| `c:désabonner(filtre \| {filtres}) : logique` | Se désabonne. |
| `c:abonnements() : table` | Liste de {filtre, qos, procedure}. |
| `c:traiter([délai=0]) : entier` | Reçoit les messages arrivés (attente au plus délai secondes) et les distribue aux procédures des abonnements (ou à c:surmessage) ; maintient la connexion. Renvoie le nombre de messages distribués. À appeler régulièrement, par exemple par une minuterie. |
| `c:attendre(secondes : entier) : entier` | Traite les messages pendant la durée donnée (programmes sans fenêtre) ; renvoie le nombre distribué. |
| `c:recevoir([délai : entier])` | Message suivant sans procédure associée (attente au plus délai secondes ; sans délai : jusqu'à l'arrivée d'un message) ; nul sinon. |
| `c:enattente() : entier` | Nombre de messages reçus non encore lus. |
| `c:surmessage(@procédure) : logique` | Procédure appelée pour les messages qu'aucune procédure d'abonnement ne prend. |
| `c:surétat(@procédure) : logique` | Procédure appelée avec "deconnecte" ou "reconnecte" quand la connexion change. |
| `c:connecte() : logique` | Vrai si la connexion est ouverte. |
| `c:reconnecter() : logique` | Rouvre la connexion et rétablit les abonnements. |
| `c:déconnecter() : logique` | Ferme proprement la connexion (sans testament). |
| `c:ping() : decimal` | Aller-retour avec le serveur, en secondes. |
| `c:infos() : table` | {id, hote, port, tls, connecte, recus, envoyes, enattente, abonnements, session, erreur}. |
| `s:arrêter() : logique` | Arrête le serveur. |
| `s:actif() : logique` | Vrai tant que le serveur fonctionne. |
| `s:port() : entier` | Port d'écoute. |
| `s:clients()` | Clients et sessions : liste de {id, adresse, connecte, utilisateur, enattente, abonnements = {{filtre, qos}}}. |
| `s:statistiques() : table` | {clients, recus, distribues, connexions, retenus, duree, actif}. |
| `s:journal([tout]) : table` | Lignes du journal (connexions, abonnements, testaments) apparues depuis le dernier appel ; tout = vrai : tout le journal. |

### Paquet `document`

Texte des documents (PDF, HTML, Markdown, DOCX, ODT, EPUB), passages, mots-clés, concepts, en Nim pur - disponible par son nom (`document.…`) ou par `paquet("document")`.

| Appel | Rôle |
| --- | --- |
| `document.lire(chemin : chaine, [{pages=}]) : table` | Lit un document et en extrait le texte : PDF (Nim pur : polices, ToUnicode, flux compressés ; pas les pages scannées), HTML, Markdown, texte, DOCX, ODT, PPTX, EPUB. Renvoie {texte, titre, auteur, type, chemin, taille, langue, mots, pages, textepages}. pages : nombre maximal de pages PDF lues. |
| `document.texte(chemin : chaine) : chaine` | Texte seul d'un document. |
| `document.pdf(chemin : chaine, [pages]) : table` | Texte d'un PDF : {texte, pages (liste, une entrée par page), titre, auteur, nombre}. |
| `document.html(html : chaine, [url : chaine]) : table` | Texte d'une page HTML (contenu principal, sans scripts ni menus) : {texte, titre, description, liens = {{texte, url}}} ; url : adresse de la page, pour rendre les liens absolus. |
| `document.markdown(texte : chaine) : chaine` | Texte brut d'un document Markdown (sans balisage). |
| `document.entités(texte : chaine) : chaine` | Remplace les entités HTML (&eacute; &#233; &amp;...). |
| `document.langue(texte : chaine) : chaine` | Langue probable : "fr", "en", "de", "es", "it" ou "". |
| `document.mots(texte : chaine, [tous])` | Mots en minuscules (élisions retirées) ; sans les mots vides (le, de, the...) sauf si tous = vrai. |
| `document.clé(mot : chaine) : chaine` | Clef de comparaison d'un mot : minuscules, sans accents, sans pluriel simple (« Données » -> « donnee »). |
| `document.phrases(texte : chaine)` | Liste des phrases. |
| `document.découper(texte : chaine, [{taille=900, chevauchement=150}]) : table` | Passages d'environ taille caractères, coupés entre paragraphes ou phrases et qui se recouvrent : liste de {texte, debut, fin, numero}. |
| `document.motsclés(texte : chaine, [max=20]) : table` | Termes caractéristiques d'un texte (mots et expressions) : {terme, cle, nombre}. |
| `document.concepts(passages, [{max=40, min=2, liens=4, seuil=0.12}]) : table` | Carte des concepts d'un ensemble de passages (textes ou {texte=, source=}) : {concepts = {{terme, cle, poids (0 à 1), frequence, passages, sources}}, liens = {{a, b, poids, nombre}}} ; a et b sont des clefs de concepts, reliés quand ils apparaissent dans les mêmes passages. |
| `document.disposer(noeuds, liens, [{largeur=1200, hauteur=800, itérations=300}]) : table` | Disposition d'un graphe par forces (noeuds : identifiants ou {id=, taille=, x=, y=} ; liens : {a=, b=, poids=}) ; renvoie {id = {x, y}}. Des nœuds déjà placés (x, y) bougent peu : une carte qui grandit reste reconnaissable. |
| `document.extraits(textes, question : chaine, [n=3]) : table` | Phrases les plus proches d'une question (termes communs pondérés par leur rareté) : liste de {phrase, source, score}. textes : texte ou liste de {texte=, source=}. |

### Paquet `wdreka`

Solveur de contraintes CP-SAT de wdreka (langage NCP), en Nim pur - disponible par son nom (`wdreka.…`) ou par `paquet("wdreka")`.

| Appel | Rôle |
| --- | --- |
| `wdreka.modèle(texte : chaine)` | Compile un modèle NCP (var, let, const, constraint, forall, solve satisfy \| minimize \| maximize \| all ; contraintes alldifferent, cumulative, disjunctive, reservoir, windows, table, circuit, count, sum, min, max…). Erreur « wdreka : ligne N : … » si le texte est incorrect. |
| `wdreka.résoudre(texte : chaine, [options : table])` | Compile et résout en une fois ; le résultat a en plus le champ modele. |
| `wdreka.vérifier(texte : chaine) : table?` | nul si le modèle se compile, sinon {ligne, message}. |
| `m:résoudre([{délai=0, solutions=0, solution=@proc}])` | Résout : délai en secondes (0 : sans limite), nombre maximal de solutions (solve all), procédure appelée à chaque solution ou amélioration avec {solution, objectif, duree} (renvoyer faux arrête). Renvoie {statut, solutions, complet, genre, objectif, duree, statistiques} ; statut : optimal, solution, toutes, infaisable, temps, arrete. |
| `m:valeur(nom : chaine)` | Valeur d'un nom du modèle dans la dernière solution : entier, booléen, ou liste (tableaux, imbriqués s'ils ont plusieurs dimensions) ; nul sans solution. |
| `m:vrais(nom : chaine) : table` | Indices (base 0) des éléments vrais d'un tableau booléen ; pour un tableau à plusieurs dimensions, leurs coordonnées {i, j, …}. |
| `m:contient(nom : chaine) : logique` | Vrai si le modèle définit ce nom. |
| `m:noms()` | Noms qui dépendent des variables de décision. |
| `m:objectif() : entier?` | Objectif de la dernière solution (nul sans objectif). |
| `m:bornes() : entier` | Bornes connues de l'objectif (deux valeurs). |
| `m:progression() : table` | Pendant ou après la résolution (depuis un autre gestionnaire, par exemple une minuterie) : {encours, solutions, objectif, duree, conflits, decisions, statut}. |
| `m:arrêter() : logique` | Arrête la résolution en cours ; la meilleure solution trouvée est gardée. |
| `m:statistiques() : table` | Taille et effort : {booleens, entiers, clauses, propagateurs, apprises, conflits, decisions, propagations, redemarrages}. |
| `m:texte() : chaine` | Texte NCP du modèle. |

### Paquet `usb`

Accès direct aux périphériques USB (libusb-1.0) : pilotes en espace utilisateur - disponible par son nom (`usb.…`) ou par `paquet("usb")`.

| Appel | Rôle |
| --- | --- |
| `usb.disponible() : logique` | Vrai si la bibliothèque libusb-1.0 est chargée (voir usb.erreur()). |
| `usb.erreur() : chaine` | Raison pour laquelle libusb n'a pas pu être chargée ("" sinon). |
| `usb.périphériques([vendeur, produit]) : table` | Liste des périphériques : {bus, adresse, vendeur, produit, id ("04a9:190e"), version (bcdDevice), usb (bcdUSB), classe, vitesse}. |
| `usb.ouvrir(vendeur, produit, [{bus=, adresse=, interface=0, réclamer=vrai, configuration=}])` | Ouvre le premier périphérique correspondant (nul s'il est absent) et réclame son interface (le pilote du système est détaché sous Linux). Erreur explicite si l'accès est refusé. |
| `p:descripteur() : table` | Description : bus, adresse, vendeur, produit, version, vitesse, fabricant, nom, serie. |
| `p:points() : table` | Points de terminaison de la configuration active : {adresse, sens (entree, sortie), genre (controle, isochrone, bulk, interruption), taille, interface}. |
| `p:configuration([n : entier]) : entier` | Configuration active (la change si n est donné). |
| `p:réclamer([interface]) : logique` | Réclame une interface (0 par défaut). |
| `p:libérer([interface]) : logique` | Libère une interface. |
| `p:contrôle(type, requête : chaine, valeur, index : entier, données \| longueur, [délai_ms=5000])` | Transfert de contrôle. Sens donné par le bit 7 de type : entrant (0x80) → renvoie les octets lus (longueur demandée) ; sortant → envoie données (octets) et renvoie le nombre envoyé. |
| `p:lire(point, longueur : entier, [délai_ms=30000])` | Transfert bulk entrant : renvoie les octets reçus (au plus longueur). |
| `p:écrire(point, données, [délai_ms=30000])` | Transfert bulk sortant : renvoie le nombre d'octets envoyés. |
| `p:interruption(point, longueur : entier, [délai_ms=1000])` | Transfert d'interruption entrant ; nul si rien n'arrive dans le délai. |
| `p:débloquer(point) : logique` | Efface l'état bloqué (halt) d'un point de terminaison. |
| `p:réinitialiser() : logique` | Réinitialise le périphérique (réénumération USB). |
| `p:tracer([chemin : chaine]) : logique` | Journalise chaque transfert dans un fichier (sans chemin : arrête) ; utile pour comparer avec une capture usbmon ou Wireshark. |
| `p:statistiques() : table` | {transferts, octetslus, octetsecrits, ouvert}. |
| `p:fermer() : logique` | Libère les interfaces et ferme le périphérique (fait aussi à la fin du programme). |

### Paquet `série`

Ports série (USB-série CH340, CP210x, FTDI, ACM, COM) : GRBL, Arduino, modems - disponible par son nom (`série.…`) ou par `paquet("série")`.

| Appel | Rôle |
| --- | --- |
| `série.ports()` | Ports présents : {chemin ("/dev/ttyUSB0", "COM3"), description ("USB-série CH340"...), id ("1a86:7523" sous Linux), fabricant}. |
| `série.ouvrir(chemin, [débit=115200], [{bits=8, parité="n" (n, p, i), arrêt=1, dtr=vrai, rts=vrai}])` | Ouvre le port en mode brut, sans contrôle de flux. Erreur explicite si le port est occupé ou l'accès refusé (groupe dialout sous Linux). Débits : 300 à 230400. |
| `s:écrire(texte : chaine) : entier` | Envoie des octets ; renvoie le nombre envoyé. |
| `s:lire([max=4096], [délai_ms=0]) : chaine` | Octets reçus ("" si rien). Délai 0 : ne bloque pas (à appeler depuis une minuterie) ; sinon attend au plus délai_ms en libérant l'interpréteur. |
| `s:disponible() : entier` | Nombre d'octets en attente de lecture. |
| `s:dtr([actif=vrai]) : logique` | Positionne la ligne DTR (une impulsion réinitialise une carte Arduino). |
| `s:rts([actif=vrai]) : logique` | Positionne la ligne RTS. |
| `s:vider() : logique` | Abandonne les octets en attente (entrée et sortie). |
| `s:ouvert() : logique` | Vrai tant que le port est ouvert. |
| `s:chemin() : chaine` | Chemin du port. |
| `s:statistiques() : table` | {chemin, débit, octetslus, octetsécrits, ouvert}. |
| `s:fermer() : logique` | Ferme le port (fait aussi à la fin du programme). |

### Paquet `trame`

Images matricielles 8 / 16 bits (scanner, capteur) : assemblage, retouches, PNG, JPEG, TIFF, PDF - disponible par son nom (`trame.…`) ou par `paquet("trame")`.

| Appel | Rôle |
| --- | --- |
| `trame.nouvelle(largeur : entier, hauteur : entier, [canaux=3, profondeur=8, {dpi=, cis=, valeur=}])` | Nouvelle image (canaux 1 ou 3, profondeur 8 ou 16 bits). hauteur 0 et cis = vrai : image à remplir par t:ajouter avec des lignes séparées R, G, B (capteur CIS). |
| `trame.depuisoctets(octets : entier, largeur : entier, [hauteur : entier, canaux=3, profondeur=8, {dpi=, cis=}])` | Image à partir de données brutes (lignes, canaux entrelacés, 16 bits petit-boutistes ; cis : une ligne par canal). |
| `trame.mire(largeur : entier, hauteur : entier, [dpi=100])` | Mire de test en couleurs (bandes, dégradé, cercles, grille de 2 cm, lignes de texte). |
| `trame.pdf(chemin : chaine, {trames}, [{qualité=85, sansperte=faux}]) : entier` | PDF d'une page par image (taille selon le dpi de chaque image) ; JPEG, ou Flate avec sansperte. |
| `trame.médiane16(octets : entier, lignes : table, éléments, [centile=0.5]) : table` | Pour des mots de 16 bits rangés en lignes : la valeur au centile de chaque colonne (moyenne robuste d'étalonnage). |
| `trame.moyennes16(octets : entier, [segments=1]) : table` | Moyenne des mots de 16 bits de chacun des segments consécutifs (ex. lignes R, G, B). |
| `t:largeur() : entier` | Largeur en pixels. |
| `t:hauteur() : entier` | Hauteur en pixels. |
| `t:canaux() : entier` | 1 (gris) ou 3 (RGB). |
| `t:profondeur() : entier` | 8 ou 16 bits. |
| `t:dpi([valeur]) : decimal` | Résolution enregistrée dans les fichiers (la change si valeur est donnée). |
| `t:octets() : chaine` | Données brutes. |
| `t:ajouter(octets : entier) : entier` | Ajoute des lignes complètes (les octets d'une ligne incomplète sont gardés pour l'appel suivant) ; renvoie la hauteur. |
| `t:copier()` | Copie. |
| `t:recadrer(x : nombre, y : nombre, largeur : entier, hauteur : entier)` | Nouvelle image : la zone donnée (pixels). |
| `t:redimensionner(largeur : entier, [hauteur : entier])` | Nouvelle image mise à l'échelle (moyenne de surface en réduction, interpolation linéaire en agrandissement) ; une dimension à 0 garde les proportions. |
| `t:en8bits()` | Nouvelle image en 8 bits. |
| `t:en16bits()` | Nouvelle image en 16 bits. |
| `t:gris()` | Nouvelle image en niveaux de gris (luminance). |
| `t:trait([seuil=128])` | Nouvelle image noir et blanc (0 / 255). |
| `t:pivoter(angle : nombre)` | Nouvelle image tournée de 90, 180 ou 270 degrés (sens horaire). |
| `t:niveaux({gamma=1, luminosité=0, contraste=0, noir=0, blanc=1})` | Corrige l'image sur place : noir et blanc (fractions), gamma, contraste et luminosité (-100 à 100). |
| `t:statistiques() : table` | Par canal : {min, max, moyenne}. |
| `t:pixel(x : nombre, y : nombre) : table?` | Valeurs des canaux d'un pixel. |
| `t:enregistrer(chemin : chaine, [{qualité=88, dpi=, sansperte=}]) : entier` | Enregistre selon l'extension : .png (8 / 16 bits), .jpg (qualité 1 à 100), .tif (non compressé, 8 / 16 bits), .pnm / .ppm / .pgm, .pdf ; renvoie la taille du fichier. |
| `t:capter({x=, y=, pixels=, résolution=, canal=, profondeur=16, lampe=vrai, gain=1, noir=0.03, bruit=0.004, décalage=0, vignetage=0.15, ombrage=, coefficient=0x4000, gamma=}) : chaine` | Simulation d'un capteur de scanner lisant l'image comme un document posé sur la vitre : une ligne de pixels (16 ou 8 bits) à la position y (pouces), avec sensibilité inégale des pixels, courant d'obscurité, bruit, correction d'ombrage (4 octets par pixel : noir, gain) et table gamma comme le ferait le circuit du scanner. Sert à essayer un pilote sans le matériel. |

### Paquet `tâche`

Tâches coopératives - disponible par son nom (`tâche.…`) ou par `paquet("tache")`.

| Appel | Rôle |
| --- | --- |
| `tâche.lancer(@proc, ...)` | Crée une tâche qui exécutera proc(...) ; elle démarre au prochain tâche.exécuter(), tâche.attendre() ou attente. |
| `tâche.exécuter()` | Fait tourner les tâches jusqu'à ce qu'elles soient toutes terminées. |
| `tâche.attendre(secondes : entier)` | Dans une tâche : la suspend ; ailleurs : attend en faisant tourner les tâches. |
| `tâche.céder()` | Rend la main aux autres tâches. |
| `tâche.canal([capacité])` | Canal de communication (capacité 0 = illimitée). |
| `tâche.nombre() : entier` | Nombre de tâches en cours. |
| `tâche.maintenant() : decimal` | Heure en secondes (avec décimales). |
| `t:attendre()` | Attend la fin d'une tâche et renvoie son résultat. |
| `t:état() : chaine` | "suspendue", "en cours", "terminee" ou "erreur". |
| `t:annuler()` | Arrête une tâche suspendue. |
| `c:envoyer(valeur)` | Envoie une valeur (attend si le canal est plein). |
| `c:recevoir([délai : entier])` | Reçoit une valeur (attend si vide) ; nul après le délai. |
| `c:nombre() : entier` | Nombre de valeurs en attente. |

### Paquet `fil`

Fils d'exécution du système (interpréteurs séparés, messages) - disponible par son nom (`fil.…`) ou par `paquet("fil")`.

| Appel | Rôle |
| --- | --- |
| `fil.démarrer(code_ou_fichier, ...)` | Lance un fil qui exécute du code Lexis+ (chaîne) ou un fichier .prg, avec ses propres variables ; renvoie le fil. |
| `fil.envoyer(valeur)` | Dans le fil : envoie une valeur au programme qui l'a lancé. |
| `fil.recevoir([délai : entier])` | Dans le fil : reçoit une valeur (nul après le délai). |
| `fil.estenfant() : logique` | Vrai dans un fil lancé par fil.démarrer. |
| `f:envoyer(valeur)` | Envoie une valeur au fil (tables, chaînes, nombres, logiques). |
| `f:recevoir([délai : entier])` | Reçoit une valeur du fil ; nul après le délai. |
| `f:actif() : logique` | Vrai tant que le fil s'exécute. |
| `f:joindre() : logique` | Attend la fin du fil ; son erreur éventuelle est relevée. |
| `f:arrêter()` | Demande l'arrêt du fil. |

### Paquet `llm`

Modèles de langage GGUF (Llama 3, Mistral, Qwen) : dialogue, pièces jointes, JSON, image, audio - disponible par son nom (`llm.…`) ou par `paquet("llm")`.

| Appel | Rôle |
| --- | --- |
| `llm.charger(chemin : chaine, {fils=0, verbeux=faux})` | Charge un modèle GGUF (fichier « mappé » : quasi instantané) ; renvoie un modèle. |
| `llm.version() : chaine` | Version de la bibliothèque nimllm. |
| `llm.fils([n : entier]) : entier` | Nombre de fils de calcul (0 = tous les cœurs) ; renvoie le nombre utilisé. |
| `llm.échantillonnage([table]) : objet` | Réglages d'échantillonnage par défaut (complétés par la table) : temperature, topk, topp, minp, repetition, fenetre, presence, frequence, graine, biais. |
| `llm.glouton([table]) : objet` | Réglages du décodage glouton (déterministe). |
| `llm.échantillonneur([réglages]) : objet` | Échantillonneur manuel : s:tirer(logits), s:accepter(id). |
| `llm.joindre(chemin : chaine) : objet` | Pièce jointe lue sur le disque (texte, CSV, JSON, PDF, PNG/BMP, WAV...). |
| `llm.joindretexte(nom : chaine, contenu : chaine) : objet` | Pièce jointe construite en mémoire. |
| `llm.joindredonnées(nom : chaine, octets : entier) : objet` | Pièce jointe à partir d'octets (le type est déduit du nom et du contenu). |
| `llm.extrairejson(texte : chaine)` | Premier objet JSON trouvé dans un texte (table) ou nul. |
| `llm.sansbalises(texte : chaine) : chaine` | Retire les balises ``` d'un bloc de code. |
| `llm.similarité(v1, v2) : decimal` | Similarité cosinus de deux vecteurs (m:vecteur). |
| `llm.prompt(gabarit, messages[, suite=vrai]) : chaine` | Texte d'un dialogue {{role=, contenu=}...} mis en forme (llama3, chatml, mistral, llama2, gemma, phi3). |
| `llm.gabarits() : table` | Liste des gabarits de conversation. |
| `llm.tokeniseur(chemin : chaine) : objet` | Tokeniseur seul lu dans un fichier GGUF. |
| `llm.prédécouper(texte : chaine[, mode]) : table` | Pré-découpage avant BPE (llama3, qwen2, gpt2). |
| `m:conversation({système=, contexte=4096, maxtokens=512, échantillonnage=, gabarit="auto", langue="fr", arrêts=}) : objet` | Nouvelle conversation (le texte seul est accepté comme prompt système). |
| `m:contexte([taille : entier]) : objet` | Contexte brut (cache KV) : evaluer, completer, generer. |
| `m:décrire() : chaine` | Résumé du modèle. |
| `m:vecteur(texte : chaine) : table` | Vecteur (embedding) d'un texte. |
| `m:perplexité(texte : chaine) : decimal` | Perplexité d'un texte (plus elle est basse, plus le texte est attendu). |
| `m:appliquerlora(chemin : chaine) : logique` | Applique un adaptateur LoRA (.lora.gguf) à la volée. |
| `m:retirerlora()` | Retire l'adaptateur LoRA. |
| `m:fermer() : logique` | Libère le modèle. |
| `m.tokeniseur` | Tokeniseur du modèle (propriétés : nom, architecture, couches, dimension, vocabulaire, contexte_max, parametres, gabarit). |
| `c:demander(question : chaine[, options \| @flux]) : objet` | Réponse (fiche texte, brut, fichiers, json, tokensprompt, tokensgeneres, arret, secondes, vitesse ; s'affiche comme son texte). Options : pieces, format (texte, markdown, json, image, audio, fichier), sortie, schema, maxtokens, flux=@proc(morceau) qui renvoie faux pour interrompre. |
| `c:demanderjson(question : chaine[, schéma])` | Réponse JSON convertie en table (clefs en majuscules). |
| `c:régénérer([@flux]) : objet` | Nouveau tirage de la dernière réponse. |
| `c:prolonger([maxtokens, @flux]) : objet` | Prolonge la dernière réponse. |
| `c:générer([options \| @flux]) : objet` | Réponse de l'assistant à l'historique actuel (après c:ajouter). |
| `c:ajouter(rôle, texte : chaine)` | Ajoute un message (systeme, utilisateur, assistant) : exemples « few-shot », résultats d'outils. |
| `c:annuler()` | Retire le dernier échange. |
| `c:réinitialiser()` | Oublie l'historique (garde le prompt système). |
| `c:enregistrer(chemin : chaine) : logique` | Enregistre la conversation (JSON). |
| `c:charger(chemin : chaine)` | Recharge une conversation ; renvoie le nombre de messages. |
| `c:état() : chaine` | État du contexte (tokens, messages, vitesse). |
| `c:prompt([question : chaine]) : chaine` | Texte exact envoyé au modèle. |
| `c:tokensprompt() : table` | Tokens de l'historique mis en forme. |
| `c.système` | Propriétés : systeme, maxtokens, arrets, echantillonnage, tailleimage, voix, essaisjson, langue, sansreflexion, gabarit ; lecture seule : historique, messages, tokens, contexte, memoire. |
| `x:évaluer(ids) : objet` | Ajoute des tokens au contexte et renvoie les logits du dernier. |
| `x:compléter(texte : chaine[, options \| @flux]) : objet` | Complétion brute (sans gabarit de conversation). |
| `x:générer(ids[, options \| @flux]) : objet` | Génère une suite à partir de tokens. |
| `x:réinitialiser()` | Vide le contexte. |
| `x:tronquer(n : entier)` | Ne garde que les n premiers tokens. |
| `l:meilleurs([n : entier]) : table` | Les n tokens les plus probables : {{id=, proba=}...}. |
| `l:valeur(id) : decimal?` | Logit d'un token. |
| `l:argmax() : entier` | Token le plus probable. |
| `s:tirer(logits) : entier` | Tire un token selon les réglages. |
| `s:accepter(id)` | Mémorise un token (pénalités de répétition). |
| `t:encoder(texte : chaine[, bos=faux, spéciaux=vrai])` | Liste des identifiants de tokens. |
| `t:décoder(ids[, spéciaux=faux])` | Texte d'une liste de tokens. |
| `t:morceau(id[, spécial=faux])` | Texte d'un token. |
| `t:id(texte : chaine)` | Identifiant d'un token (nul s'il n'existe pas). |
| `t:estspécial(id)` | Vrai pour un token spécial. |
| `t:enregistrer(chemin : chaine) : logique` | Enregistre le tokeniseur dans un fichier GGUF. |
| `t.taille` | Propriétés : taille, bos, eos, pad, inconnu, fins, fusions, type, gabarit, ajoutebos. |
| `p:texte([max])` | Texte inséré dans le message (propriétés : nom, type, mime, contenu, taille, largeur, hauteur, image). |

### Paquet `gguf`

Fichiers GGUF : métadonnées, tenseurs, quantification, fusion LoRA - disponible par son nom (`gguf.…`) ou par `paquet("gguf")`.

| Appel | Rôle |
| --- | --- |
| `gguf.ouvrir(chemin : chaine)` | Ouvre un fichier GGUF (lecture seule, mappé en mémoire). |
| `gguf.quantifiermodèle(entrée, sortie[, type="q4_k", garder_sortie=vrai]) : chaine` | Re-quantifie un modèle (f32, f16, bf16, q8_0, q6_k, q5_k, q5_0, q5_1, q4_k, q4_0, q4_1...). |
| `gguf.fusionnerlora(base, adaptateur, sortie[, type="q8_0"]) : chaine` | Fusionne un adaptateur LoRA dans un nouveau modèle autonome. |
| `gguf.types() : table` | Types de poids utilisables pour la quantification. |
| `gguf.bitsparpoids(type) : decimal` | Nombre moyen de bits par poids d'un type. |
| `gguf.quantifier(type, valeurs : table) : table` | Quantifie puis relit une liste : {octets=, valeurs=, erreur=}. |
| `g:décrire([max_tenseurs]) : chaine` | Résumé du fichier. |
| `g:existe(clé) : logique` | Vrai si la métadonnée existe. |
| `g:valeur(clé)` | Valeur d'une métadonnée (nombre, texte, logique ou liste). |
| `g:texte(clé[, défaut]) : chaine` | Métadonnée texte. |
| `g:entier(clé[, défaut]) : entier` | Métadonnée entière. |
| `g:réel(clé[, défaut]) : decimal` | Métadonnée réelle. |
| `g:clés() : table` | Liste des clefs de métadonnées. |
| `g:tenseurs() : table` | Liste des tenseurs : {nom=, type=, dims=, elements=, octets=}. |
| `g:tenseur(nom : chaine[, max]) : table` | Valeurs d'un tenseur (déquantifiées). |
| `g:fermer() : logique` | Ferme le fichier (propriétés : version, chemin, alignement, architecture). |

### Paquet `dessin`

Images BMP/PPM/PNG/JPEG/GIF, rendu SVG, dessin vectoriel et préparation pour la gravure laser - disponible par son nom (`dessin.…`) ou par `paquet("dessin")`.

| Appel | Rôle |
| --- | --- |
| `dessin.svg(code : chaine[, largeur : entier, hauteur : entier, fond : chaine]) : objet` | Rastérise un dessin SVG ; renvoie une image. |
| `dessin.image(largeur : entier, hauteur : entier[, fond : chaine]) : objet` | Image unie. |
| `dessin.toile(largeur : entier, hauteur : entier[, fond : chaine, lissage=3]) : objet` | Surface de dessin anticrénelée. |
| `dessin.lire(chemin : chaine) : objet` | Lit une image BMP, PPM, PNG, JPEG ou GIF. |
| `dessin.préparer(img, {largeur, hauteur, luminosité=0, contraste=0, gamma=1, inverser=faux, netteté=0, méthode="niveaux", seuil=128, serpentin=vrai}) : table` | Prépare une image pour la gravure laser : redimensionne (moyenne de zone), règle luminosité et contraste (-100..100), gamma et netteté, puis trame. Méthodes : niveaux (gris), seuil, floyd, atkinson, jarvis, stucki, sierra, ordonné (Bayer 8×8), demiton. Renvoie {largeur, hauteur, valeurs (liste ligne par ligne : 0 rien, 255 puissance maximale), image (aperçu)} ; le calcul libère l'interpréteur. |
| `dessin.extrairesvg(texte : chaine)` | Code SVG contenu dans un texte (réponse d'un modèle) ou nul. |
| `dessin.taillesvg(code : chaine) : table` | Dimensions déclarées d'un SVG : {largeur=, hauteur=}. |
| `dessin.couleur(texte \| r, g, b[, a]) : table` | Couleur sous forme de table {r=, g=, b=, a=}. |
| `t:rectangle(x : nombre, y : nombre, largeur : entier, hauteur : entier, couleur : chaine)` | Rectangle plein. |
| `t:cercle(cx, cy, rayon : entier, couleur : chaine)` | Disque. |
| `t:ellipse(cx, cy, rx, ry, couleur : chaine)` | Ellipse pleine. |
| `t:polygone(points, couleur : chaine)` | Polygone plein ; points : {{x, y}, ...}. |
| `t:ligne(x0, y0, x1, y1, épaisseur : entier, couleur : chaine)` | Segment. |
| `t:polyligne(points, épaisseur : entier, couleur : chaine[, fermée])` | Ligne brisée. |
| `t:terminer() : objet` | Termine le dessin et renvoie l'image. |
| `img:enregistrer(chemin : chaine)` | Enregistre selon l'extension (.bmp ou .ppm). |
| `img:enregistrerbmp(chemin : chaine)` | Enregistre en BMP. |
| `img:enregistrerppm(chemin : chaine)` | Enregistre en PPM. |
| `img:pixel(x : nombre, y : nombre)` | Couleur d'un pixel : {r=, g=, b=}. |
| `img:fixerpixel(x : nombre, y : nombre, couleur : chaine)` | Colore un pixel. |
| `img:décrire([largeur : entier])` | Description textuelle (couleurs, aperçu en caractères) ; propriétés largeur, hauteur. |

### Paquet `audio`

Synthèse vocale, mélodies et fichiers WAV - disponible par son nom (`audio.…`) ou par `paquet("audio")`.

| Appel | Rôle |
| --- | --- |
| `audio.parler(texte : chaine[, {langue="fr", hauteur=115, vitesse=1, fréquence=16000}]) : objet` | Synthèse vocale (fr ou en) ; renvoie un son. |
| `audio.mélodie(notation[, bpm=120]) : objet` | Mélodie : « C4 E4 G4:2 R » (note+octave[:temps], R = silence). |
| `audio.nouveau([fréquence]) : objet` | Son vide. |
| `audio.lire(chemin : chaine) : objet` | Lit un fichier WAV PCM 16 bits. |
| `audio.infos(chemin : chaine) : table` | En-tête d'un WAV : {frequence=, canaux=, bits=, duree=}. |
| `audio.phonèmes(texte : chaine[, langue : chaine]) : table` | Transcription phonétique utilisée par la synthèse. |
| `audio.enlettres(n : entier[, langue : chaine]) : chaine` | Nombre écrit en toutes lettres. |
| `audio.fréquencenote(note) : decimal` | Fréquence d'une note (« A4 » = 440). |
| `s:enregistrer(chemin : chaine) : chaine` | Écrit un fichier WAV (16 bits mono). |
| `s:silence(secondes : entier)` | Ajoute un silence. |
| `s:ajouter(autre)` | Ajoute un autre son à la suite (rééchantillonné si besoin). |
| `s:normaliser([crête=0.9])` | Ajuste le volume. |
| `s:copier() : objet` | Copie du son (propriétés : duree, frequence, echantillons). |

### Paquet `tenseur`

Tenseurs à différentiation automatique et optimiseurs (apprentissage) - disponible par son nom (`tenseur.…`) ou par `paquet("tenseur")`.

| Appel | Rôle |
| --- | --- |
| `tenseur.depuis(valeurs : table[, forme, gradient=faux, nom : chaine])` | Tenseur à partir d'une liste ; forme {lignes, colonnes}. |
| `tenseur.plein(forme[, valeur=0, gradient=faux, nom : chaine]) : objet` | Tenseur rempli d'une valeur. |
| `tenseur.zéros(forme[, gradient=faux, nom : chaine]) : objet` | Tenseur nul. |
| `tenseur.scalaire(v[, gradient=faux])` | Tenseur d'une seule valeur. |
| `tenseur.aléatoire(forme[, écart=1, gradient=vrai, nom : chaine]) : objet` | Valeurs gaussiennes N(0, écart²). |
| `tenseur.paramètre(forme[, écart=0.1, nom : chaine]) : objet` | Paramètre entraînable initialisé au hasard. |
| `tenseur.graine(n : entier)` | Fixe la graine du générateur aléatoire du paquet. |
| `tenseur.hasard([max \| "gauss"]) : decimal` | Nombre aléatoire du générateur du paquet. |
| `tenseur.linéaire(x : nombre, w[, b]) : objet` | x · wᵀ + b (x : {n, entrées}, w : {sorties, entrées}). |
| `tenseur.produit(a, b) : objet` | Produit matriciel {n, k} · {k, m}. |
| `tenseur.échelle(t, s : chaine) : objet` | Multiplie par un nombre (aussi : t * s). |
| `tenseur.somme(t)` | Somme des éléments. |
| `tenseur.moyenne(t)` | Moyenne des éléments. |
| `tenseur.relu(t)` | max(0, x). |
| `tenseur.silu(t)` | x · sigmoïde(x). |
| `tenseur.sigmoïde(t)` | 1 / (1 + e^-x). |
| `tenseur.tanh(t)` | Tangente hyperbolique. |
| `tenseur.gelu(t)` | GELU. |
| `tenseur.softmax(t)` | Softmax par ligne. |
| `tenseur.mse(prediction, cible) : objet` | Erreur quadratique moyenne. |
| `tenseur.entropiecroisée(logits, classes) : objet` | Entropie croisée (classes : liste d'entiers à partir de 0 ; -1 = ignorée). |
| `tenseur.concaténer(a, b) : objet` | Concaténation des colonnes. |
| `tenseur.décrochage(t, p) : objet` | Dropout (entraînement). |
| `tenseur.sansgradient(@proc, ...)` | Appelle proc sans construire de graphe (inférence). |
| `tenseur.vérifiergradient(@proc, t[, eps, échantillons]) : decimal` | Écart relatif entre gradient calculé et différence finie. |
| `tenseur.opération(parents, valeurs : table, forme, @retro)` | Opération personnalisée ; retro(resultat, parents) appelle p:ajoutergradient(). |
| `tenseur.gradientrequis(t, ...) : logique` | Vrai si l'un des tenseurs demande un gradient. |
| `tenseur.adamw(paramètres : table[, {lr=3e-4, beta1=0.9, beta2=0.95, décroissance=0.1}]) : objet` | Optimiseur AdamW. |
| `tenseur.sgd(paramètres : table[, {lr=0.01, moment=0.9, décroissance=0}]) : objet` | Descente de gradient avec moment. |
| `tenseur.lrcosinus(étape, échauffement, total, lrmax[, lrmin]) : decimal` | Taux d'apprentissage (échauffement + cosinus). |
| `tenseur.normegradient(paramètres : table) : decimal` | Norme globale des gradients. |
| `t:rétropropager()` | Calcule les gradients de tout le graphe (t scalaire). |
| `t:valeur([i=1])` | Valeur d'un élément. |
| `t:données()` | Liste des valeurs. |
| `t:gradient()` | Liste du gradient (nul s'il n'a pas été calculé). |
| `t:forme()` | Forme (liste des dimensions). |
| `t:taille()` | Nombre d'éléments. |
| `t:zerograd()` | Remet le gradient à zéro. |
| `t:détacher()` | Copie sans gradient. |
| `t:remodeler(forme)` | Même données, autre forme. |
| `t:ajoutergradient(valeurs : table)` | Ajoute au gradient (opérations personnalisées) ; propriétés : nom, gradientrequis. |
| `o:zerograd()` | Remet à zéro les gradients des paramètres. |
| `o:étape()` | Met à jour les paramètres. |
| `o:écrêter(norme_max)` | Limite la norme des gradients ; renvoie la norme d'origine. |
| `o:enregistrer(chemin : chaine)` | Enregistre l'état (moments) de l'optimiseur. |
| `o:charger(chemin : chaine)` | Recharge l'état ; propriétés : pas, lr (modifiable), type. |

### Paquet `entraînement`

Créer et entraîner des modèles de langage : tokeniseur, Transformer, LoRA, GGUF - disponible par son nom (`entraînement.…`) ou par `paquet("entrainement")`.

| Appel | Rôle |
| --- | --- |
| `entraînement.tokeniseur(textes[, {taille=2048, spéciaux=, fréquencemin=2, mode="llama3"}]) : objet` | Apprend un tokeniseur BPE niveau octet (compatible llama.cpp). |
| `entraînement.tokeniseuroctets([spéciaux]) : objet` | Tokeniseur minimal (256 octets + spéciaux). |
| `entraînement.nouveau(tok, {dimension=256, couches=4, têtes=4, têtes_kv=, cache=, contexte=256, nom=, graine=42}) : objet` | Nouveau modèle Transformer (architecture Llama). |
| `entraînement.charger(chemin : chaine[, {mode="lora", rang=8, alpha=16, cibles={"q","k","v","o"}}]) : objet` | Charge un GGUF à spécialiser : LoRA (poids gelés) ou complet. |
| `entraînement.textes(tok, texte : chaine[, {graine=, bos=vrai}]) : objet` | Données de pré-entraînement (texte continu). |
| `entraînement.fichiers(tok, chemins) : objet` | Données de pré-entraînement lues dans des fichiers. |
| `entraînement.dialogues(tok, gabarit, dialogues[, {système=}])` | Données de dialogue (seules les réponses sont apprises). |
| `entraînement.jsonl(chemin : chaine, tok[, gabarit="auto", système]) : objet` | Dialogues lus dans un fichier JSONL. |
| `entraînement.gabarit(tok) : chaine` | Gabarit de conversation adapté au tokeniseur. |
| `entraînement.configuration() : table` | Réglages d'entraînement par défaut. |
| `m:entraîner(données[, {étapes, lot, séquence, accumulation, lr, lrmin, échauffement, décroissance, écrêtage, évaluation, lotsevaluation, journal, sauvegarde, chemin, échantillon, amorce, graine, validation, optimiseur, rappel}]) : objet` | Entraîne le modèle ; renvoie l'optimiseur (pour reprendre). rappel=@proc(journal) reçoit {etape, perte, validation, lr, norme, vitesse, duree}. |
| `m:paramètres() : table` | Liste des tenseurs entraînables. |
| `m:nombreparamètres([tous=faux]) : entier` | Nombre de paramètres. |
| `m:optimiseur([{lr=, décroissance=}]) : objet` | AdamW sur les paramètres du modèle. |
| `m:enregistrer(chemin : chaine[, type="f32"]) : chaine` | Exporte un vrai fichier GGUF (llm.charger, llama.cpp, Ollama). |
| `m:enregistrerlora(chemin : chaine) : chaine` | Enregistre l'adaptateur LoRA. |
| `m:sauvegarder(optimiseur, préfixe : chaine) : chaine` | Point de sauvegarde (modèle ou adaptateur + optimiseur). |
| `m:évaluer(données[, lots=4, lot=8, séquence=64]) : decimal` | Perte moyenne (exp(perte) = perplexité). |
| `m:générer(amorce[, {maxtokens=50, température=0.8}]) : chaine` | Génère un texte (surveillance de l'entraînement) ; propriétés : tokeniseur, mode, config, gabarit. |
| `d:séparer([fraction=0.1])` | Sépare en {entrainement, validation}. |
| `d:taille() : entier` | Nombre de tokens (texte) ou de dialogues. |
| `d:pluslong() : entier` | Longueur du plus long dialogue (tokens). |

### Paquet `interface`

Interface graphique wdgui - disponible par son nom (`interface.…`) ou par `paquet("interface")` ; l'usage est d'écrire `ui = paquet("interface")`.

| Appel | Rôle |
| --- | --- |
| `interface.fenêtre{titre=, largeur=, hauteur=, disposition=, thème=, sombre=, densité=, x=, y=, état=, parent=, modale=}` | Crée une fenêtre. disposition : vertical, horizontal, grille, flux, bordure, pile, absolue ; thème : windows, macos, linux, natif ; densité : `compacte` (marges, espacements et hauteurs de contrôle réduits) ; x, y : position à l'écran (sinon centrée) ; état : `normale`, `agrandie`, `reduite` ou `pleinécran` à l'ouverture ; `parent = fen` : fenêtre rattachée (centrée dans le tiers supérieur de son parent, fermée avec lui, le clavier lui revient à la fermeture), `modale = vrai` : bloque les autres fenêtres. `fen.marge` et `fen.espacement` règlent ceux de la fenêtre elle-même (0 : contenu collé aux bords). |
| `interface.exécuter()` | Attend la fermeture des fenêtres (atelier) ou lance la boucle de wdgui (runtime). |
| `interface.quitter()` | Ferme toutes les fenêtres du programme. |
| `interface.fenêtres() : entier` | Nombre de fenêtres ouvertes. |
| `interface.minuterie(millisecondes, @PROCEDURE, [répéter])` | Appelle la procédure (avec `ev.tops`, le nombre d'appels) toutes les n millisecondes, comme un gestionnaire d'événement (sur son propre fil, sérialisé avec les autres) ; `répéter = faux` : une seule fois. Renvoie la minuterie : `m:arrêter()`, `m:actif()`, `m:tops()`. Elle s'arrête avec le programme, ou si la procédure lève une erreur. |
| `interface.icône(chemin : chaine) : logique` | Icône des fenêtres du programme (PNG ou JPEG, carrée, 256 px conseillé) : barre de titre, barre des tâches, Dock. Rend faux si l'image est illisible. Sans effet sur les fenêtres de l'atelier quand le programme y est exécuté. |
| `interface.tracer([actif : logique])` | Affiche dans la console chaque événement reçu (diagnostic). |
| `interface.étiquette(texte : chaine, [alignement])` | Libellé (alignement : gauche, centre, droite). |
| `interface.bouton(libellé, [{défaut=, annuler=, plat=}])` | Bouton. `plat = vrai` : bouton de barre d'outils (relief au survol, largeur ajustée au libellé). |
| `interface.saisie(texte \| {texte=, indication=, multiligne=, motdepasse=})` | Champ de saisie ; `motdepasse = vrai` : caractères masqués, copie interdite. |
| `interface.demandersecret(message : chaine, [{mémoriser=, coche=, titre=}]) : table?` | Boîte de saisie masquée (mot de passe), avec une case à cocher facultative (`mémoriser` : son libellé) ; nul si annulée, sinon `{valeur, mémoriser}`. |
| `interface.cases(option, ...)` | Cases à cocher ; valeur = masque de bits. |
| `interface.radio(option, ...)` | Boutons radio ; valeur = index choisi ; horizontal = vrai : sur une ligne. |
| `interface.liste([multi])` | Liste. |
| `interface.combo(élément, ...)` | Liste déroulante. |
| `interface.tableau()` | Tableau simple. |
| `interface.arbre()` | Arbre. |
| `interface.grille{multi=, remplissage="programme\|manuel\|automatique"}` | Grille de saisie. |
| `interface.jauge()` | Jauge. |
| `interface.curseur() : table` | Potentiomètre. |
| `interface.plage()` | Potentiomètre de plage. |
| `interface.ascenseur()` | Ascenseur. |
| `interface.compteur()` | Compteur à flèches. |
| `interface.notation()` | Notation. |
| `interface.image(chemin : chaine)` | Image PNG, JPEG ou BMP (autres formats si wdgui est compilé avec `-d:sdlimage`). Un chemin relatif se rapporte au dossier du programme principal (le dossier du projet), aussi dans le concepteur. `img.valeur = "ressources/autre.png"` (ou `img.chemin`) change l'image en cours d'exécution ; la lecture rend le chemin complet. Une image illisible est signalée sur la sortie d'erreur. |
| `interface.codebarre(texte : chaine)` | Code-barres. |
| `interface.graphe([genre], [titre : chaine])` | Graphe : colonnes, lignes, aires, secteurs. |
| `interface.calendrier(["AAAAMMJJ"])` | Calendrier. |
| `interface.kanban()` | Kanban. |
| `interface.mosaïque()` | Mosaïque proportionnelle (treemap). |
| `interface.gantt()` | Diagramme de Gantt : `g:ajoutertâche(libellé, début, durée, [avancement], [couleur], [détail])` (renvoie le numéro de la tâche ; `couleur` `"#RRGGBB"`, `détail` écrit au bout de la barre), `g:fixeravancement(i, a)`, `g:vider()`, `g:horaire([b])` (unités en heures, axe gradué en HH:MM), `g:largeurlibellés(px)` ; `sursélection` : `ev.index`. |
| `interface.barremenu()` | Barre de menus. |
| `interface.onglets()` | Onglets. |
| `interface.séparateur{vertical=, position=}` | Séparateur (deux enfants). Si l'un est masqué (`visible = faux`), l'autre prend toute la place et la position est conservée. |
| `interface.conteneur([disposition], [colonnes : table])` | Conteneur. |
| `interface.colonne()` | Conteneur vertical (`c.fond = "#RRGGBB"` : fond coloré, comme pour `rangée` et `conteneur`). |
| `interface.rangée()` | Conteneur horizontal. |
| `interface.superconteneur([disposition])` | Conteneur sans marge. |
| `interface.cadre(titre : chaine, [disposition])` | Cadre de groupe. |
| `interface.panneau{disposition=, défilement=, colonnes=}` | Conteneur défilant (défilement : toujours, automatique, masque, vertical — défilement vertical seul, le contenu prend la largeur du panneau). Un contenu plus petit que le panneau le remplit ; les contrôles qui ont un poids se partagent la place restante. |
| `interface.pdf()` | Visionneuse PDF (PDFium). |
| `interface.éditeur([{minicarte=, taille=, numéros=, raccourcis=, onglets=, ajuster=, lignesmin=, lignesmax=}])` | Éditeur de code à onglets (`onglets = faux` : sans barre d'onglets, la molette passe au conteneur quand tout le texte est visible, Maj+Entrée envoie `"cmd:shiftenter"` et Ctrl+Entrée `"cmd:ctrlenter"` — cellule de carnet ; `ajuster = vrai` : la hauteur suit le nombre de lignes, entre `lignesmin` et `lignesmax` ; coloration, complétion, structure, minicarte, points d'arrêt) : Lexis+, SQL, Markdown et tout langage défini par `interface.définirlangage` ; `numéros = "simples"` : numéros de ligne sans les repères de l'atelier ; `raccourcis = "palette"` : F1 et Ctrl+Maj+P envoient `"cmd:palette"`, Ctrl+P `"cmd:quickopen"`, Ctrl+W `"cmd:closetab"`, Ctrl+Maj+O `"cmd:symbols"` (et Ctrl+N / Ctrl+O même sans document). `valeur` : texte du document actif ; `surchangement` : texte modifié ; `sursélection` : signal dans `ev.texte` (`"pos:L:C"`, `"doc:UID"`, `"cmd:save"`, `"cmd:run"`...). |
| `interface.markdown(texte \| {texte=, fichier=, ajuster=, hauteurmax=})` | Visionneuse Markdown en lecture seule (titres, listes, citations, code, gras, italique, liens, tableaux `| a | b |` avec alignement `:--`, `:-:`, `--:`, encadrés `> [!NOTE]`, `[!TIP]`, `[!IMPORTANT]`, `[!WARNING]`, `[!CAUTION]` — ou `[!REMARQUE]`, `[!ASTUCE]`, `[!ATTENTION]`, `[!DANGER]` —, titre facultatif après le marqueur), retour à la ligne automatique et ascenseur vertical ; `ajuster = vrai` : la hauteur suit le contenu (sans ascenseur ; la molette passe au conteneur), jusqu'à `hauteurmax` pixels s'il est donné (ascenseur au-delà) ; `sursélection` reçoit l'URL d'un lien cliqué (`ev.texte`) ; `fichier` relatif au dossier du programme. |
| `interface.alerte(message : chaine, [icône : chaine], [titre : chaine])` | Message (icône : information, question, attention, stop, aucune). |
| `interface.confirmer(message : chaine, [icône : chaine]) : logique` | OK / Annuler ; renvoie un logique. |
| `interface.demander(message : chaine, [défaut]) : chaine` | Saisie d'un texte. |
| `interface.ouvrirfichier{titre=, filtre=, dossier=}` | Choix d'un fichier à ouvrir ; nul si annulé. |
| `interface.enregistrerfichier{titre=, dossier=, nom=, filtre=}` | Choix d'un fichier à enregistrer ; nul si annulé. |
| `interface.rechercher{texte=, remplacement=, remplacer=, casse=, motentier=} : table?` | Boîte Rechercher (et Remplacer) ; renvoie `{action, texte, remplacement, casse, motentier, arrière}` ou nul ; `action` : chercher, remplacer, toutremplacer. |
| `interface.couleur(["#RRGGBB"])` | Sélecteur de couleur. |
| `interface.police([famille], [taille : entier]) : table?` | Sélecteur de police : {famille, taille, gras, italique}. |
| `interface.sep` | Séparateur des chemins d'arbre et de menu. |
| `c:ajouter(enfant, ...)` | Ajoute des contrôles à un conteneur ou une fenêtre ; renvoie le premier. |
| `c:focus()` | Donne le focus. |
| `c:menucontextuel(élément, ...)` | Menu contextuel ; le choix arrive dans surselection. |
| `c:redessiner()` | Redessine le contrôle. |
| `fen:fermer()` | Ferme la fenêtre. |
| `fen:agrandir()` | Agrandit (maximise) la fenêtre ; aussi `fen:maximiser()`. |
| `fen:réduire()` | Réduit (minimise) la fenêtre dans le Dock ou la barre des tâches ; aussi `fen:minimiser()`. |
| `fen:restaurer()` | Rend à la fenêtre sa taille normale (après agrandir, réduire ou plein écran). |
| `fen:premierplan()` | Met la fenêtre au premier plan (aussi juste après sa création, ou après une boîte de dialogue). |
| `fen:pleinécran([actif])` | Plein écran ; `fen:pleinécran(faux)` : retour à la fenêtre normale. |
| `fen.étatfenêtre` | État de la fenêtre : `normale`, `agrandie`, `reduite` ou `pleinecran` (lecture et écriture). Un changement d'état déclenche `surredimension` (`ev.texte` : le nouvel état). |
| `fen:fixerthème(nom, [sombre], [densité])` | Change le thème (densité : `compacte`). |
| `onglets:ajouterpage(titre : chaine, [disposition])` | Ajoute une page ; renvoie son conteneur. |
| `liste:ajouter(élément, ...)` | Ajoute (listes et combos). |
| `liste:insérer(i : entier, élément) : logique` | Insère. |
| `liste:supprimer(i : entier)` | Supprime. |
| `liste:vider()` | Vide. |
| `liste:sélectionner(i : entier)` | Sélectionne. |
| `liste:sélection()` | Index sélectionné. |
| `liste:nombre() : entier` | Nombre d'éléments. |
| `liste:élément(i : entier)` | Texte d'un élément. |
| `liste:modifier(i : entier, texte : chaine)` | Modifie. |
| `liste:chercher(texte : chaine)` | Recherche. |
| `tableau:ajoutercolonne(titre : chaine, [largeur : entier], [alignement])` | Ajoute une colonne. |
| `tableau:ajouterligne(cellule, ...)` | Ajoute une ligne. |
| `tableau:cellule(ligne, colonne : entier) : chaine` | Texte d'une cellule. |
| `tableau:fixercellule(ligne, colonne : entier, texte : chaine)` | Modifie une cellule. |
| `tableau:sélection()` | Ligne sélectionnée. |
| `tableau:trier(colonne : entier, [croissant])` | Trie. |
| `arbre:ajouter(chemin...)` | Ajoute un nœud ("A", "B" ou "A/B"). |
| `arbre:déplier(chemin...)` | Déplie. |
| `arbre:replier(chemin...)` | Replie. |
| `arbre:supprimer(chemin...)` | Supprime. |
| `arbre:vider()` | Vide. |
| `barremenu:ajouter(chemin...)` | Ajoute un élément de menu ("Fichier", "Ouvrir") ; le choix arrive dans surselection (ev.chemin). |
| `cases:coche([i : entier]) : logique` | État d'une case. |
| `cases:cocher(i : entier, [b])` | Coche une case. |
| `graphe:ajouterdonnée(série, catégorie, valeur)` | Ajoute une donnée. |
| `graphe:libellécatégorie(i : entier, texte : chaine)` | Libellé de catégorie. |
| `graphe:libellésérie(i : entier, texte : chaine)` | Libellé de série. |
| `graphe:fixergenre(genre)` | Genre de graphe. |
| `grille:ajoutercolonne{nom=, titre=, genre=, largeur=, choix=, décimales=}` | Ajoute une colonne (genre : texte, nombre, date, image, bouton, combo, case) ; renvoie la colonne. |
| `grille:ajouterligne(cellule, ...)` | Ajoute une ligne. |
| `grille:remplacerlignes(lignes : table) : entier` | Remplace toutes les lignes en un appel ({{cellule, ...}, ...}) ; renvoie le nombre de lignes. |
| `grille:cellule(ligne, colonne : entier) : chaine` | Valeur d'une cellule (colonne = nom ou index). |
| `grille:fixercellule(ligne, colonne : entier, valeur)` | Modifie une cellule. |
| `grille:nombre() : entier` | Nombre de lignes. |
| `grille:trier(colonne : entier, [croissant])` | Trie. |
| `grille:chercher(colonne : entier, valeur, [exact : logique], [début : entier])` | Cherche une ligne. |
| `grille:fixerpied(colonne : entier, genre)` | Pied de colonne : somme, moyenne, min, max, nombre. |
| `grille:ajouterformat(colonne : entier, opérateur, valeur, {fond=, texte=, ligneentière=})` | Mise en forme conditionnelle. |
| `grille:fixermodifiable([b])` | Mode saisie. |
| `grille:verscsv([sep : chaine]) : chaine` | Export CSV. |
| `grille:chargercsv(chemin : chaine, [sep : chaine])` | Import CSV. |
| `grille:versjson() : chaine` | Export JSON. |
| `grille:chargerjson(chemin : chaine)` | Import JSON. |
| `panneau:défilera(x : nombre, y : nombre)` | Fait défiler. |
| `panneau:defilerde(dx, dy)` | Fait défiler d'un décalage. |
| `panneau:position()` | `{x, y}` : défilement ; `{largeur, hauteur}` : taille du contenu ; `{vuelargeur, vuehauteur}` : zone visible. |
| `panneau:volet(contrôle, [largeur : entier])` | Volet latéral : `contrôle`, déjà ajouté au panneau, est placé à droite de la zone visible, juste avant l'ascenseur vertical, sur toute la hauteur ; il ne défile pas et ne compte pas dans le contenu (`largeur` par défaut : sa `largeurfixe`, sinon 120). `panneau:volet(nul)` l'enlève ; `contrôle.visible = faux` le cache et rend la place. |
| `pdf:ouvrir(chemin : chaine)` | Ouvre un PDF. |
| `pdf:enregistrer([chemin : chaine])` | Enregistre. |
| `éditeur:ouvrir(chemin : chaine, [créer])` | Ouvre (ou active) un fichier dans un onglet ; renvoie l'uid du document. `créer = vrai` : fichier absent accepté. |
| `éditeur:nouveau([titre : chaine])` | Nouveau document vide ; renvoie son uid. |
| `éditeur:texte([uid]) : chaine` | Texte d'un document (actif par défaut). |
| `éditeur:enregistrer([chemin : chaine], [uid])` | Écrit le document sur disque et le marque enregistré ; renvoie le chemin. |
| `éditeur:fermer([uid])`, `éditeur:actif()`, `éditeur:activer(uid)` | Ferme un document ; uid du document actif ; active un document. |
| `éditeur:documents()` | Documents ouverts : liste de `{uid, chemin, titre, modifie}`. |
| `éditeur:chemin([uid])`, `éditeur:modifie([uid])`, `éditeur:chercherdocument(chemin)` | Chemin ; modifications non enregistrées ; uid du document ouvert sur ce chemin (nul sinon). |
| `éditeur:aller(ligne, [colonne], [uid])`, `éditeur:curseur()` | Place le curseur ; position `{ligne, colonne}` (à partir de 1). |
| `éditeur:insérer(texte)`, `éditeur:sélection()`, `éditeur:motcourant()` | Insère au curseur ; texte sélectionné ; mot sous le curseur. |
| `éditeur:commande(nom : chaine)` | `annuler`, `retablir`, `couper`, `copier`, `coller`, `toutselectionner`, `dupliquer`, `commenter`, `indenter`, `desindenter`. |
| `éditeur:diagnostics(liste : table, [uid])` | Souligne des problèmes : liste de `{ligne, colonne, longueur, genre, message}` (celle de `lexis.vérifier`). |
| `éditeur:pointsarrêt([uid])`, `éditeur:taillepolice(taille)`, `éditeur:minicarte([b])` | Lignes des points d'arrêt (F9) ; taille de la police ; minicarte. |
| `éditeur:chercher(texte : chaine, [{casse=, motentier=, arrière=}])` | Sélectionne l'occurrence suivante ; vrai si trouvée. |
| `éditeur:remplacer(texte, remplacement, [options])`, `éditeur:remplacertout(...)` | Remplace la sélection puis cherche la suivante ; remplace tout (renvoie le nombre). |
| `éditeur:lignexécution([ligne], [uid])` | Surligne la ligne d'exécution du débogueur (sans ligne : l'efface). |
| `éditeur:basculerpointarrêt()`, `éditeur:effacerpointsarrêt()` | Point d'arrêt sur la ligne du curseur ; retire tous les points d'arrêt. |
| `éditeur:pressepapiers(texte : chaine)` | Copie un texte dans le presse-papiers. |
| `markdown:charger(chemin : chaine) : table?` | Remplace le contenu par celui d'un fichier .md (relatif au dossier du programme) et revient en haut. |
| `markdown:ajouter(texte : chaine, ...)` | Ajoute du texte Markdown à la fin, chacun sur une nouvelle ligne ; le défilement est conservé. |
| `markdown:vider()` | Efface le contenu. |
| `markdown:défilera(position : entier)` | Fait défiler : nombre de pixels depuis le haut, `"debut"` ou `"fin"`. |
| `markdown:position()` | Défilement actuel en pixels depuis le haut. |
| `c:détruire()` | Retire le contrôle (et son contenu) de sa fenêtre. |
| `éditeur:fixertexte(texte : chaine, [uid], [enregistre]) : logique` | Remplace le texte d'un document (annulable) ; `enregistre = vrai` le marque enregistré. |
| `éditeur:langage([langage], [uid]) : chaine` | Langage d'un document : `"sql"` (coloration, complétion et commentaires `--` SQL), `"lexis"`, `"texte"` (sans coloration), un langage défini par `interface.définirlangage`, ou `"markdown"` (coloration Markdown ; la complétion propose les noms donnés par `éditeur:noms`, « libellé<TAB>détail ») ; `""` : d'après l'extension (`.sql` = SQL). Sans argument : langage du document actif. |
| `éditeur:pastille(texte : chaine, [uid], [couleur : chaine])` | Pastille affichée après le titre de l'onglet (`""` : aucune) ; couleur `"#RRGGBB"`, par défaut celle du thème. |
| `éditeur:accueil(lignes : table)` | Texte centré affiché quand aucun onglet n'est ouvert (première ligne en couleur d'accent, deuxième ligne discrète) ; liste vide : accueil par défaut de l'atelier. |
| `éditeur:noms(liste : table)` | Noms proposés par la complétion ; en SQL, `"table"` et `"table.colonne"` (les colonnes sont proposées après `table.`). |
| `éditeur:lecture([uid])`, `éditeur:lecture(b, [uid], [bords])` | Lecture seule d'un document ; `bords = vrai` : l'éditeur envoie `"cmd:edge:next"` / `"cmd:edge:prev"` (`sursélection`) quand on cherche à dépasser la fin ou le début (flèches, Page suivante, molette) : consultation par blocs. |
| `éditeur:premièreligne([n : entier], [uid]) : entier` | Numéro affiché pour la première ligne dans la marge (bloc d'un grand fichier). |
| `éditeur:défilement([ligne], [uid]) : table` | Sans argument : `{première, visibles, total}` ; avec une ligne : la place en haut de la vue. |
| `éditeur:titre([texte], [uid])`, `éditeur:marquer(modifie, [uid])` | Titre de l'onglet ; marque le document modifié (vrai) ou enregistré (faux). |
| `éditeur:blocs([uid]) : table` | Blocs du diagramme de structure : liste de `{genre, début, fin, niveau}` (genre : routine, condition, choix, boucle, essai, section, bloc). |
| `éditeur:analyser()` | Ré-analyse les documents ouverts (après `interface.définirlangage`). |
| `interface.définirlangage(nom, {...})` | Définit (ou remplace) un langage pour les éditeurs. Coloration : `titre`, `extensions` (`{".py"}` ou un nom de fichier, `"makefile"`), `motsclés`, `types`, `fonctions`, `constantes` (tables de mots ou texte « a b c »), `casse` (faux : insensible), `commentaire` (`{"//", "#"}`), `commentairebloc` (`{"/*", "*/"}`), `documentation` (préfixes de commentaires de documentation), `chaînes` (`"\"'"`), `chaîneslongues` (`{"\"\"\""}`), `échappement`, `directive` (`"#"` : ligne de préprocesseur), `annotation` (`"@"`), `variable` (`"$"`), `identificateurs` (caractères en plus), `définitions` (mots suivis d'un nom de routine), `appels` (`nom(` coloré), `balises` (HTML/XML). Structure : `blocs` (`accolades`, `indentation`, `motsclés`, `balises`, ou plusieurs), `crochets` (`[ ]` ouvrent des blocs), `structure = {routines=, conditions=, boucles=, essais=, sections=, branches=, ouvrants=, fermants=, modificateurs=}` (nature des blocs d'après le premier mot de leur ligne d'en-tête). Édition : `commenter` (marque de Ctrl+B), `indenteraprès` (fins de ligne qui indentent la suivante). Un document prend ce langage d'après son extension, ou par `ed:langage(nom)`. |
| `interface.langages()`, `interface.langagede(chemin)`, `interface.supprimerlangage(nom)` | Langages définis `{nom, titre, extensions}` ; langage d'un chemin (nul si aucun) ; retrait d'une définition. |
| `interface.toile([{mode=, grille=, magnétisme=, taillegrille=}])` | Toile vectorielle : édition directe d'une scène SVG (rectangles, ellipses, lignes, flèches, chemins de Bézier, textes en boîte, images, SVG imbriqués). `mode` : `edition` (défaut), `galerie` (planche cliquable), `plateau` (cartes déplaçables), `lecture` (plein cadre, sans décor). Souris : clic, Maj+clic, rectangle de sélection, 8 poignées (Maj : proportions), magnétisme sur la grille, les guides et les formes voisines (guides intelligents). Clavier : Suppr, flèches (Maj : 10), Cmd+A/C/X/V/D/Z/Y/G (Maj+G : dégrouper), Cmd+0 ajuster, Cmd+1 100 %, Espace+glisser, Cmd+molette zoom. Double-clic sur un texte : saisie ; sur un chemin : nœuds. Événements : `sursélection` (identifiants séparés par des virgules ; en galerie et plateau : le groupe `page-N`), `surchangement` (action : creation, deplace, redimension, noeud, texte, suppression…, détail par `t:action()`), `surdoubleclic`, `surclicdroit`. |
| `toile:chargersvg(code[, dossier])` · `toile:chargerfichier(chemin)` · `toile:svg([{compact=, images=, sélection=}])` | Charge ou produit du SVG standard (calques `data-calque`, groupes `data-groupe`, textes en boîte `data-boîte`, liens `data-composant`). `images = vrai` incorpore les images (data:) ; `sélection = vrai` : la sélection seule, recadrée. |
| `toile:ajouter{genre=, ...}` · `toile:modifier(id \| {ids}, {props})` · `toile:forme(id)` · `toile:formes()` · `toile:supprimer([ids])` · `toile:vider()` | Formes et propriétés : genre (rectangle, ellipse, cercle, ligne, fleche, chemin, texte, image), nom, x, y, largeur, hauteur, rotation, opacite, remplissage (couleur ou `linear(angle,#c1,#c2)`), contour, epaisseur, pointilles, rayon, ombre, chemin (données SVG), flechedebut, flechefin, texte, police (Poppins, Lora, Mono), taille, gras, italique, alignement, interligne, image, calque, groupe, donnees, verrouille, masque. Les modifications successives d'une même propriété s'annulent en une fois. |
| `toile:sélection()` · `toile:sélectionner(ids \| "groupe:g")` · `toile:boîte([id])` · `toile:montrer(groupe, [décalage])` | Sélection, boîte englobante, défilement jusqu'à un groupe (avec decalage : le point situé à decalage sous son haut est amené en haut de la vue ; appliqué après l'ajustement si la vue vient d'être affichée ou rechargée). |
| `toile:outil([nom, {href=, ratio=, données=, maintenir=}])` · `toile:style{remplissage=, contour=, épaisseur=, police=, taille=}` · `toile:ensaisie()` | Outil actif (selection, rectangle, ellipse, ligne, fleche, plume, texte, image, main, noeuds) et style des nouvelles formes ; vrai pendant la saisie d'un texte. |
| `toile:aligner(gauche \| centre \| droite \| haut \| milieu \| bas \| repartirh \| repartirv)` · `toile:ordre(avant \| arriere \| premierplan \| arriereplan)` · `toile:grouper()` · `toile:dégrouper()` · `toile:dupliquer()` · `toile:copier()` · `toile:coller()` · `toile:booléen(union \| difference \| intersection \| exclusion)` | Opérations sur la sélection (une forme seule s'aligne sur la planche). |
| `toile:calques()` · `toile:calque(nom, {visible=, verrouillé=, renommer=, supprimer=, monter=, descendre=})` | Calques (créé s'il n'existe pas). |
| `toile:grille{taille=, visible=, magnétisme=, objets=}` · `toile:guide("v" \| "h", position)` · `toile:zoom([%])` · `toile:ajuster([largeur])` · `toile:dimensions([l, h])` · `toile:fond(couleur)` | Vue et planche. |
| `toile:annuler()` · `toile:rétablir()` · `toile:historique()` · `toile:mémoriser()` · `toile:action()` · `toile:png(chemin[, largeur])` · `toile:versécran(x, y)` · `toile:versscène(x, y)` | Historique, dernière action, rendu PNG, conversions de repères. |
| `toile:contours([ids], [précision=0.05])` · `toile:rendu(chemin, largeur_px, hauteur_px, {x=, y=, largeur=, hauteur=, ids=, noir=vrai, images=vrai})` | Géométrie pour la fabrication (laser, traceur, CNC) : `contours` aplatit les formes (rotation comprise) en polylignes `{id, calque, genre, ferme, points = {x1, y1, …}}` en coordonnées de la scène (un texte donne sa boîte) ; `rendu` écrit le PNG d'une zone de la scène sur fond blanc, formes pleines en noir (`noir = faux` : couleurs d'origine), restreint aux formes `ids` s'il est donné. |
| `toile:chargerpages({svg...}, {colonnes=, écart=, légendes=, choisie=, garderposition=})` | Planche de pages ou de vignettes (aperçu de document, trieuse de diapositives, plateau de storyboard) : chaque page est le groupe `page-N`. |
| `interface.journal()` | Journal coloré de type shell (fond sombre, une couleur par ligne, retour à la ligne, suit la fin tant qu'on ne remonte pas ; Ctrl+C ou clic droit : copie). |
| `journal:ajouter(texte : chaine, [genre])` | Ajoute une ou plusieurs lignes ; genre : etape (jaune), ok (vert), commande (bleu-gris), avertissement (orange), erreur (rouge), texte (défaut). |
| `journal:vider()` / `journal:texte()` | Efface le journal / tout son texte. |
| `interface.cadrage([texte : chaine])` | Cadrage carré d'une image (choix de l'icône d'une application ; images PNG, JPEG, GIF) : l'image entière avec un cadre ; glisser dans le cadre le déplace, la molette ou le coin bas droit change sa taille, un clic hors du cadre le centre là. `valeur` (ou `ev.texte` de `surchangement`) : « gauche,haut,cote » en fractions de l'image. |
| `cadrage:charger(chemin : chaine, [cadrage]) : table?` | Affiche l'image avec le cadrage « gauche,haut,cote » (défaut : le plus grand carré centré) ; renvoie {largeur, hauteur}, nul si l'image est illisible. |
| `cadrage:vider()` | Retire l'image. |
| `cadrage:image()` | Vrai si une image est affichée. |
| `interface.diagramme([{modifiable=, déplaçable=, direction=}])` | Canevas de diagramme (nœuds et liens) : glisser le fond déplace la vue, la molette zoome autour du pointeur, + / - / 0 zooment ou cadrent tout ; `déplaçable` : les nœuds se déplacent à la souris (sans création de liens ; `surchangement`, `d:action()` donne la nouvelle position) ; en mode `modifiable`, glisser depuis la pastille d'un bord (titre ou ligne) vers un autre nœud crée un lien (`surchangement`, `d:action()`), Suppr demande une suppression. `direction` : `droite` (défaut) ou `bas`. `sursélection` : `ev.texte` = id du nœud, `"lien:<id>"` ou `""` ; `ev.index` = ligne. |
| `diagramme:noeud{id=, titre=, soustitre=, lignes=, x=, y=, couleur=, forme=, pastille=, jauge=}` | Ajoute ou met à jour un nœud. `lignes` : textes ou `{texte=, détail=, marque=}` (marque : PK, FK…) ; `forme` : `table` (défaut) ou `boite` ; `pastille` : texte en haut à droite ; `jauge` : 0 à 1 ; sans `x`/`y`, placé à droite de l'existant. |
| `diagramme:lien{id=, de=, a=, deligne=, aligne=, libellé=, flèche=, pointillé=, couleur=, épaisseur=} : chaine` | Ajoute ou met à jour un lien (`deligne`, `aligne` : lignes de départ et d'arrivée, 0 = le nœud) ; renvoie son id. |
| `diagramme:supprimer(id)`, `:vider()`, `:noeuds()`, `:liens()` | Supprime un nœud (et ses liens) ou un lien ; tout ; liste `{id, titre, x, y, largeur, hauteur, masqué}` ; liste `{id, de, a, deligne, aligne, libellé}`. |
| `diagramme:noeuds(liste)`, `:liens(liste)` | Ajoutent (ou mettent à jour) tous les nœuds, ou tous les liens, d'une liste de tables comme celles de `noeud{}` et `lien{}`, en une fois ; renvoient leur nombre. Pour des milliers d'éléments : bien plus rapide qu'un appel par élément. |
| `diagramme:suspendre([b])` | Pendant la construction d'un grand graphe, rien n'est dessiné ; `suspendre(faux)` reprend le dessin. |
| `diagramme:filtrer(id, [niveaux], [sens])`, `:filtrer()` | N'affiche que les nœuds à au plus `niveaux` liens (défaut 1) de `id` : `entrants` (amont : ce qui mène à lui), `sortants` (aval) ou `tous` (les deux sens, parcourus séparément) ; renvoie le nombre de nœuds visibles. Sans argument : tout réafficher. `disposer()` et `ajuster()` ne tiennent compte que des nœuds visibles. |
| `diagramme:centrer(id, [zoom])` | Sélectionne le nœud et le place au centre de la vue, avec au moins ce zoom en % (défaut 80) ; renvoie faux s'il n'existe pas. |
| `diagramme:sélection()`, `:sélectionner([id], [ligne])` | `{genre = noeud \| lien \| "", id, ligne}` ; sélectionne un nœud et l'amène dans la vue. |
| `diagramme:action()` | Dernière action de l'utilisateur (`surchangement`) : `{action = deplace \| lien \| supprimer, id, de, a, deligne, aligne, x, y}` (`x`, `y` : nouvelle position du nœud déplacé). |
| `diagramme:disposer([direction])`, `:ajuster([zoom_min])`, `:zoom([facteur])`, `:position(id, [x, y])`, `:modifiable([b])`, `:deplacable([b])` | Disposition automatique en couches (une couche très longue est répartie sur plusieurs colonnes) ; tout dans la vue (`zoom_min` en % : un grand diagramme reste lisible, cadré sur son début) ; zoom (renvoie le %) ; place un nœud, ou sans x, y renvoie `{x, y, largeur, hauteur}` ; autorise ou non les modifications, le déplacement des nœuds. |
| `interface.concepteur{projet=, fichier= \| nom=}` | Canevas du concepteur de formulaires (aperçu réel, glisser-déposer, repères, poignées) ; `fichier` : un `form_<nom>.prg` à rouvrir, `nom` : un formulaire neuf. `sursélection` : élément sélectionné ; `surchangement` : dessin modifié à la souris ou au clavier. |
| `interface.palette(concepteur)` | Palette du concepteur (glisser ou cliquer pour ajouter). |
| `concepteur:nom()`, `concepteur:code()`, `concepteur:codeassocie([chemin])` | Nom du formulaire ; texte de `form_<nom>.prg` ; fichier de code associé. |
| `concepteur:noeuds()`, `concepteur:élément([uid])` | Éléments `{uid, nom, genre, chemin, niveau, conteneur}` ; un élément `{uid, nom, genre, racine, conteneur}`. |
| `concepteur:sélection()`, `concepteur:sélectionner([uid])` | uid sélectionné ; sélectionne (sans argument : la fenêtre). |
| `concepteur:propriétés([uid])`, `concepteur:fixerpropriété(nom, valeur, [uid])` | Propriétés `{nom, genre, valeur, choix}` ; modification (« nom » renomme) : nul ou le message d'erreur. |
| `concepteur:événements([uid])`, `concepteur:associer(événement, procédure, [uid])` | Événements `{nom, procédure}` ; association (`""` la retire). |
| `concepteur:supprimer()`, `:monter()`, `:descendre()`, `:sortir()` | Commandes sur l'élément sélectionné. |
| `concepteur:ajouterpersonnalisé(projet, genre, base, expression : chaine) : chaine` | Contrôle personnalisé dans `wdlexis_palette.json` ; nul ou le message d'erreur. |
| `interface.état{projet=, fichier= \| nom=}` | Canevas de l'éditeur d'états (zones à l'échelle, glisser-déposer, poignées, repères, hauteur des zones) ; `fichier` : un `etat_<nom>.prg` à rouvrir, `nom` : un état neuf. `sursélection` : sélection ; `surchangement` : état modifié à la souris ou au clavier. |
| `interface.paletteétat(état)` | Palette de l'éditeur d'états (glisser ou cliquer pour ajouter). |
| `état:nom()`, `état:code()`, `état:codeexemple()` | Nom de l'état ; texte de `etat_<nom>.prg` ; code Lexis+ qui le remplit. |
| `état:noeuds()`, `état:élément()` | L'état, ses zones et leurs éléments `{uid, nom, genre, chemin, niveau, conteneur}` ; la sélection `{uid, nom, genre, titre, aide}`. |
| `état:sélection()`, `état:sélectionner([uid])` | uid sélectionné ; sélectionne (sans argument : l'état). |
| `état:propriétés()`, `état:fixerpropriété(nom, valeur, [cible])` | Propriétés de la sélection `{nom, genre, valeur, choix, cible}` ; modification : nul ou le message d'erreur. |
| `état:renommer(uid, nom : chaine, projet) : table` | Renomme l'état, une zone ou un élément : `{message, ancien}`. |
| `état:supprimer()`, `:monter()`, `:descendre()`, `:nouvellezone([genre])`, `:zoom([facteur])` | Commandes de l'éditeur. |
| `état:aperçu(chemin : chaine, [projet]) : table?` | PDF d'aperçu (chaque zone trois fois) : `{chemin, erreurs}`. |

### Paquet `lexis`

Le langage depuis Lexis+ : analyse, documentation et exécution de programmes
(outils d'atelier) - disponible par son nom (`lexis.…`) ou par `paquet("lexis")`.
Voir le chapitre 8.2.

| Fonction | Description |
| --- | --- |
| `lexis.charger(chemin : chaine) : table` | Charge les procédures et fonctions d'un fichier `.prg` dans le programme en cours (extensions, greffons) ; renvoie la liste de leurs noms. Le fichier ne doit contenir que des procédures ; recharger le même fichier remplace ses procédures, un nom déjà défini ailleurs est refusé. |
| `lexis.procédure(nom : chaine)` | Référence d'une procédure ou d'une fonction par son nom (nul si elle n'existe pas), à passer à `appeler(ref, ...)`. |
| `lexis.vérifier(source, [{nom=, projet=, globales=, appelsinconnus=, collisions=, types=, suggestions=}]) : table` | Analyse un texte comme l'atelier (syntaxe, variables non déclarées, appels inconnus, collisions de noms, types déclarés, invitations à typer — chapitre 8) ; renvoie la liste `{ligne, colonne, longueur, genre, message}` ; `genre` : erreur, avertissement, info ; `projet` : dossier dont les procédures et les globales sont connues ; `collisions = faux`, `types = faux`, `suggestions = faux` coupent ces contrôles. |
| `lexis.graphe(dossier : chaine) : table` | Graphe du projet (vue projet de l'atelier) : {dossier, fichiers}, fichiers .prg triés par chemin (dossiers cachés exclus), chacun {chemin, relatif, lignes, appels, entites} ; entites : {nom, affichage, genre (procedure ou fonction), ligne, derniere, appels}. |
| `lexis.structure(source) : table` | Procédures, fonctions et globales définies : liste de `{nom, genre, ligne, colonne}`. |
| `lexis.documentation([paquet]) : table` | Liste de `{paquet, signature, typée, résultat, nom, propriétaire, méthode, description}` ; `typée` : la signature avec ses types (`longueur(s : chaine) : entier`), `résultat` : le type du résultat (`""` s'il est inconnu). |
| `lexis.paquets() : table` | Paquets disponibles : liste de `{nom, description, global}`. |
| `lexis.motsclés()` | Mots-clés du langage. |
| `lexis.exécuter(chemin : chaine, [{arguments=, sursortie=, surdemande=, surfin=, déboguer=, pasàpas=, pointsarrêt=, surpause=, profil=, surprofil=}])` | Exécute un `.prg` dans un interpréteur séparé, sans bloquer l'appelant ; renvoie l'exécution. `sursortie(texte)`, `surdemande(invite)`, `surfin(ev)` avec `ev = {ok, message, source, ligne}`. Débogage : `pointsarrêt = {{source=, lignes={…}}}`, `pasàpas` (pause sur la première instruction), `surpause(ev)` avec `ev = {source, ligne, pile, globales}` ; `pile[1]` est le cadre courant `{nom, source, ligne, variables}`, chaque variable `{nom, valeur, genre, portée, table}`. Profil : `profil = vrai` ou `surprofil(rapport)` (rapport du paquet `profileur`, reçu avant `surfin`). |
| `lexis.outil(nom : chaine) : chaine?` | Chemin d'un outil livré avec le runtime (`wdlexisgen`…), cherché comme la chaîne de génération de wdlexis+ : à côté de l'exécutable, dans `Contents/Resources` d'un paquet macOS (`.app`), dans leur sous-dossier `gen/<cible>` (`macos-arm64`…), puis dans le dossier parent ; nul s'il est absent. |
| `lexis.définition(source, ligne, colonne : entier, [{nom=, projet=}]) : table` | Définition du symbole à cette position (procédure, locale, globale, paramètre) dans le texte et le projet : liste de `{chemin, ligne, colonne, longueur, genre, déclaration, code}`. |
| `lexis.usages(source, ligne, colonne : entier, [{nom=, projet=}]) : table` | Usages du symbole (déclarations, appels, lectures, affectations, `@NOM`), même forme. |
| `lexis.infobulle(source, ligne, colonne : entier, [{nom=, projet=}]) : chaine?` | Texte d'infobulle du nom à cette position ; nul sinon. |
| `lexis.formater(source, [dossier : chaine]) : table` | Formate selon le `.lexisformat` du dossier : `{texte, modifie, ok, message}`. |
| `lexis.accentuer(source) : table` | Mots-clés et noms connus écrits avec leurs accents, rien d'autre : `{texte, modifie, ok, message}` (menu Édition › Accentuer le document). |
| `lexis.conventions([dossier : chaine]) : table` | `{fichier, texte}` des conventions en vigueur (fichier vide : par défaut). |
| `x:envoyer(texte : chaine)` | Fournit une ligne à la saisie en attente. |
| `x:lire() : chaine` | Sortie accumulée depuis la dernière lecture (sans `sursortie`). |
| `x:actif()`, `x:attentesaisie()` | En cours d'exécution ; en attente d'une saisie. |
| `x:arrêter()`, `x:attendre()` | Demande l'arrêt (et ferme ses fenêtres) ; attend la fin (vrai si sans erreur). |
| `x:chemin() : chaine` | Chemin du programme exécuté. |
| `x:continuer()`, `x:pas()`, `x:passer()`, `x:sortir()` | En pause : reprend ; pas à pas (entre dans les procédures) ; pas principal ; termine la procédure en cours. |
| `x:pause()`, `x:enpause()` | Interrompt à la prochaine instruction ; vrai si le programme est en pause. |
| `x:pointsarrêt(source, lignes : table)` | Remplace les points d'arrêt d'un fichier pendant l'exécution. |
| `x:modifier(nom : chaine, valeur, [cadre], [portée]) : chaine` | En pause : change une variable (même type, ou littéral `12`, `1.5`, `"texte"`, `vrai`, `faux`, `nul`, `{}`). |
| `x:table(nom : chaine, [cadre], [portée], [chemin : chaine]) : table` | En pause : entrées de la table `{nom, valeur, genre, clef, table}` (chemin : clefs codées successives). |
| `x:modifiertable(nom, cadre, portée, chemin, clef, valeur)`, `x:supprimerentrée(nom, cadre, portée, chemin, clef)` | En pause : modifie, ajoute ou supprime une entrée de table. |

### Paquet `test`

Tests unitaires (chapitre 8, *Tests unitaires*) - disponible par son nom
(`test.…`). Une assertion qui échoue arrête le test (« échec ») ; les messages
optionnels précèdent l'explication.

| Fonction | Description |
| --- | --- |
| `test.égal(obtenu, attendu, [message : chaine])` | Égalité (tables comparées en profondeur, `2 = 2.0`). |
| `test.différent(a, b, [message : chaine])` | Les valeurs diffèrent. |
| `test.vrai(v, [message])`, `test.faux(v, [message])`, `test.vérifier(condition, [message])` | Valeur vraie / fausse ; condition. |
| `test.proche(obtenu, attendu, [écart], [message : chaine])` | Nombres égaux à l'écart près (`1e-9`). |
| `test.nul(v, [message])`, `test.nonnul(v, [message])` | Valeur nulle / non nulle. |
| `test.contient(chaine_ou_table, élément, [message : chaine])` | Sous-chaîne ou élément d'une table. |
| `test.type(v, type, [message])` | Type déclaré attendu (`nombre`, `entier`, `chaîne`, `table`…). |
| `test.erreur(@PROC, arguments...) : chaine` | L'appel doit échouer ; renvoie le message d'erreur. |
| `test.échec(message)`, `test.ignorer(raison)` | Fait échouer le test ; l'arrête en « ignoré ». |
| `test.exécuter([filtre]) : objet` | Lance les procédures `TEST_…` du programme en cours ; renvoie `{total, réussis, échecs, erreurs, ignores, ok, résultats}`, chaque résultat `{nom, fichier, ligne, statut, message, ligneerreur, sourceerreur, ms, assertions}`. |
| `test.lancer(dossier_ou_fichier, [filtre]) : objet` | Lanceur complet (un interpréteur neuf par fichier de test), même résultat. |
| `test.rapport(résultats) : chaine` | Rapport texte. |

### Paquet `profileur`

Temps et mémoire d'un programme - disponible par son nom (`profileur.…`).

```lexis
profileur.démarrer()
CALCUL_LONG()
locale r = profileur.arrêter()
? profileur.texte(r)
```

| Fonction | Description |
| --- | --- |
| `profileur.démarrer()`, `profileur.arrêter()` | Démarre ; arrête et renvoie le rapport `{durée_ms, fonctions, lignes, mémoire, courbe, texte}`. |
| `profileur.mesurer(@PROC, arguments...) : objet` | Profil d'un seul appel. |
| `profileur.rapport()`, `profileur.actif()` | Rapport intermédiaire ; vrai si la mesure est en cours. |
| `profileur.texte([rapport])` | Rapport texte (procédures et lignes les plus coûteuses). |
| `profileur.mémoire() : entier` | Mémoire résidente du processus, en Ko. |

`fonctions` : `{nom, source, ligne, appels, total_ms, propre_ms, tables}` triées
par temps propre ; `lignes` : `{source, ligne, passages, ms}` ; `mémoire` :
`{debut_ko, fin_ko, pic_ko, tables}` ; `courbe` : `{s, ko}` toutes les 20 ms. Le
profileur arrêté ne coûte rien ; en marche, quelques dizaines de nanosecondes par
instruction.

### Paquet `publication`

Mise en page, PDF, HTML, importation et vectorisation - disponible par son nom (`publication.…`) ou par `paquet("publication")`. Un seul moteur de mise en page sert l'aperçu (toile), le SVG et le PDF : ce que l'on voit est ce qui est publié.

| Appel | Rôle |
| --- | --- |
| `publication.paginer(markdown[, gabarit]) : table` | Met en page un Markdown enrichi : `{pages = {svg...}, titres = {{niveau, texte, id, page}}, nbpages, largeur, hauteur, durée}`. |
| `publication.pdf(chemin : chaine, markdown[, gabarit]) : table` | PDF vectoriel : texte réel, polices TrueType incorporées en sous-ensemble, signets, liens, sommaire, index, renvois, balisage d'accessibilité (StructTreeRoot). `qualité` : standard, hd, ecran, impression (repères de coupe) ; `accessible = faux` pour ne pas baliser. |
| `publication.pdfsvg(chemin, pages[, {titre=, auteur=, signets = {{titre=, page=, niveau=}}, qualité=}])` | PDF d'une suite de SVG (codes ou chemins) : diapositives, planches. |
| `publication.html(markdown[, préfixe : chaine]) : chaine` | Fragment HTML (titres avec ancres, tableaux, encadrés, figures, cases). |
| `publication.titres(markdown)` · `publication.textebrut(markdown)` · `publication.ancre(texte)` · `publication.mesurer(texte[, police, taille, gras])` | Plan, texte brut, ancre d'un titre, largeur d'un texte (points). |
| `publication.png(svg, chemin[, largeur, dossier])` · `publication.tailleimage(chemin)` | Rendu PNG d'un SVG ; dimensions d'une image ou d'un SVG. |
| `publication.importer(source, destination[, {page=, largeur=}])` · `publication.pagespdf(chemin)` | PNG, JPEG, GIF, BMP, WEBP (SDL3_image si présente) ou page de PDF (PDFium) convertis en PNG. |
| `publication.boîtesvg(svg)` | Boîte englobante des formes dessinées d'un SVG (transformations et `<use>` compris, épaisseur des traits non comprise) : `{x, y, largeur, hauteur}`, ou `nul` si rien n'est dessiné. |
| `publication.symbolessvg(svg[, {couleur=, taille=}])` | Planche de symboles : un SVG autonome par `<symbol>` → liste de `{id, titre, svg, largeur, hauteur}`. Le titre vient de `<title>`, `aria-label` ou de l'identifiant ; les attributs de présentation de la racine et du symbole sont reportés, les dégradés et symboles cités par `<use>` sont joints ; `couleur` fixe la valeur de `currentColor` ; `taille` : plus grand côté (256 par défaut). |
| `publication.vectoriser(image[, {mode=, couleurs=, lissage=, détail=, aireminimale=, fond=, page=}])` | Vectorisation : mode mono, gris, couleurs, logo, technique, illustration ; renvoie un SVG (un chemin par couleur, courbes de Bézier, angles conservés). |
| `publication.optimisersvg(svg[, {simplifier=, nettoyer=, fusionner=, images=, lisible=}])` | Nettoie (petites taches), simplifie (tolérance), fusionne (même couleur), incorpore les images ; `{svg, avant, après}`. |

**Markdown enrichi** : titres (`{#ancre}`), listes imbriquées et cases, citations, encadrés (`> [!NOTE]`, TIP, WARNING, IMPORTANT, CAUTION), code, tableaux (alignements), figures `![légende](f.svg "titre"){largeur=60%}`, filets, `[[toc]]`, `[[index]]`, `[[saut]]`, `[[i:terme]]`, `[[ref:ancre]]`.

**Gabarit** : format (a4, a5, a3, lettre, livre, carre, 16:9), paysage, marges, margehaut, margebas, margegauche, margedroite, policecorps, policetitres (Poppins, Lora, Mono), taille, interligne, accent, couleurtexte, couleurtitres, justifier, numeroter, chapitrenouvellepage, rectoverso, couverture, titre, soustitre, auteur, date, entete et pied (« gauche|centre|droite » avec {titre}, {chapitre}, {page}, {pages}), dossier (images relatives).

### Paquet `rapport`

États PDF dessinés avec l'éditeur d'états (chapitre 8.4) - disponible par son nom (`rapport.…`).

| Appel | Rôle |
| --- | --- |
| `rapport.début(pdf, [état])` | Commence un état (`etat_<état>.prg` ; sans état : le nom du PDF sans « .pdf ») ; chemin relatif : dossier du programme. « début » s'écrit aussi. Renvoie l'état en cours `r`. |
| `r.ajoute(zone, {variable = valeur, ...})` | Ajoute une zone à la suite ; nouvelle page (avec en-tête et pied) si elle ne tient plus. |
| `r.entête(zone, {variable = valeur, ...})` | Remplace l'en-tête (au départ : la zone « entete ») ; « entête » s'écrit aussi ; zone nul : plus d'en-tête. |
| `r.pied(zone, {variable = valeur, ...})` | Remplace le pied (au départ : la zone « pied ») ; zone nul : plus de pied. |
| `r.fin()` | Calcule {page} et {nombre de page}, écrit le PDF, renvoie son chemin. |
| `r.nombrepages() : entier` | Nombre de pages (définitif après `r.fin()`). |
| `rapport.états() : table` | Noms des états du projet. |

### Paquet `webview`

Pages HTML / CSS / JavaScript dans une fenêtre native (bibliothèque webview chargée à l'exécution) - disponible par son nom (`webview.…`) ou par `paquet("webview")`. Voir le chapitre 5.1.

| Appel | Rôle |
| --- | --- |
| `webview.fenêtre{titre=, largeur=, hauteur=, taille=, fichier=, url=, html=, débogage=, console=}` | Crée une fenêtre web. taille : normale, min, max, fixe ; fichier : page locale (relative au programme) ; débogage = vrai : outils de développement ; console = faux : ne pas renvoyer console.log vers la console Lexis+. |
| `webview.disponible() : logique` | Vrai si la bibliothèque webview est chargée (sinon voir webview.erreur()). |
| `webview.erreur()` | Raison de l'échec du chargement de la bibliothèque (nul si aucune). |
| `webview.version() : chaine` | Version de la bibliothèque webview. |
| `webview.bibliothèque()` | Chemin de la bibliothèque chargée. |
| `webview.url(chemin : chaine) : chaine` | URL file:// d'un fichier local (relatif au dossier du programme). |
| `webview.js(valeur) : chaine` | Littéral JavaScript (JSON) d'une valeur Lexis+ ; les clefs deviennent minuscules, une table vide devient []. |
| `fen:html(code : chaine)` | Affiche du HTML. |
| `fen:naviguer(url : chaine)` | Charge une URL (https://, file://, data:...). |
| `fen:ouvrir(chemin : chaine)` | Charge un fichier HTML local (relatif au dossier du programme). |
| `fen:initialiser(js)` | Ajoute un script exécuté avant chaque page. |
| `fen:évaluer(code : chaine, [@rappel])` | Lexis+ -> JavaScript : évalue du code ; rappel(valeur, erreur) reçoit le résultat. |
| `fen:appeler(fonction : procedure, arg..., [@rappel])` | Lexis+ -> JavaScript : appelle window.fonction(arg...) (chemin "app.maj" accepté) ; rappel(valeur, erreur). |
| `fen:émettre(nom : chaine, [données])` | Lexis+ -> JavaScript : déclenche les écouteurs lexis.sur(nom, fn). |
| `fen:lier(nomjs, [@procédure])` | JavaScript -> Lexis+ : crée window.nomjs(...) (Promise) qui appelle la procédure (par défaut celle du même nom). |
| `fen:délier(nomjs)` | Retire une liaison. |
| `fen:autoriser(nom : chaine, ...)` | JavaScript -> Lexis+ : procédures appelables par lexis.appeler(nom, ...) ; "*" les autorise toutes. |
| `fen:taille(largeur : entier, hauteur : entier, [genre])` | Taille de la fenêtre (genre : normale, min, max, fixe). |
| `fen:exécuter()` | Affiche la fenêtre et traite ses événements jusqu'à sa fermeture. |
| `fen:fermer()` | Ferme la fenêtre (termine fen:exécuter()). |
| `fen.titre`, `fen.prête`, `fen.ouverte` | Titre (lecture et écriture), page chargée, fenêtre encore ouverte. |
| `fen.surprêt`, `fen.surmessage`, `fen.surfermeture` | Procédures : page chargée (ev.url), lexis.envoyer(donnees), après la fermeture. |

Côté JavaScript (script injecté avant chaque page) :

| Appel | Rôle |
| --- | --- |
| `nomjs(arg...)` | Fonction liée par fen:lier ; renvoie une Promise. |
| `lexis.appeler(nom, arg...)` | Procédure autorisée par fen:autoriser ; renvoie une Promise. |
| `lexis.envoyer(données)` | Message reçu par fen.surmessage. |
| `lexis.journal(...)` | Écrit dans la console Lexis+ (comme console.log). |
| `lexis.sur(nom, fn)`, `lexis.retirer(nom, fn)` | Écouteurs des événements envoyés par fen:émettre. |
| `lexis.prêt` | Vrai une fois la page chargée. |

### Paquet `vision`

Caméra et détection des mains, sans Python - disponible par son nom (`vision.…`) ou par
`paquet("vision")`.

Le paquet s'appuie sur deux bibliothèques, chargées à l'exécution :

- **SDL3** (celle de l'interface) pour la caméra : V4L2 ou PipeWire sous Linux, AVFoundation
  sous macOS, Media Foundation sous Windows ;
- **ONNX Runtime** (licence MIT, version 1.16 ou plus) pour les réseaux de neurones :
  `libonnxruntime.so`, `libonnxruntime.dylib` ou `onnxruntime.dll`. Elle est cherchée :
  - dans l'option `onnxruntime`, puis la variable `WDLEXIS_ONNXRUNTIME` ;
  - dans le dossier `linOS` (`macOS`, `winOS`) à côté de l'exécutable, du dossier courant ou du
    programme ;
  - puis dans les bibliothèques du système.

La détection reprend MediaPipe Hands :

- un détecteur de paume analyse l'image entière ;
- un second réseau donne les 21 points de chaque main, sur un recadrage tourné ;
- d'une image à l'autre, la main est suivie d'après ses points précédents.

Les modèles sont deux fichiers `.onnx` : un détecteur de paume (`palm*.onnx`) et un modèle de
main (`hand*.onnx`). Ce sont ceux de Keijiro Takahashi (paume de 128 pixels) ou ceux
d'opencv_zoo (192 pixels). Le format est reconnu d'après les formes des tenseurs.

```lexis
s = vision.suivre{source = "camera", modeles = "modeles"}
tantque vrai
  locale v = s:lire()                     && {n, t, l, h, fps, image, miroir, mains}
  si v = nul
    sortir
  finsi
  pour chaque m dans v.mains               && {cote, score, droite, points = {{x, y, z}…}}
    ? m.cote, m.points[9][1], m.points[9][2]   && bout de l'index, de 0 à 1
  suivant
fintantque
```

Un fil d'exécution natif lit la source, détecte les mains et dessine l'image annotée :
squelettes et calque `s:dessiner(…)`. Il l'écrit en BMP (`v.image`), à afficher avec
`ui.image`. Le programme lit les vues au fil de l'eau. Avec `miroir` (vrai pour la caméra),
la détection se fait sur l'image d'origine, puis l'image et les points sont retournés. `cote`
est le côté réel de la main.

| Appel | Rôle |
| --- | --- |
| `vision.suivre{source=, camera=0, fichier=, dossier=, modeles=, paume=, main=, onnxruntime=, mains=2, seuil=0.5, presence=0.8, miroir=, images=vrai, squelette=vrai, largeur=640, hauteur=480, largeur_image=640, fps=30, rapide=faux, boucle=faux, limite=0, duree=0, relance=10, fils=2} : objet` | Lance le fil sur une source : `camera`, `image` (un fichier) ou `dossier` (images lues par ordre de nom, à `fps` images par seconde, ou sans attendre avec `rapide`). `presence` : seuil de présence d'une main ; `relance` : détection des paumes au moins toutes les n images. Erreur si les modèles ou ONNX Runtime manquent. |
| `vision.detecteur{modeles=, paume=, main=, mains=2, seuil=0.5, presence=0.8, suivi=faux, onnxruntime=} : objet` | Détecteur synchrone, pour des images isolées. |
| `vision.onnxruntime([chemin : chaine]) : table` | Charge ONNX Runtime : `{ok, version, chemin, message}`. |
| `vision.cameras() : table` | Caméras : `{numero, nom, position}`. |
| `vision.erreurcamera() : chaine?` | Pourquoi la caméra est indisponible (SDL3), ou nul. |
| `vision.annoter(img, éléments, [mains]) : objet` | Copie annotée d'une image `dessin` : éléments du calque, puis squelettes des mains (`{points = …}`). |
| `vision.miroir(img) : objet` | Copie retournée horizontalement. |
| `vision.redimensionner(img, largeur : entier, [hauteur : entier]) : objet` | Copie redimensionnée (bilinéaire). |
| `vision.enregistrer(img, chemin : chaine)` | Enregistre en PNG, BMP ou PPM selon l'extension. |
| `s:lire([délai : decimal]) : table?` | Vue suivante, dans l'ordre ; nul à la fin de la source ou après le délai. |
| `s:suivante() : table?` | Vue la plus récente non lue (les autres sont abandonnées), sans attendre. |
| `s:attente() : entier` | Nombre de vues en attente. |
| `s:dessiner(éléments)` | Calque des images suivantes : `{genre = polyligne \| cercle \| rectangle \| texte \| polygone, points = {{x, y}…}` (0 à 1), `couleur = "#RRGGBB", epaisseur, rayon, plein, fermee, texte, taille, fond, opacite}`. Le texte peut être accentué. |
| `s:squelette(b)`, `s:pause(b)` | Squelettes dessinés ou non ; pause. |
| `s:capture(chemin : chaine)` | Enregistre la prochaine image annotée. |
| `s:infos() : table` | `{source, camera, l, h, images, perdues, fps, ms_paume, ms_main, raison, erreur, onnxruntime…}`. |
| `s:actif()`, `s:erreur()`, `s:arreter()` | État, message d'erreur, arrêt du fil. |
| `d:detecter(img) : table` | Mains d'une image `dessin` : `{cote, score, droite, points}`. |
| `d:paumes(img) : table` | Paumes du premier réseau : `{score, boite}` (pixels). |
| `d:oublier()`, `d:infos()` | Oublie les mains suivies ; modèles, formats, durées d'inférence. |

La bibliothèque Lexis+ `mains` s'appuie sur ce paquet pour son moteur natif : gestes,
mouvements, formes tracées et actions associées.

---

## 12. Écrire un paquet en Nim

```nim
# paquets/pkg_salut.nim
import ../lexis/api

proc ouvrirSalut(L: Interp): Value =
  let m = newLib()
  m.fn "bonjour", proc (L: Interp, a: seq[Value]): seq[Value] =
    ret strV("Bonjour " & L.checkStr(a, 1, "bonjour"))
  tableV(m)

registerPackage PackageDef(name: "salut", open: ouvrirSalut,
  description: "Exemple",
  docs: docs("salut", ["salut.bonjour(nom)", "Renvoie une salutation."]))
```

Ajoutez `pkg_salut` à `paquets/tous.nim` : `salut.bonjour("Ada")` fonctionne, et la
complétion, l'aide et la coloration de l'atelier le connaissent. Les noms sont
enregistrés en majuscules sans accents (`clé(nom)` : Lexis+ est insensible à la casse et
aux accents) ; `api.nim` fournit
la vérification des arguments (`checkStr`, `checkInt`, `optNum`, `checkTable`...),
les objets natifs (`wrap`, `checkUser`), les options en table (`optField`),
`record` pour renvoyer une fiche, `fail` pour signaler un échec (erreur
interceptable) et `L.blocking:` pour libérer l'interpréteur pendant une attente.

---

## 13. Mentions légales

**Lexis+** - *Développez naturellement vos applications métier*

© 2026 Jean‑Marc QUÉRÉ, sonaliwan.fr<br/>
SIRET : 13033319800013<br/>
<br/>
Distribué sous licence CC BY‑NC‑SA 4.0
<br/>
Les utilisations commerciales ne sont pas couvertes par cette licence.<br/>
Pour obtenir une autorisation d'utilisation commerciale,<br/>
contactez l'auteur.<br/>
<br/>
Contact : metalab (at) sonaliwan.fr<br/>
