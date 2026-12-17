# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - tous les paquets fournis
#
# Importer ce module enregistre les paquets (effet de bord à l'initialisation).
# Pour ajouter un paquet : écrire paquets/pkg_xxx.nim (voir lexis/api.nim) et
# l'ajouter ci-dessous ; il apparaît alors dans paquet(), la complétion et l'aide.

import ../lexis/fonctions
import pkg_es, pkg_systeme, pkg_donnees, pkg_reseau, pkg_sqlite, pkg_firebird, pkg_lucene, pkg_archive, pkg_mqtt, pkg_document, pkg_wdreka, pkg_usb, pkg_serie, pkg_trame, pkg_taches, pkg_interface, pkg_lexis, pkg_webview, pkg_rapport, pkg_test, pkg_profileur
import pkg_llm, pkg_gguf, pkg_dessin, pkg_audio, pkg_tenseur, pkg_entrainement, pkg_publication, pkg_vision

# fermeture de l'application : les calculs d'IA en cours sont interrompus
import ../wdgui/application, ../nimllm/model
onApplicationQuit(proc () {.nimcall, gcsafe.} = requestLlmStop())

export newFullInterp, LexisExit, openWindows, closeAllWindows, loopNeeded, uiState, UiState
