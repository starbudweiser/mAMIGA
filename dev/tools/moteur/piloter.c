/* Joue le rôle de l'appli : lance le moteur, envoie des événements, capture des images.
   Usage : piloter <moteur> <systeme> <sauvegardes> <préfixe images> "<scénario>" [arguments du moteur…]
   Scénario, séparé par des espaces : a<ms> attendre, i image, k<code> touche, K/L<code> touche enfoncée/relâchée, R redémarrer, b<n> bouton souris, B<n> bouton tenu, m<dx>,<dy>, j<bits> manette 1 port,
   s<chemin> sauver, c<chemin> charger, r<s> rembobiner, d<n> disque, v<n> vitesse, p pause/reprise,
   T<n> délai entre un mouvement de souris après un repos et l'image qui le montre, S<ms> trous d'affichage pendant un mouvement continu, H<ms> même mesure avec élans, arrêts et clics, G<ms> changements de cadre et rythme des images */
#include <fcntl.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>
#include <time.h>
#include "Partage.h"
static Partage *P; static int crete, n; static long total; static uint32_t lu;
static void son(void) { uint32_t e = atomic_load(&P->son_ecrit); for (; lu != e; lu++) { int a = P->son[2 * (lu & (PARTAGE_SON - 1))]; if (a < 0) a = -a; if (a > crete) crete = a; total++; } atomic_store(&P->son_lu, lu); }
static void dormir(int ms) { for (int i = 0; i < ms / 5; i++) { usleep(5000); son(); } }
static uint64_t now(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW); }
static void ordre(int t, int v, const char *c) { uint64_t d = now(); uint32_t k = partage_ordre(P, t, v, c); for (int i = 0; i < 1000 && atomic_load(&P->ordre_fait) != k; i++) { usleep(2000); son(); } printf("ordre %d : %s en %.0f ms\n", t, atomic_load(&P->ordre_fait) != k ? "SANS REPONSE" : atomic_load(&P->ordre_ok) ? "ok" : "REFUSE", (now() - d) / 1e6); }
/* Vrai quand une image au contenu différent de la dernière vue est prête. */
static bool nouvelle(void) {
    static uint32_t vu, *avant; static size_t taille; uint32_t i = atomic_load(&P->image_prete); if (i == vu) return false;
    vu = i; size_t t = (size_t)partage_largeur(P, i) * partage_hauteur(P, i) * 4; const uint32_t *z = partage_image(P, i);
    if (!avant) avant = calloc(PARTAGE_LARGEUR_MAX * PARTAGE_HAUTEUR_MAX, 4);
    bool d = t != taille || memcmp(avant, z, t); if (d) { memcpy(avant, z, t); taille = t; } return d;
}
static int cmp(const void *a, const void *b) { double x = *(const double *)a, y = *(const double *)b; return (x > y) - (x < y); }
static void bilan(const char *nom, double *d, int k) { double s = 0; qsort(d, k, sizeof *d, cmp); for (int i = 0; i < k; i++) s += d[i]; if (k) printf("%s : %d mesures, moyenne %.0f ms, mediane %.0f, 95 %% %.0f, maximum %.0f\n", nom, k, s / k, d[k / 2], d[k * 95 / 100], d[k - 1]); else printf("%s : AUCUNE IMAGE\n", nom); }
static void repos(int fois) {
    double *d = calloc(fois, sizeof *d); srand(7);
    for (int i = 0; i < fois; i++) { dormir(700 + rand() % 2800); nouvelle(); uint64_t t = now(); int s = i % 2 ? -1 : 1; partage_souris(P, 30 * s, 20 * s); while (!nouvelle() && now() - t < 5000000000ull) { usleep(1000); son(); } d[i] = (now() - t) / 1e6; }
    bilan("reprise apres repos", d, fois); free(d);
}
static void balayer(int ms) {
    double *d = calloc(ms, sizeof *d); int k = 0; uint64_t t0 = now(), t = t0, m = t0; int pas = 0; nouvelle();
    while (now() - t0 < ms * 1000000ull) { if (now() - m >= 8000000) { m += 8000000; int s = (pas++ / 60) % 2 ? -1 : 1; partage_souris(P, 4 * s, 2 * s); } if (nouvelle()) { uint64_t x = now(); if (k < ms) d[k++] = (x - t) / 1e6; if (x - t > 120000000ull) printf("  gel de %.0f ms a %.1f s\n", (x - t) / 1e6, (t - t0) / 1e9); t = x; } usleep(500); son(); }
    bilan("mouvement continu", d, k); free(d);
}
/* Changements de cadre et rythme réel des images pendant une démo ou un jeu. */
static void cadres(int ms) {
    uint64_t t0 = now(), t = t0; uint32_t vu = atomic_load(&P->image_prete), l = 0, h = 0; int chg = 0, k = 0; double *d = calloc(ms, sizeof *d);
    while (now() - t0 < ms * 1000000ull) { uint32_t i = atomic_load(&P->image_prete); if (i != vu) { uint64_t x = now(); if (k < ms) d[k++] = (x - t) / 1e6; t = x; vu = i;
        uint32_t a = partage_largeur(P, i), b = partage_hauteur(P, i); if (l && (a != l || b != h)) { chg++; printf("  cadre %ux%u -> %ux%u a %.1f s\n", l, h, a, b, (x - t0) / 1e9); } l = a; h = b; } usleep(500); son(); }
    bilan("images", d, k); printf("changements de cadre : %d\n", chg); free(d);
}
/* Main humaine : élans courts et rapides, arrêts, clics de temps en temps. Chaque élan revient d'où il part. */
static void main_humaine(int ms) {
    double *d = calloc(ms, sizeof *d), *g = calloc(ms, sizeof *g); int k = 0, j = 0; uint64_t t0 = now(); srand(11);
    while (now() - t0 < ms * 1000000ull) {
        dormir(30 + rand() % 1200); nouvelle(); int pas = 10 + rand() % 40, vx = rand() % 17 - 8, vy = rand() % 13 - 6; if (abs(vx) + abs(vy) < 3) vx = 5; bool vu = false; uint64_t t = now(), m = t;
        for (int i = 0; i < 2 * pas;) { if (now() - m >= 8000000) { m += 8000000; int s = i++ < pas ? 1 : -1; partage_souris(P, s * vx, s * vy); }
            if (nouvelle()) { uint64_t x = now(); double e = (x - t) / 1e6; if (vu) g[j++] = e; else d[k++] = e; vu = true; if (e > 150) printf("  gel de %.0f ms a %.1f s\n", e, (t - t0) / 1e9); t = x; } usleep(500); son(); }
        if (!vu) printf("  ELAN INVISIBLE de %d ms a %.1f s\n", 16 * pas, (t - t0) / 1e9);
        if (rand() % 5 == 0) { atomic_store(&P->souris_boutons, 1); dormir(60 + rand() % 60); atomic_store(&P->souris_boutons, 0); }
    }
    bilan("depart des elans", d, k); bilan("pendant les elans", g, j); free(d); free(g);
}
int main(int c, char **v) {
    char f[] = "/tmp/mamiga-essai-XXXXXX"; int fd = mkstemp(f); ftruncate(fd, sizeof(Partage)); P = mmap(0, sizeof(Partage), 3, MAP_SHARED, fd, 0); partage_preparer(P);
    char *a[128] = {v[1], f, v[2], v[3]}; int k = 4; for (int i = 6; i < c; i++) a[k++] = v[i];
    pid_t p; extern char **environ; if (posix_spawn(&p, v[1], 0, 0, a, environ)) return 1;
    uint64_t t0 = now(); bool pause = false;
    for (char *m = strtok(v[5], " "); m; m = strtok(0, " ")) {
        int st; if (waitpid(p, &st, WNOHANG) == p) { printf("MOTEUR ARRETE, statut %x\n", st); unlink(f); return 1; }
        int x = atoi(m + 1), y = strchr(m, ',') ? atoi(strchr(m, ',') + 1) : 0;
        switch (*m) {
        case 'a': dormir(x); break;
        case 'k': partage_touche(P, x, 1); dormir(120); partage_touche(P, x, 0); dormir(80); break;
        case 'K': partage_touche(P, x, 1); dormir(60); break;
        case 'L': partage_touche(P, x, 0); dormir(60); break;
        case 'R': ordre(ORDRE_REDEMARRER, 0, ""); break;
        case 'b': atomic_store(&P->souris_boutons, x); dormir(120); atomic_store(&P->souris_boutons, 0); dormir(80); break;
        case 'B': atomic_store(&P->souris_boutons, x); break;
        case 'm': partage_souris(P, x, y); break;
        case 'H': main_humaine(x); break;
        case 'G': cadres(x); break;
        case 'T': repos(x); break;
        case 'S': balayer(x); break;
        case 'j': partage_manette(P, 1, x); break;
        case 's': ordre(ORDRE_SAUVER, 0, m + 1); break;
        case 'c': ordre(ORDRE_CHARGER, 0, m + 1); break;
        case 'r': ordre(ORDRE_REMBOBINER, x, ""); break;
        case 'd': ordre(ORDRE_DISQUE, x, ""); break;
        case 'v': atomic_store(&P->vitesse, x); break;
        case 'p': pause = !pause; atomic_store(&P->pause, pause); break;
        case 'i': { uint32_t i = atomic_load(&P->image_prete), l = partage_largeur(P, i), h = partage_hauteur(P, i); char q[1200]; snprintf(q, sizeof q, "%s%d.ppm", v[4], n++); FILE *o = fopen(q, "wb"); fprintf(o, "P6 %u %u 255\n", l, h); const uint32_t *z = partage_image(P, i); for (uint32_t j = 0; j < l * h; j++) { fputc(z[j] >> 16, o); fputc(z[j] >> 8, o); fputc(z[j], o); } fclose(o); } break;
        }
    }
    double s = (now() - t0) / 1e9; printf("%.1f s, %u images (%.1f/s), %u.%03u Hz, son %ld ech. (%.0f/s) crete %d perdu %u, retour %u, disques %u\n", s, atomic_load(&P->images_total), atomic_load(&P->images_total) / s, atomic_load(&P->frequence_mhz) / 1000, atomic_load(&P->frequence_mhz) % 1000, total, total / s, crete, atomic_load(&P->son_perdu), atomic_load(&P->points_retour), atomic_load(&P->nb_disques));
    uint64_t q = now(); atomic_store(&P->quitter, 1); int st; for (int i = 0; i < 500 && waitpid(p, &st, WNOHANG) != p; i++) usleep(10000); printf("arret en %.0f ms, statut %x\n", (now() - q) / 1e6, st); unlink(f); }
