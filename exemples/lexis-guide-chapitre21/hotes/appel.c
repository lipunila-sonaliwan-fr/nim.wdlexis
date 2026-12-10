/* appel.c : utiliser la bibliothèque Lexis+ « geometrie » depuis C.
   cc appel.c -I. -L. -lgeometrie -Wl,-rpath,'$ORIGIN' -o appel */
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
