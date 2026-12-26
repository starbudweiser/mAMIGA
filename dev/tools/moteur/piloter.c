/* Joue le rôle de l'appli : lance le moteur, envoie des événements, capture des images.
   Usage : piloter <moteur> <systeme> <sauvegardes> <préfixe images> "<scénario>" [arguments du moteur…]
   Scénario, séparé par des espaces : a<ms> attendre, i image, k<code> touche, K/L<code> touche enfoncée/relâchée, R redémarrer, b<n> bouton souris, B<n> bouton tenu, m<dx>,<dy>, j<bits> manette 1 port,
   s<chemin> sauver, c<chemin> charger, r<s> rembobiner, d<n> disque, v<n> vitesse, p pause/reprise */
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
