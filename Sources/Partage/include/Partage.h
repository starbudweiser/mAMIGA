/* Mémoire partagée entre mAMIGA et son moteur (un processus séparé par partie).
   L'appli crée le fichier, le moteur l'ouvre. Un seul écrivain par champ. */
#ifndef MAMIGA_PARTAGE_H
#define MAMIGA_PARTAGE_H
#include "Module.h"
#include <stdatomic.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>

#define PARTAGE_MAGIE 0x4D414D49u      /* « MAMI » */
#define PARTAGE_VERSION 4u
#define PARTAGE_LARGEUR_MAX 2560
#define PARTAGE_HAUTEUR_MAX 1600
#define PARTAGE_IMAGES 3
#define PARTAGE_SON 32768u             /* échantillons stéréo, puissance de 2 */
#define PARTAGE_TOUCHES 512
#define PARTAGE_CHEMIN 1024

enum { MOTEUR_DEMARRE = 0, MOTEUR_TOURNE = 1, MOTEUR_PAUSE = 2, MOTEUR_FINI = 3, MOTEUR_ERREUR = 4 };
enum { ORDRE_RIEN = 0, ORDRE_SAUVER = 1, ORDRE_CHARGER = 2, ORDRE_REMBOBINER = 3, ORDRE_DISQUE = 4, ORDRE_REDEMARRER = 5 };

typedef struct {
    uint32_t magie, version;
    /* moteur -> appli */
    _Atomic uint32_t etat;
    _Atomic uint32_t image_prete;      /* numéro croissant ; tampon = numéro % 3 */
    _Atomic uint32_t largeur[PARTAGE_IMAGES], hauteur[PARTAGE_IMAGES];
    _Atomic uint32_t frequence_mhz;    /* millièmes de Hz : 50000 en PAL */
    _Atomic uint32_t aspect_millieme;
    _Atomic uint32_t son_ecrit;        /* position absolue dans l'anneau */
    _Atomic uint32_t son_perdu;
    _Atomic uint32_t images_total;
    _Atomic uint32_t ordre_fait;       /* numéro du dernier ordre traité */
    _Atomic uint32_t ordre_ok;
    _Atomic uint32_t points_retour;    /* instantanés de rembobinage disponibles */
    _Atomic uint32_t nb_disques, disque;
    /* appli -> moteur */
    _Atomic uint32_t son_lu;
    _Atomic uint32_t pause, quitter, vitesse;  /* vitesse : 1, 2 ou 0 = maximale */
    _Atomic uint32_t ordre_numero, ordre_type;
    _Atomic int32_t  ordre_valeur;
    char ordre_chemin[PARTAGE_CHEMIN];
    _Atomic uint32_t manette[2];       /* bits RETRO_DEVICE_ID_JOYPAD_* */
    _Atomic int32_t  axe[2][2];
    _Atomic int32_t  souris_dx, souris_dy;
    _Atomic uint32_t souris_boutons;   /* 1 gauche, 2 droit, 4 milieu */
    _Atomic uint8_t  touche[PARTAGE_TOUCHES];  /* codes RETROK_* */
    int16_t son[PARTAGE_SON * 2];
    uint32_t image[PARTAGE_IMAGES][PARTAGE_LARGEUR_MAX * PARTAGE_HAUTEUR_MAX];
} Partage;

/* Accès atomiques pour Swift, qui ne lit pas les champs _Atomic. */
#define P_LIRE(nom) static inline uint32_t partage_##nom(Partage *p) { return atomic_load_explicit(&p->nom, memory_order_acquire); }
#define P_ECRIRE(nom) static inline void partage_poser_##nom(Partage *p, uint32_t v) { atomic_store_explicit(&p->nom, v, memory_order_release); }
P_LIRE(etat) P_LIRE(vitesse) P_LIRE(image_prete) P_LIRE(frequence_mhz) P_LIRE(aspect_millieme) P_LIRE(son_ecrit) P_LIRE(son_perdu) P_LIRE(images_total)
P_LIRE(ordre_fait) P_LIRE(ordre_ok) P_LIRE(points_retour) P_LIRE(nb_disques) P_LIRE(disque) P_LIRE(son_lu)
P_ECRIRE(son_lu) P_ECRIRE(pause) P_ECRIRE(quitter) P_ECRIRE(vitesse) P_ECRIRE(souris_boutons)
static inline size_t partage_taille(void) { return sizeof(Partage); }
static inline void partage_preparer(Partage *p) { p->magie = PARTAGE_MAGIE; p->version = PARTAGE_VERSION; atomic_store(&p->vitesse, 1); }
static inline uint32_t partage_largeur(Partage *p, uint32_t i) { return atomic_load(&p->largeur[i % PARTAGE_IMAGES]); }
static inline uint32_t partage_hauteur(Partage *p, uint32_t i) { return atomic_load(&p->hauteur[i % PARTAGE_IMAGES]); }
static inline const uint32_t *partage_image(Partage *p, uint32_t i) { return p->image[i % PARTAGE_IMAGES]; }
static inline int16_t *partage_son(Partage *p) { return p->son; }
static inline void partage_souris(Partage *p, int32_t dx, int32_t dy) { atomic_fetch_add(&p->souris_dx, dx); atomic_fetch_add(&p->souris_dy, dy); }
static inline void partage_touche(Partage *p, uint32_t code, bool enfoncee) { if (code < PARTAGE_TOUCHES) atomic_store(&p->touche[code], enfoncee ? 1 : 0); }
static inline void partage_relacher(Partage *p) { for (int i = 0; i < PARTAGE_TOUCHES; i++) atomic_store(&p->touche[i], 0); atomic_store(&p->manette[0], 0); atomic_store(&p->manette[1], 0); atomic_store(&p->souris_boutons, 0); }
static inline void partage_manette(Partage *p, uint32_t port, uint32_t bits) { if (port < 2) atomic_store(&p->manette[port], bits); }
static inline void partage_axes(Partage *p, uint32_t port, int32_t x, int32_t y) { if (port < 2) { atomic_store(&p->axe[port][0], x); atomic_store(&p->axe[port][1], y); } }
static inline uint32_t partage_ordre(Partage *p, uint32_t type, int32_t valeur, const char *chemin) {
    strlcpy(p->ordre_chemin, chemin ? chemin : "", PARTAGE_CHEMIN);
    atomic_store(&p->ordre_type, type); atomic_store(&p->ordre_valeur, valeur);
    return atomic_fetch_add_explicit(&p->ordre_numero, 1, memory_order_acq_rel) + 1;
}
/// Convertit une piste Ogg Vorbis en WAV de CD. Rend 0 en cas d'échec.
int partage_ogg_wav(const char *entree, const char *sortie);
#endif
