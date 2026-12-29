/* mamiga-moteur : fait tourner le cœur d'Amiberry sans fenêtre et parle à mAMIGA par mémoire partagée.
   Usage : mamiga-moteur <partage> <dossier système> <dossier sauvegardes> [option=valeur…] -- [arguments Amiberry…]
   Options particulières : contenu=<chemin> (liste .m3u, CD, titre WHDLoad…), modes=<LxH,…> (écrans des cartes graphiques), cadrage=1 (sans les bords vides).
   Le moteur s'arrête de lui-même si l'appli disparaît. */
#include <compression.h>
#include <errno.h>
#include <fcntl.h>
#include <mach/mach_time.h>
#include <pthread.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#include "Partage.h"
#include "libretro.h"
void preparer_modes(const char *liste);
void amiberry_libretro_set_extra_args(int argc, const char *const *argv);

static Partage *P;
static const char *dossier_systeme, *dossier_sauves, *contenu, *modes;
static struct { const char *cle, *valeur; } options[64];
static int nb_options, bavard;
static struct retro_disk_control_ext_callback disques;
static retro_keyboard_event_t clavier;
static uint8_t touches[PARTAGE_TOUCHES];
static int32_t dx, dy;
static bool rapide, cadrage;
static bool carte;        /* carte graphique : le cœur ne sait pas reprendre son affichage, donc aucun état ; et son image n'est jamais recadrée */
static float aspect_brut = 4.f / 3.f;     /* proportions de l'image entière, bords compris */

static void journal(enum retro_log_level n, const char *f, ...) {
    if (n < (bavard ? RETRO_LOG_INFO : RETRO_LOG_ERROR)) return;
    va_list a; va_start(a, f); vfprintf(stderr, f, a); va_end(a);
}
static uint64_t ns(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW); }

static void cadence(const struct retro_system_av_info *av) {
    atomic_store(&P->frequence_mhz, (uint32_t)(av->timing.fps * 1000 + .5));
    float r = av->geometry.aspect_ratio; aspect_brut = r > 0 ? r : 4.f / 3.f;
}
static bool environnement(unsigned c, void *d) {
    switch (c) {
    case RETRO_ENVIRONMENT_GET_LOG_INTERFACE: ((struct retro_log_callback *)d)->log = journal; return true;
    case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY: *(const char **)d = dossier_systeme; return true;
    case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY: *(const char **)d = dossier_sauves; return true;
    case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT: return *(enum retro_pixel_format *)d == RETRO_PIXEL_FORMAT_XRGB8888;
    case RETRO_ENVIRONMENT_SET_SUPPORT_NO_GAME: return true;
    case RETRO_ENVIRONMENT_SET_KEYBOARD_CALLBACK: clavier = ((struct retro_keyboard_callback *)d)->callback; return true;
    case RETRO_ENVIRONMENT_SET_DISK_CONTROL_EXT_INTERFACE: disques = *(struct retro_disk_control_ext_callback *)d; return true;
    case RETRO_ENVIRONMENT_GET_FASTFORWARDING: *(bool *)d = rapide; return true;
    case RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO: cadence(d); return true;
    case RETRO_ENVIRONMENT_SET_GEOMETRY: {
        float r = ((struct retro_game_geometry *)d)->aspect_ratio;
        if (r > 0) aspect_brut = r;
        return true; }
    case RETRO_ENVIRONMENT_GET_INPUT_BITMASKS: return true;
    case RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE: *(bool *)d = false; return true;
    case RETRO_ENVIRONMENT_GET_VARIABLE: {
        struct retro_variable *v = d; v->value = NULL;
        for (int i = 0; i < nb_options; i++) if (!strcmp(options[i].cle, v->key)) { v->value = options[i].valeur; return true; }
        return false; }
    default: return false;
    }
}
/* ---- Cadrage : retire les bords vides sans jamais couper l'image. Le cadre s'agrandit dès qu'un dessin en sort ;
   il ne rétrécit qu'une fois, après 15 s sans rien dehors. Le recadrage du cœur, lui, suivait chaque scène d'une démo. ---- */
