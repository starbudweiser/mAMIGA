/* Amiberry omet d'un état les volumes que l'Amiga n'a pas encore montés ; reprendre un tel état fait tomber le moteur.
   Un volume ouvert (chemins enregistrables) mais pas encore monté (save_filesys rend NULL) interdit donc la sauvegarde. */
#include <cstddef>
#include <cstdlib>
unsigned char *save_filesys_paths(int, size_t *);
unsigned char *save_filesys(int, size_t *);
extern "C" bool volumes_montes(void) {
    for (int i = 0; i < 30; i++) {
        size_t n = 0; unsigned char *chemins = save_filesys_paths(i, &n); if (!chemins) continue; free(chemins);
        unsigned char *etat = save_filesys(i, &n); if (!etat) return false; free(etat);
    }
    return true;
}
