# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - orthographe accentuée des mots-clés et des noms des paquets
#
# Lexis+ ne distingue ni la casse ni les accents (« procedure » et « procédure »,
# « systeme » et « système » sont le même mot) ; l'orthographe correcte, avec ses
# accents, est celle que montrent l'aide, la complétion, le formateur (option
# accents = accentuer) et le blueprint. Cette table donne, pour chaque nom écrit sans
# accents, sa forme accentuée ; « a » (« pour i = 1 à 10 ») est traité à part, car
# c'est aussi un nom de variable courant.

import std/[tables, strutils]
from std/unicode import nil

const FormesAccentuees = [
    ("_emettre", "_émettre"),
    ("_evaluer", "_évaluer"),
    ("ajouterdonnee", "ajouterdonnée"),
    ("ajouterpersonnalise", "ajouterpersonnalisé"),
    ("ajoutertache", "ajoutertâche"),
    ("aleatoire", "aléatoire"),
    ("annee", "année"),
    ("apercu", "aperçu"),
    ("apres", "après"),
    ("arret", "arrêt"),
    ("arreter", "arrêter"),
    ("arrets", "arrêts"),
    ("arriere", "arrière"),
    ("arriereplan", "arrièreplan"),
    ("basculerpointarret", "basculerpointarrêt"),
    ("bibliotheque", "bibliothèque"),
    ("bibliotheques", "bibliothèques"),
    ("boite", "boîte"),
    ("boitesvg", "boîtesvg"),
    ("booleen", "booléen"),
    ("booleens", "booléens"),
    ("capacite", "capacité"),
    ("caracteres", "caractères"),
    ("carre", "carré"),
    ("cas_indentes", "cas_indentés"),
    ("categorie", "catégorie"),
    ("ceder", "céder"),
    ("chaine", "chaîne"),
    ("chaines", "chaînes"),
    ("chaineslongues", "chaîneslongues"),
    ("changees", "changées"),
    ("cle", "clé"),
    ("cles", "clés"),
    ("completer", "compléter"),
    ("concatener", "concaténer"),
    ("controle", "contrôle"),
    ("coupees", "coupées"),
    ("creation", "création"),
    ("creer", "créer"),
    ("creerdossier", "créerdossier"),
    ("crete", "crête"),
    ("debloquer", "débloquer"),
    ("debogage", "débogage"),
    ("deboguer", "déboguer"),
    ("debut", "début"),
    ("decalage", "décalage"),
    ("decaler", "décaler"),
    ("dechiffrer", "déchiffrer"),
    ("decimal", "décimal"),
    ("decimales", "décimales"),
    ("decisions", "décisions"),
    ("declaration", "déclaration"),
    ("decoder", "décoder"),
    ("deconnecte", "déconnecté"),
    ("deconnecter", "déconnecter"),
    ("decouper", "découper"),
    ("decrire", "décrire"),
    ("decrochage", "décrochage"),
    ("decroissance", "décroissance"),
    ("decroissant", "décroissant"),
    ("defaut", "défaut"),
    ("defilement", "défilement"),
    ("defilera", "défilera"),
    ("definirlangage", "définirlangage"),
    ("definition", "définition"),
    ("definitions", "définitions"),
    ("degrouper", "dégrouper"),
    ("delai", "délai"),
    ("delai_ms", "délai_ms"),
    ("delier", "délier"),
    ("demarrer", "démarrer"),
    ("densite", "densité"),
    ("deplace", "déplace"),
    ("deplacement", "déplacement"),
    ("deplacer", "déplacer"),
    ("deplier", "déplier"),
    ("deploiement", "déploiement"),
    ("deposer", "déposer"),
    ("derniere", "dernière"),
    ("desabonner", "désabonner"),
    ("desactivation", "désactivation"),
    ("deselectionner", "désélectionner"),
    ("designation", "désignation"),
    ("desindenter", "désindenter"),
    ("detacher", "détacher"),
    ("detail", "détail"),
    ("detruire", "détruire"),
    ("difference", "différence"),
    ("different", "différent"),
    ("distribues", "distribués"),
    ("donnees", "données"),
    ("duree", "durée"),
    ("duree_ms", "durée_ms"),
    ("ecart", "écart"),
    ("echantillon", "échantillon"),
    ("echantillonnage", "échantillonnage"),
    ("echantillonneur", "échantillonneur"),
    ("echantillons", "échantillons"),
    ("echappement", "échappement"),
    ("echauffement", "échauffement"),
    ("echec", "échec"),
    ("echecs", "échecs"),
    ("echelle", "échelle"),
    ("ecouter", "écouter"),
    ("ecran", "écran"),
    ("ecraser", "écraser"),
    ("ecretage", "écrêtage"),
    ("ecreter", "écrêter"),
    ("ecrire", "écrire"),
    ("ecrirebrut", "écrirebrut"),
    ("ecrirelignes", "écrirelignes"),
    ("ecrireoctets", "écrireoctets"),
    ("editertexte", "éditertexte"),
    ("editeur", "éditeur"),
    ("edition", "édition"),
    ("effacerpointsarret", "effacerpointsarrêt"),
    ("egal", "égal"),
    ("element", "élément"),
    ("elements", "éléments"),
    ("emettre", "émettre"),
    ("enexecution", "enexécution"),
    ("enleve", "enlève"),
    ("entete", "entête"),
    ("entetes", "entêtes"),
    ("entites", "entités"),
    ("entrainement", "entraînement"),
    ("entrainer", "entraîner"),
    ("entree", "entrée"),
    ("entropiecroisee", "entropiecroisée"),
    ("envoyes", "envoyés"),
    ("epaisseur", "épaisseur"),
    ("espace_apres_virgule", "espace_après_virgule"),
    ("espaces_operateurs", "espaces_opérateurs"),
    ("estdeplie", "estdéplié"),
    ("estspecial", "estspécial"),
    ("etablissement", "établissement"),
    ("etape", "étape"),
    ("etapes", "étapes"),
    ("etat", "état"),
    ("etatfenetre", "étatfenêtre"),
    ("etats", "états"),
    ("etiquette", "étiquette"),
    ("etirer", "étirer"),
    ("evaluation", "évaluation"),
    ("evaluer", "évaluer"),
    ("evenement", "événement"),
    ("evenements", "événements"),
    ("executer", "exécuter"),
    ("execution", "exécution"),
    ("fenetre", "fenêtre"),
    ("fenetres", "fenêtres"),
    ("fermee", "fermée"),
    ("finprocedure", "finprocédure"),
    ("fixerlibellebouton", "fixerlibellébouton"),
    ("fixermetatable", "fixermétatable"),
    ("fixerpropriete", "fixerpropriété"),
    ("fixertheme", "fixerthème"),
    ("fleche", "flèche"),
    ("flechedebut", "flèchedébut"),
    ("flechefin", "flèchefin"),
    ("fondentete", "fondentête"),
    ("francais", "français"),
    ("frequence", "fréquence"),
    ("frequencemin", "fréquencemin"),
    ("frequencenote", "fréquencenote"),
    ("generation", "génération"),
    ("generer", "générer"),
    ("grise", "grisé"),
    ("hierarchie", "hiérarchie"),
    ("hote", "hôte"),
    ("icone", "icône"),
    ("identite", "identité"),
    ("indente", "indenté"),
    ("indenterapres", "indenteraprès"),
    ("inserer", "insérer"),
    ("insererligne", "insérerligne"),
    ("instantane", "instantané"),
    ("iterations", "itérations"),
    ("joindredonnees", "joindredonnées"),
    ("jourannee", "jourannée"),
    ("jusqua", "jusqu'à"),
    ("largeurlibelles", "largeurlibellés"),
    ("lecturevalidee", "lecturevalidée"),
    ("legendes", "légendes"),
    ("leger", "léger"),
    ("libelle", "libellé"),
    ("libellecategorie", "libellécatégorie"),
    ("libelleserie", "libellésérie"),
    ("liberer", "libérer"),
    ("ligne_de_depart", "ligne_de_départ"),
    ("ligne_vide_avant_procedure", "ligne_vide_avant_procédure"),
    ("ligneentiere", "ligneentière"),
    ("lignexecution", "lignexécution"),
    ("lineaire", "linéaire"),
    ("luminosite", "luminosité"),
    ("magnetisme", "magnétisme"),
    ("maximisee", "maximisée"),
    ("mdpaleatoire", "mdpaléatoire"),
    ("mediane16", "médiane16"),
    ("melodie", "mélodie"),
    ("memoire", "mémoire"),
    ("memoriser", "mémoriser"),
    ("methode", "méthode"),
    ("metriques", "métriques"),
    ("minimisee", "minimisée"),
    ("modele", "modèle"),
    ("modele_entrainable", "modèle_entraînable"),
    ("modeles", "modèles"),
    ("mosaique", "mosaïque"),
    ("motscles", "motsclés"),
    ("nbelements", "nbéléments"),
    ("nombreparametres", "nombreparamètres"),
    ("nombreselection", "nombresélection"),
    ("nomhote", "nomhôte"),
    ("numero", "numéro"),
    ("numeros", "numéros"),
    ("numeroter", "numéroter"),
    ("obtenirmetatable", "obtenirmétatable"),
    ("occupee", "occupée"),
    ("octetsecrits", "octetsécrits"),
    ("opacite", "opacité"),
    ("operateur", "opérateur"),
    ("operation", "opération"),
    ("paletteetat", "paletteétat"),
    ("parametre", "paramètre"),
    ("parametres", "paramètres"),
    ("pasapas", "pasàpas"),
    ("peripheriques", "périphériques"),
    ("perplexite", "perplexité"),
    ("personnalise", "personnalisé"),
    ("phonemes", "phonèmes"),
    ("pleinecran", "pleinécran"),
    ("pointille", "pointillé"),
    ("pointilles", "pointillés"),
    ("pointsarret", "pointsarrêt"),
    ("portee", "portée"),
    ("precedent", "précédent"),
    ("predecouper", "prédécouper"),
    ("prefixe", "préfixe"),
    ("premiere", "première"),
    ("premiereligne", "premièreligne"),
    ("presence", "présence"),
    ("pret", "prêt"),
    ("prete", "prête"),
    ("problemes", "problèmes"),
    ("procedure", "procédure"),
    ("proprietaire", "propriétaire"),
    ("proprietes", "propriétés"),
    ("proteger", "protéger"),
    ("qualite", "qualité"),
    ("quantifiermodele", "quantifiermodèle"),
    ("quantite", "quantité"),
    ("rafraichir", "rafraîchir"),
    ("rangee", "rangée"),
    ("reclamer", "réclamer"),
    ("recu", "reçu"),
    ("recus", "reçus"),
    ("redemarrages", "redémarrages"),
    ("reduire", "réduire"),
    ("reduite", "réduite"),
    ("reel", "réel"),
    ("reference", "référence"),
    ("references", "références"),
    ("regenerer", "régénérer"),
    ("reglages", "réglages"),
    ("reinitialiser", "réinitialiser"),
    ("repartirh", "répartirh"),
    ("repartirv", "répartirv"),
    ("reperes", "repères"),
    ("repeter", "répéter"),
    ("repetition", "répétition"),
    ("repliquer", "répliquer"),
    ("reponse", "réponse"),
    ("requete", "requête"),
    ("requetes", "requêtes"),
    ("reseau", "réseau"),
    ("reservoir", "réservoir"),
    ("resolution", "résolution"),
    ("resoudre", "résoudre"),
    ("restauree", "restaurée"),
    ("resultat", "résultat"),
    ("resultats", "résultats"),
    ("retablir", "rétablir"),
    ("retropropager", "rétropropager"),
    ("reussis", "réussis"),
    ("role", "rôle"),
    ("sansreflexion", "sansréflexion"),
    ("schema", "schéma"),
    ("selection", "sélection"),
    ("selectionner", "sélectionner"),
    ("separateur", "séparateur"),
    ("separer", "séparer"),
    ("sequence", "séquence"),
    ("serialisable", "sérialisable"),
    ("serie", "série"),
    ("sigmoide", "sigmoïde"),
    ("similarite", "similarité"),
    ("societe", "société"),
    ("souligne", "souligné"),
    ("souschaine", "souschaîne"),
    ("special", "spécial"),
    ("speciaux", "spéciaux"),
    ("supprimerentree", "supprimerentrée"),
    ("surdeplacement", "surdéplacement"),
    ("surdeploiement", "surdéploiement"),
    ("surdesactivation", "surdésactivation"),
    ("surentree", "surentrée"),
    ("suretat", "surétat"),
    ("surevenement", "surévénement"),
    ("surpret", "surprêt"),
    ("surselection", "sursélection"),
    ("systeme", "système"),
    ("tache", "tâche"),
    ("taches", "tâches"),
    ("telecharger", "télécharger"),
    ("temperature", "température"),
    ("terminee", "terminée"),
    ("tetes", "têtes"),
    ("tetes_kv", "têtes_kv"),
    ("theme", "thème"),
    ("tokensgeneres", "tokensgénérés"),
    ("toutselectionner", "toutsélectionner"),
    ("tres", "très"),
    ("verifier", "vérifier"),
    ("verifiergradient", "vérifiergradient"),
    ("verifiermdp", "vérifiermdp"),
    ("verrouille", "verrouillé"),
    ("versecran", "versécran"),
    ("versscene", "versscène"),
    ("zeros", "zéros")]