enum { GAUCHE = 72, DROITE = 716, HAUT = 32, BASSE = 1, HAUTE = 2, PLEINE = 3 };
static int cadre_h, cadre_l, vu_h, vu_l, suite, calme; static bool retreci;
static void cadre_neuf(void) { cadre_h = BASSE; cadre_l = 0; suite = calme = vu_h = vu_l = 0; retreci = false; }
static bool occupe(const uint8_t *d, size_t pas, unsigned x0, unsigned x1, unsigned y0, unsigned y1) {
    unsigned n = 0, t = 0;
    for (unsigned y = y0; y < y1; y += 2) { const uint32_t *q = (const uint32_t *)(d + y * pas); uint32_t bord = q[3] & 0xffffff; for (unsigned x = x0; x < x1; x += 3) { t++; n += (q[x] & 0xffffff) != bord; } }
    return n * 100 > t;
}
static void cadrer(const uint8_t *d, unsigned l, unsigned h, size_t pas, unsigned *x, unsigned *y, unsigned *cl, unsigned *ch) {
    *x = *y = 0; *cl = l; *ch = h;
    if (!cadrage || carte || l < 740 || l > 768 || h < 470 || h > 590) return;
    unsigned haut = h > 540 ? HAUT : 44, b1 = haut + 404, b2 = h > 540 ? haut + 516 : b1;
    int vl = occupe(d, pas, 6, GAUCHE, 4, h - 4) || occupe(d, pas, DROITE, l - 4, 4, h - 4);
    int vh = occupe(d, pas, GAUCHE, DROITE, 4, haut) || (b2 + 6 < h && occupe(d, pas, GAUCHE, DROITE, b2, h - 4)) ? PLEINE : b2 > b1 && occupe(d, pas, GAUCHE, DROITE, b1, b2) ? HAUTE : BASSE;
    if (vl > cadre_l || vh > cadre_h) { if (++suite >= 3) { if (vl > cadre_l) cadre_l = vl; if (vh > cadre_h) cadre_h = vh; suite = 0; } } else suite = 0;
    if (vl > vu_l) vu_l = vl; if (vh > vu_h) vu_h = vh;
    if ((vl < cadre_l || vh < cadre_h) && vl == vu_l && vh == vu_h && !(vl == cadre_l && vh == cadre_h)) calme++; else if (vl == cadre_l && vh == cadre_h) calme = vu_l = vu_h = 0;
    if (calme > 750 && !retreci && occupe(d, pas, GAUCHE, DROITE, haut, b1)) { cadre_l = vu_l; cadre_h = vu_h; retreci = true; calme = 0; }
    if (!cadre_l) { *x = GAUCHE; *cl = DROITE - GAUCHE; }
    if (cadre_h != PLEINE) { *y = haut; *ch = (cadre_h == BASSE ? b1 : b2) - haut; }
}
static void video(const void *donnees, unsigned l, unsigned h, size_t pas) {
    atomic_fetch_add(&P->images_total, 1);
    if (!donnees || !l || !h) return;
    if (l > PARTAGE_LARGEUR_MAX) l = PARTAGE_LARGEUR_MAX;
    if (h > PARTAGE_HAUTEUR_MAX) h = PARTAGE_HAUTEUR_MAX;
    unsigned cx, cy, cl, ch; cadrer(donnees, l, h, pas, &cx, &cy, &cl, &ch);
    float aspect = aspect_brut * (float)cl / (float)l * (float)h / (float)ch;
    donnees = (const char *)donnees + cy * pas + cx * 4; l = cl; h = ch;
    atomic_store(&P->aspect_millieme, (uint32_t)(aspect * 1000 + .5f));
    uint32_t n = atomic_load_explicit(&P->image_prete, memory_order_relaxed) + 1, i = n % PARTAGE_IMAGES;
    for (unsigned y = 0; y < h; y++) memcpy(P->image[i] + (size_t)y * l, (const char *)donnees + y * pas, (size_t)l * 4);
    atomic_store(&P->largeur[i], l); atomic_store(&P->hauteur[i], h);
    atomic_store_explicit(&P->image_prete, n, memory_order_release);
}
static size_t son_lot(const int16_t *d, size_t n) {
    uint32_t e = atomic_load_explicit(&P->son_ecrit, memory_order_relaxed), l = atomic_load_explicit(&P->son_lu, memory_order_acquire);
    uint32_t libre = PARTAGE_SON - (e - l);
    size_t m = n < libre ? n : libre;
    for (size_t i = 0; i < m; i++) { uint32_t k = (e + (uint32_t)i) & (PARTAGE_SON - 1); P->son[2 * k] = d[2 * i]; P->son[2 * k + 1] = d[2 * i + 1]; }
    if (m < n) atomic_fetch_add(&P->son_perdu, (uint32_t)(n - m));
    atomic_store_explicit(&P->son_ecrit, e + (uint32_t)m, memory_order_release);
    return n;
}
static void son_un(int16_t g, int16_t d) { int16_t s[2] = {g, d}; son_lot(s, 1); }
static void lire_entrees(void) {
    dx = atomic_exchange(&P->souris_dx, 0); dy = atomic_exchange(&P->souris_dy, 0);
    if (clavier) for (unsigned k = 0; k < PARTAGE_TOUCHES; k++) {
        uint8_t v = atomic_load_explicit(&P->touche[k], memory_order_relaxed);
        if (v != touches[k]) { touches[k] = v; clavier(v, k, 0, 0); }
    }
}
static int16_t entree(unsigned port, unsigned app, unsigned index, unsigned id) {
    if (port > 1) return 0;
    switch (app & RETRO_DEVICE_MASK) {
    case RETRO_DEVICE_JOYPAD: {
        uint32_t b = atomic_load_explicit(&P->manette[port], memory_order_relaxed);
        return id == RETRO_DEVICE_ID_JOYPAD_MASK ? (int16_t)b : id < 16 ? (b >> id) & 1 : 0; }
    case RETRO_DEVICE_ANALOG:
        return index == RETRO_DEVICE_INDEX_ANALOG_LEFT && id < 2 ? (int16_t)atomic_load(&P->axe[port][id]) : 0;
    case RETRO_DEVICE_MOUSE: {
        if (port) return 0;
        uint32_t b = atomic_load_explicit(&P->souris_boutons, memory_order_relaxed);
        switch (id) {
        case RETRO_DEVICE_ID_MOUSE_X: return (int16_t)dx;
        case RETRO_DEVICE_ID_MOUSE_Y: return (int16_t)dy;
        case RETRO_DEVICE_ID_MOUSE_LEFT: return b & 1;
        case RETRO_DEVICE_ID_MOUSE_RIGHT: return (b >> 1) & 1;
        case RETRO_DEVICE_ID_MOUSE_MIDDLE: return (b >> 2) & 1;
        } return 0; }
    case RETRO_DEVICE_KEYBOARD: return id < PARTAGE_TOUCHES ? touches[id] : 0;
    }
    return 0;
}

