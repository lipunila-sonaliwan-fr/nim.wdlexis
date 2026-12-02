# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - lancer des commandes sans fenêtre d'invite de commandes (Windows)
#
# Sous Windows, un programme console (zig, git, cmd, powershell…) lancé depuis une
# application graphique (wdlexis+, une application Lexis+ à fenêtres) ouvre sa propre
# fenêtre d'invite de commandes, qui apparaît le temps de la commande. L'option
# poDaemon (CREATE_NO_WINDOW) l'évite ; la sortie, lue par des tubes, reste disponible.
# Sur macOS et Linux, rien ne change.

import std/osproc

const SansFenetre*: set[ProcessOption] = (when defined(windows): {poDaemon} else: {})
  # À ajouter aux options de startProcess / execCmdEx quand la sortie est lue par
  # des tubes (cas de execCmdEx et de startProcess sans poParentStreams).

when defined(windows):
  proc getConsoleWindow(): pointer {.importc: "GetConsoleWindow", stdcall, dynlib: "kernel32".}

proc aUneConsole*(): bool =
  ## Vrai si le processus a une console visible (wdlexisrt lancé depuis un terminal) :
  ## une commande peut alors y écrire directement. Toujours vrai hors Windows.
  when defined(windows): getConsoleWindow() != nil
  else: true
