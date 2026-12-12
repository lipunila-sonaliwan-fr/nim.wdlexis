# Polices livrées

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

## Ajouter des polices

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

## Ligatures et crénage

- **À l'écran** : SDL3_ttf (avec HarfBuzz) applique les ligatures standard et le crénage
  des polices qui en comportent.
- **Dans le PDF** : les ligatures standard (`liga` : fi, fl, ffi…) sont appliquées ; le
  texte copié depuis le PDF reste intact (« officiel »). Les ligatures contextuelles
  (`calt`) et facultatives (`dlig`) ne le sont pas, ni le crénage : la largeur de chaque
  ligne ou mot est ajustée sur celle de l'écran.
- Parmi les polices livrées, Lora (fi, fl) et Go Noto ont des ligatures latines ;
  Poppins n'a ni ligatures latines ni crénage.

## Ajouts recommandés (facultatifs, libres)

| Fichiers | Famille | Licence | Intérêt |
| --- | --- | --- | --- |
| Poppins-LightItalic.ttf, Poppins-MediumItalic.ttf | Poppins Light, Poppins Medium | SIL OFL 1.1 | vrais italiques des graisses Light et Medium (sinon Poppins Italic, plus épais) |
| Carlito-Regular.ttf, Carlito-Italic.ttf, Carlito-Bold.ttf, Carlito-BoldItalic.ttf | Carlito, tyPoland (Łukasz Dziedzic) | SIL OFL 1.1 | mêmes chasses que Calibri : mise en page des documents Word conservée ; ligatures, crénage, hinting |
| FiraSans-Regular.ttf, -Italic, -Bold, -BoldItalic, -Light, -LightItalic, -Medium | Fira Sans, Mozilla / Carrois | SIL OFL 1.1 | sans empattements très lisible à l'écran, graisses Light et Medium ; ligatures, crénage |
| SourceSerif4-Regular.ttf, -It, -Bold, -BoldIt (TTF statiques de la version 4.005) | Source Serif 4, Adobe | SIL OFL 1.1 | serif de texte robuste aux petites tailles (non essayée dans Popcorn) |

Équivalents de mêmes chasses reconnus par Popcorn lorsqu'ils sont présents : Calibri →
Carlito, Cambria → Caladea, Times New Roman → Liberation Serif ou Tinos, Arial et
Helvetica → Liberation Sans ou Arimo, Courier New → Liberation Mono ou Cousine.