/* ---- États : en-tête, puis données compressées en LZ4 ---- */
typedef struct { char marque[8]; uint64_t taille, compresse; } Entete;
bool volumes_montes(void);
static bool volumes_prets;                       /* remis à faux à chaque redémarrage */
static bool etat_possible(void) { return !carte && (volumes_prets || (volumes_prets = volumes_montes())); }
static bool ecrire_etat(const char *chemin) {
    if (!etat_possible()) return false;
    size_t t = retro_serialize_size(); uint8_t *b = calloc(1, t), *z = malloc(t + 65536); bool ok = false;
    if (b && z && retro_serialize(b, t)) {
        size_t c = compression_encode_buffer(z, t + 65536, b, t, NULL, COMPRESSION_LZ4);
        char tmp[PARTAGE_CHEMIN + 8]; snprintf(tmp, sizeof tmp, "%s.part", chemin);
        FILE *f = c ? fopen(tmp, "wb") : NULL;
        if (f) {
            Entete e = {{0}, t, c}; memcpy(e.marque, "MAMETAT1", 8);
            ok = fwrite(&e, sizeof e, 1, f) == 1 && fwrite(z, 1, c, f) == c;
            ok = !fclose(f) && ok && !rename(tmp, chemin);
        }
    }
    free(b); free(z); return ok;
}
static bool lire_etat(const char *chemin) {
    FILE *f = fopen(chemin, "rb"); if (!f) return false;
    Entete e; bool ok = false; struct stat s;
    if (!fstat(fileno(f), &s) && fread(&e, sizeof e, 1, f) == 1 && !memcmp(e.marque, "MAMETAT1", 8)
        && e.taille && e.taille <= (1ull << 31) && e.compresse == (uint64_t)s.st_size - sizeof e) {
        uint8_t *z = malloc(e.compresse), *b = malloc(e.taille);
        if (z && b && fread(z, 1, e.compresse, f) == e.compresse
            && compression_decode_buffer(b, e.taille, z, e.compresse, NULL, COMPRESSION_LZ4) == e.taille) ok = retro_unserialize(b, e.taille);
        free(z); free(b);
    }
    fclose(f); return ok;
}

