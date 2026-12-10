/* geometrie.h - bibliothèque générée par wdlexis+ (application Lexis+).

   Les procédures et fonctions du projet s'appellent par leur nom ; arguments et
   résultat sont échangés en JSON (tableau d'arguments, résultat JSON).

     wdlexis_initialiser();                       facultatif : exécute l'en-tête du
                                                  fichier principal (0 = succès)
     char *r = wdlexis_appeler("CARRE", "[12]");  r = "144" (NULL en cas d'erreur)
     wdlexis_liberer(r);
     wdlexis_derniere_erreur();                   message de la dernière erreur
     wdlexis_terminer();                          libère l'interpréteur
*/
#ifndef GEOMETRIE_H
#define GEOMETRIE_H

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
#  define WDLEXIS_IMPORT __declspec(dllimport)
#else
#  define WDLEXIS_IMPORT
#endif

WDLEXIS_IMPORT int wdlexis_initialiser(void);
WDLEXIS_IMPORT char *wdlexis_appeler(const char *procedure, const char *arguments_json);
WDLEXIS_IMPORT void wdlexis_liberer(char *resultat);
WDLEXIS_IMPORT const char *wdlexis_derniere_erreur(void);
WDLEXIS_IMPORT void wdlexis_terminer(void);
WDLEXIS_IMPORT const char *wdlexis_version(void);

#ifdef __cplusplus
}
#endif

#endif
