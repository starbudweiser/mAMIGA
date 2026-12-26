/* Lecteur de modules ProTracker 4 à 8 voies. Aucune confiance dans le fichier : tout est borné. */
#ifndef MAMIGA_MODULE_H
#define MAMIGA_MODULE_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
typedef struct Module Module;
Module *module_ouvrir(const uint8_t *d, size_t n, int frequence);
void module_fermer(Module *m);
const char *module_titre(const Module *m);
int module_voies(const Module *m);
int module_position(const Module *m), module_longueur(const Module *m);
void module_aller(Module *m, int position);
/* Remplit n échantillons stéréo ; rend false quand le morceau est revenu à son début. */
bool module_jouer(Module *m, float *g, float *d, int n);
#endif