/* ---- Rembobinage : un instantané toutes les 2 s, compressé sur un autre fil ---- */
#define POINTS 45
#define BUDGET (192u << 20)
typedef struct { uint8_t *z; size_t c, t; uint32_t image; } Point;
static Point points[POINTS];
static int premier, nb_points;
static size_t octets;
static pthread_mutex_t verrou = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t reveil = PTHREAD_COND_INITIALIZER;
static struct { uint8_t *b; size_t capacite, t; uint32_t image; bool pret; } brut;
static void oublier_ancien(void) { Point *p = &points[premier]; octets -= p->c; free(p->z); p->z = NULL; premier = (premier + 1) % POINTS; nb_points--; }
static void *compresseur(void *x) {
    pthread_setname_np("rembobinage"); pthread_set_qos_class_self_np(QOS_CLASS_UTILITY, 0);
    uint8_t *z = NULL; size_t cap = 0;
    pthread_mutex_lock(&verrou);
    for (;;) {
        while (!brut.pret) pthread_cond_wait(&reveil, &verrou);
        size_t t = brut.t; uint32_t im = brut.image;
        pthread_mutex_unlock(&verrou);          /* brut reste à nous tant que pret est vrai */
        if (cap < t + 65536) { free(z); cap = t + 65536; z = malloc(cap); if (!z) cap = 0; }
        size_t c = z ? compression_encode_buffer(z, cap, brut.b, t, NULL, COMPRESSION_LZ4) : 0;
        uint8_t *juste = c ? malloc(c) : NULL; if (juste) memcpy(juste, z, c);
        pthread_mutex_lock(&verrou);
        if (juste) {
            while (nb_points && (nb_points == POINTS || octets + c > BUDGET)) oublier_ancien();
            points[(premier + nb_points) % POINTS] = (Point){juste, c, t, im}; nb_points++; octets += c;
        }
        brut.pret = false; atomic_store(&P->points_retour, (uint32_t)nb_points);
    }
    return x;
}
static void instantane(uint32_t image) {
    pthread_mutex_lock(&verrou); bool occupe = brut.pret; pthread_mutex_unlock(&verrou);
    if (occupe || !etat_possible()) return;
    size_t t = retro_serialize_size();
    if (brut.capacite < t) { free(brut.b); brut.b = calloc(1, t); brut.capacite = brut.b ? t : 0; if (!brut.b) return; }
    if (!retro_serialize(brut.b, t)) return;
    pthread_mutex_lock(&verrou); brut.t = t; brut.image = image; brut.pret = true; pthread_cond_signal(&reveil); pthread_mutex_unlock(&verrou);
}
static bool reculer(uint32_t avant_image, uint32_t *image) {
    bool ok = false;
    pthread_mutex_lock(&verrou);
    while (brut.pret) { pthread_mutex_unlock(&verrou); usleep(1000); pthread_mutex_lock(&verrou); }
    while (nb_points > 1 && points[(premier + nb_points - 1) % POINTS].image > avant_image) {
        Point *p = &points[(premier + nb_points - 1) % POINTS]; octets -= p->c; free(p->z); p->z = NULL; nb_points--;
    }
    if (nb_points) {
        Point *p = &points[(premier + nb_points - 1) % POINTS]; uint8_t *b = malloc(p->t);
        if (b && compression_decode_buffer(b, p->t, p->z, p->c, NULL, COMPRESSION_LZ4) == p->t) ok = retro_unserialize(b, p->t);
        *image = p->image; free(b);
    }
    atomic_store(&P->points_retour, (uint32_t)nb_points);
    pthread_mutex_unlock(&verrou);
    return ok;
}

static uint32_t image_logique;
static void ordres(void) {
    uint32_t n = atomic_load_explicit(&P->ordre_numero, memory_order_acquire);
    if (n == atomic_load(&P->ordre_fait)) return;
    char chemin[PARTAGE_CHEMIN]; strlcpy(chemin, P->ordre_chemin, sizeof chemin);
    int32_t v = atomic_load(&P->ordre_valeur); bool ok = false;
    switch (atomic_load(&P->ordre_type)) {
    case ORDRE_SAUVER: ok = ecrire_etat(chemin); break;
    case ORDRE_CHARGER: ok = lire_etat(chemin); break;
    case ORDRE_REMBOBINER: {
        uint32_t recul = (uint32_t)(v > 0 ? v : 10) * 50, but = image_logique > recul ? image_logique - recul : 0;
        ok = reculer(but, &image_logique);
        break; }
    case ORDRE_DISQUE:
        if (disques.set_image_index && disques.get_num_images && v >= 0 && (unsigned)v < disques.get_num_images()) {
            disques.set_eject_state(true); ok = disques.set_image_index((unsigned)v); disques.set_eject_state(false);
            if (ok) atomic_store(&P->disque, (uint32_t)v);
        } break;
    case ORDRE_REDEMARRER: volumes_prets = false; cadre_neuf(); retro_reset(); ok = true; break;
    }
    atomic_store(&P->ordre_ok, ok); atomic_store_explicit(&P->ordre_fait, n, memory_order_release);
}
static void fin(uint32_t e) { if (P) atomic_store(&P->etat, e); }

