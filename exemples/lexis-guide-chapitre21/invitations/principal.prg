&& principal.prg : les invitations à typer, comme dans l'onglet Problèmes
locale source = "procedure STATS" + car(10) + ;
                "  locale n = 0" + car(10) + ;
                "  locale moyenne = 0.0" + car(10) + ;
                "  pour i = 1 a 10" + car(10) + ;
                "    n = n + i" + car(10) + ;
                "    moyenne = n / 10.0" + car(10) + ;
                "  suivant" + car(10) + ;
                "  ? n, moyenne" + car(10) + ;
                "retourner" + car(10)
pour chaque p dans lexis.verifier(source)
  ? p.ligne, p.genre + " :", p.message
suivant
? #lexis.verifier(source, {suggestions = faux}), "problème(s) sans les suggestions"