let accentues = block:
  var t = initTable[string, string]()
  for (a, b) in FormesAccentuees: t[a] = b
  t

proc formeAccentuee*(mot: string): string =
  ## Forme accentuée d'un mot-clé ou d'un nom (« procedure » → « procédure »,
  ## « SYSTEME » → « SYSTÈME », « Creer » → « Créer ») ; le mot tel quel s'il n'est pas
  ## dans la table ou s'il a déjà des accents.
  for ch in mot:
    if ord(ch) >= 0x80: return mot
  let k = mot.toLowerAscii
  if k notin accentues: return mot
  let f = accentues[k]
  if mot == k: return f
  if mot == mot.toUpperAscii and mot.len > 1: return unicode.toUpper(f)
  if mot[0] in {'A'..'Z'} and mot[1 .. ^1] == k[1 .. ^1]: return unicode.capitalize(f)
  mot     # casse mélangée (« ajouterLigne ») : laissée telle quelle

proc aUneFormeAccentuee*(mot: string): bool = mot.toLowerAscii in accentues

proc accentuerCode*(src: string): string =
  ## Accentue les mots-clés et noms connus d'un code Lexis+ simple (code produit par
  ## l'atelier : concepteur de formulaires, gestionnaires d'événements) : chaînes,
  ## commentaires et chaînes longues [[ ]] laissés tels quels ; « a » non traité.
  var i = 0
  let n = src.len
  var lineStart = true
  while i < n:
    let c = src[i]
    if c == '\n':
      result.add c
      inc i
      lineStart = true
      continue
    if c in {' ', '\t'}:
      result.add c
      inc i
      continue
    if (c == '&' and i + 1 < n and src[i + 1] == '&') or (c == '/' and i + 1 < n and src[i + 1] == '/') or
       (c == '*' and lineStart):
      let e = src.find('\n', i)
      let j = if e < 0: n else: e
      result.add src[i ..< j]
      i = j
      continue
    lineStart = false
    if c == '[' and i + 1 < n and src[i + 1] == '[':
      let e = src.find("]]", i + 2)
      let j = if e < 0: n else: e + 2
      result.add src[i ..< j]
      i = j
      continue
    if c in {'"', '\''}:
      var j = i + 1
      while j < n and src[j] != c and src[j] != '\n':
        if src[j] == '\\': inc j
        inc j
      j = min(n, j + 1)
      result.add src[i ..< j]
      i = j
      continue
    if c in {'a'..'z', 'A'..'Z', '_'} or ord(c) >= 128:
      var j = i
      while j < n and (src[j] in {'a'..'z', 'A'..'Z', '_', '0'..'9'} or ord(src[j]) >= 128): inc j
      result.add formeAccentuee(src[i ..< j])
      i = j
      continue
    result.add c
    inc i