int main(int c, char **v) {
    // Relevé d'emblée : l'appli peut s'arrêter pendant le chargement, et le moteur tournerait alors sans fin.
    pid_t parent = getppid(); if (parent <= 1) return 5;
    if (c < 4) { fprintf(stderr, "usage : mamiga-moteur <partage> <systeme> <sauvegardes> [cle=valeur...] -- [arguments]\n"); return 2; }
    bavard = getenv("MAMIGA_BAVARD") != NULL;
    int fd = open(v[1], O_RDWR | O_NOFOLLOW); struct stat s;
    if (fd < 0 || fstat(fd, &s) || s.st_uid != getuid() || (size_t)s.st_size < sizeof(Partage)) { fprintf(stderr, "partage illisible\n"); return 3; }
    P = mmap(NULL, sizeof(Partage), PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0); close(fd);
    if (P == MAP_FAILED || P->magie != PARTAGE_MAGIE || P->version != PARTAGE_VERSION) { fprintf(stderr, "partage incompatible\n"); return 3; }
    dossier_systeme = v[2]; dossier_sauves = v[3];
    int i = 4;
    for (; i < c && strcmp(v[i], "--"); i++) {
        char *e = strchr(v[i], '='); if (!e) continue; *e = 0;
        if (!strcmp(v[i], "contenu")) contenu = e + 1;
        else if (!strcmp(v[i], "modes")) modes = e + 1;
        else if (!strcmp(v[i], "cadrage")) cadrage = e[1] == '1';
        else if (nb_options < 64) { options[nb_options].cle = v[i]; options[nb_options++].valeur = e + 1; }
    }
    if (i < c) i++;
    for (int k = i; k < c; k++) carte |= strstr(v[k], "gfxcard_size=") != NULL;
    cadre_neuf(); signal(SIGPIPE, SIG_IGN);
    pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
    amiberry_libretro_set_extra_args(c - i, (const char *const *)v + i);
    retro_set_environment(environnement); retro_set_video_refresh(video); retro_set_audio_sample(son_un); retro_set_audio_sample_batch(son_lot);
    retro_set_input_poll(lire_entrees); retro_set_input_state(entree);
    preparer_modes(modes);
    retro_init();
    struct retro_game_info jeu = {contenu, NULL, 0, NULL};
    if (!retro_load_game(contenu ? &jeu : NULL)) { fin(MOTEUR_ERREUR); return 4; }
    struct retro_system_av_info av; retro_get_system_av_info(&av); cadence(&av);
    if (disques.get_num_images) atomic_store(&P->nb_disques, disques.get_num_images());
    pthread_t fil; bool retour = !getenv("MAMIGA_SANS_RETOUR") && !pthread_create(&fil, NULL, compresseur, NULL);
    uint64_t suivante = ns(), dernier_point = 0;
    fin(MOTEUR_TOURNE);
    while (!atomic_load_explicit(&P->quitter, memory_order_acquire) && getppid() == parent) {
        ordres();
        if (atomic_load(&P->pause)) { fin(MOTEUR_PAUSE); usleep(8000); suivante = ns(); continue; }
        fin(MOTEUR_TOURNE);
        uint32_t vit = atomic_load(&P->vitesse); rapide = vit != 1;
        retro_run(); image_logique++;
        uint64_t t = ns();
        if (vit > 1) {      /* le cœur ne se cadence plus : on tient nous-mêmes le multiple demandé */
            uint32_t f = atomic_load(&P->frequence_mhz); suivante += 1000000000000ull / ((uint64_t)(f ? f : 50000) * vit);
            if (suivante > t) { struct timespec a = {0, (long)(suivante - t)}; if (a.tv_nsec < 100000000) nanosleep(&a, NULL); } else if (t - suivante > 200000000) suivante = t;
        } else suivante = t;
        if (retour && image_logique > 100 && t - dernier_point > 2000000000ull) { dernier_point = t; instantane(image_logique); }
    }
    retro_unload_game(); retro_deinit(); fin(MOTEUR_FINI);
    _exit(0);   /* les fils du cœur n'ont plus rien à écrire */
}
