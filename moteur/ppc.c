/* mamiga-ppc : fait tourner QEMU PowerPC sans fenêtre et le présente à mAMIGA comme un moteur ordinaire.
   Usage : mamiga-ppc <partage> <dossier des micrologiciels> <dossier de travail> [ecran=<largeur>x<hauteur>] -- [arguments de QEMU…]
   L'image, le clavier et la souris passent par VNC, les commandes par QMP, sur deux prises locales d'un dossier privé.
   QEMU joue le son lui-même. Le programme s'arrête avec l'appli, et QEMU avec lui. */
#include <errno.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <poll.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/event.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include "Partage.h"
extern char **environ;

static Partage *P;
static int vnc = -1, qmp = -1;
static pid_t qemu;
static char rep[128], prise_vnc[160], prise_qmp[160];
static uint32_t *ecran, larg, haut;
static bool relatif = true;            /* souris : déplacements tant que QEMU n'annonce pas de tablette */
static int px, py;

static void etat(uint32_t e) { atomic_store_explicit(&P->etat, e, memory_order_release); }
static void menage(void) { if (*prise_vnc) unlink(prise_vnc); if (*prise_qmp) unlink(prise_qmp); if (*rep) rmdir(rep); }
static void finir(int code, uint32_t e) {
    if (qemu > 0) {
        int s, i; for (i = 0; i < 150 && waitpid(qemu, &s, WNOHANG) == 0; i++) { if (i == 0) kill(qemu, SIGTERM); usleep(10000); }
        if (i == 150) { kill(qemu, SIGKILL); waitpid(qemu, &s, 0); }
    }
    menage(); etat(e); _exit(code);
}
/* Si ce programme est tué net, QEMU resterait seul : un processus gardien l'arrête alors. */
static void garder(void) {
    pid_t moi = getpid(); if (fork() != 0) return;
    for (int f = 0; f < 64; f++) close(f);
    int k = kqueue(); struct kevent e[2]; EV_SET(&e[0], moi, EVFILT_PROC, EV_ADD, NOTE_EXIT, 0, NULL); EV_SET(&e[1], qemu, EVFILT_PROC, EV_ADD, NOTE_EXIT, 0, NULL);
    if (kevent(k, &e[1], 1, NULL, 0, NULL) < 0) _exit(0);
    if (kevent(k, &e[0], 1, NULL, 0, NULL) == 0) { struct kevent r; if (kevent(k, NULL, 0, &r, 1, NULL) == 1 && r.ident == (uintptr_t)qemu) _exit(0); }
    kill(qemu, SIGKILL); _exit(0);
}
static volatile sig_atomic_t arret; static void demande(int s) { (void)s; arret = 1; }
static void perdu(const char *quoi) { fprintf(stderr, "mamiga-ppc : %s\n", quoi); finir(5, MOTEUR_ERREUR); }

static bool lire(int f, void *b, size_t n) {
    for (char *p = b; n;) {
        ssize_t r = read(f, p, n);
        if (r > 0) { p += r; n -= (size_t)r; } else if (r == 0 || (errno != EINTR && errno != EAGAIN)) return false;
        else { struct pollfd q = {f, POLLIN, 0}; if (poll(&q, 1, 8000) <= 0) return false; }
    }
    return true;
}
static bool dire(int f, const void *b, size_t n) {
    for (const char *p = b; n;) {
        ssize_t r = write(f, p, n);
        if (r > 0) { p += r; n -= (size_t)r; } else if (errno != EINTR && errno != EAGAIN) return false;
        else { struct pollfd q = {f, POLLOUT, 0}; if (poll(&q, 1, 8000) <= 0) return false; }
    }
    return true;
}
static uint16_t g16(const uint8_t *b) { return (uint16_t)(b[0] << 8 | b[1]); }
static uint32_t g32(const uint8_t *b) { return (uint32_t)b[0] << 24 | (uint32_t)b[1] << 16 | (uint32_t)b[2] << 8 | b[3]; }
static void p16(uint8_t *b, unsigned v) { b[0] = (uint8_t)(v >> 8); b[1] = (uint8_t)v; }
static void p32(uint8_t *b, uint32_t v) { p16(b, v >> 16); p16(b + 2, v & 0xffff); }

static int joindre(const char *chemin) {
    struct sockaddr_un a = {.sun_family = AF_UNIX}; strlcpy(a.sun_path, chemin, sizeof a.sun_path);
    for (int i = 0; i < 1000; i++) {
        int s, f = socket(AF_UNIX, SOCK_STREAM, 0);
        if (f >= 0 && !connect(f, (struct sockaddr *)&a, sizeof a)) { int u = 1; setsockopt(f, SOL_SOCKET, SO_NOSIGPIPE, &u, sizeof u); fcntl(f, F_SETFD, FD_CLOEXEC); return f; }
        if (f >= 0) close(f);
        if (waitpid(qemu, &s, WNOHANG) == qemu) { qemu = 0; return -1; }
        usleep(10000);
    }
    return -1;
}
static void ordre_qmp(const char *c) { char b[96]; int n = snprintf(b, sizeof b, "{\"execute\":\"%s\"}\n", c); if (!dire(qmp, b, (size_t)n)) perdu("QMP coupé"); }
static void vider_qmp(void) { char b[4096]; while (read(qmp, b, sizeof b) > 0) {} }

static void taille(uint32_t l, uint32_t h) {
    if (!l || !h || l > 8192 || h > 8192) perdu("taille d'écran refusée");
    uint32_t *n = calloc((size_t)l * h, 4); if (!n) perdu("mémoire");
    free(ecran); ecran = n; larg = l; haut = h;
    atomic_store(&P->aspect_millieme, (uint32_t)(l * 1000ull / h));
}
static void montrer(void) {
    uint32_t l = larg < PARTAGE_LARGEUR_MAX ? larg : PARTAGE_LARGEUR_MAX, h = haut < PARTAGE_HAUTEUR_MAX ? haut : PARTAGE_HAUTEUR_MAX;
    uint32_t n = atomic_load_explicit(&P->image_prete, memory_order_relaxed) + 1, i = n % PARTAGE_IMAGES;
    for (uint32_t y = 0; y < h; y++) memcpy(P->image[i] + (size_t)y * l, ecran + (size_t)y * larg, (size_t)l * 4);
    atomic_store(&P->largeur[i], l); atomic_store(&P->hauteur[i], h);
    atomic_store_explicit(&P->image_prete, n, memory_order_release);
    atomic_fetch_add(&P->images_total, 1);
}
static void demander(bool reste) {
    uint8_t b[10] = {3, reste}; p16(b + 6, larg); p16(b + 8, haut);
    if (!dire(vnc, b, sizeof b)) perdu("VNC coupé");
}
static void ouvrir_vnc(void) {
    uint8_t b[256]; uint32_t n;
    if (!lire(vnc, b, 12) || memcmp(b, "RFB ", 4) || !dire(vnc, "RFB 003.008\n", 12) || !lire(vnc, b, 1) || !b[0] || !lire(vnc, b + 1, b[0])) perdu("VNC refusé");
    uint8_t un = 1; if (!dire(vnc, &un, 1) || !lire(vnc, b, 4) || g32(b) || !dire(vnc, &un, 1) || !lire(vnc, b, 24)) perdu("VNC refusé");
    taille(g16(b), g16(b + 2)); n = g32(b + 20);
    while (n) { uint32_t k = n < sizeof b ? n : sizeof b; if (!lire(vnc, b, k)) perdu("VNC coupé"); n -= k; }
    /* 32 bits, petit-boutiste, 0x00RRVVBB : le format de la mémoire partagée */
    const uint8_t format[20] = {0, 0, 0, 0, 32, 24, 0, 1, 0, 255, 0, 255, 0, 255, 16, 8, 0};
    const int32_t codages[] = {0, -223, -257, -258}; uint8_t c[4 + sizeof codages] = {2};
    p16(c + 2, sizeof codages / 4); for (size_t i = 0; i < sizeof codages / 4; i++) p32(c + 4 + 4 * i, (uint32_t)codages[i]);
    if (!dire(vnc, format, 20) || !dire(vnc, c, sizeof c)) perdu("VNC coupé");
    demander(false);
}
/* Un message du serveur ; vrai si l'image a changé. */
static void recevoir(void) {
    uint8_t b[16]; if (!lire(vnc, b, 1)) perdu("QEMU s'est arrêté");
    if (b[0] == 2) return;                                        /* sonnerie */
    if (b[0] == 3) { if (!lire(vnc, b, 7)) perdu("VNC coupé"); uint32_t n = g32(b + 3); char x[256]; while (n) { uint32_t k = n < sizeof x ? n : sizeof x; if (!lire(vnc, x, k)) perdu("VNC coupé"); n -= k; } return; }
    if (b[0] == 1) { if (!lire(vnc, b, 5)) perdu("VNC coupé"); uint32_t n = 6u * g16(b + 3); char x[256]; while (n) { uint32_t k = n < sizeof x ? n : sizeof x; if (!lire(vnc, x, k)) perdu("VNC coupé"); n -= k; } return; }
    if (b[0] != 0 || !lire(vnc, b, 3)) perdu("message VNC inconnu");
    unsigned nb = g16(b + 1); bool change = false, entier = false;
    while (nb--) {
        if (!lire(vnc, b, 12)) perdu("VNC coupé");
        uint32_t x = g16(b), y = g16(b + 2), l = g16(b + 4), h = g16(b + 6); int32_t c = (int32_t)g32(b + 8);
        if (c == -223) { taille(l, h); entier = true; }
        else if (c == -257) relatif = !x;
        else if (c == -258) continue;
        else if (c == 0) {
            if (x + l > larg || y + h > haut) perdu("rectangle hors de l'écran");
            for (uint32_t k = 0; k < h; k++) if (!lire(vnc, ecran + (size_t)(y + k) * larg + x, (size_t)l * 4)) perdu("VNC coupé");
            change |= l && h;
        } else perdu("codage VNC inconnu");
    }
    if (change) montrer();
    demander(!entier);
}

/* ---- Entrées ---- */
static uint8_t scancode(unsigned k) {        /* codes RETROK vers codes AT ; 0x80 marque le préfixe E0 */
    static const uint8_t lettres[26] = {0x1e, 0x30, 0x2e, 0x20, 0x12, 0x21, 0x22, 0x23, 0x17, 0x24, 0x25, 0x26, 0x32, 0x31, 0x18, 0x19, 0x10, 0x13, 0x1f, 0x14, 0x16, 0x2f, 0x11, 0x2d, 0x15, 0x2c};
    static const uint8_t pave[17] = {0x52, 0x4f, 0x50, 0x51, 0x4b, 0x4c, 0x4d, 0x47, 0x48, 0x49, 0x53, 0xb5, 0x37, 0x4a, 0x4e, 0x9c, 0x59};
    if (k >= 'a' && k <= 'z') return lettres[k - 'a'];
    if (k >= '1' && k <= '9') return (uint8_t)(k - '1' + 2);
    if (k >= 256 && k <= 272) return pave[k - 256];
    if (k >= 282 && k <= 291) return (uint8_t)(k - 282 + 0x3b);
    switch (k) {
    case 8: return 0x0e; case 9: return 0x0f; case 13: return 0x1c; case 27: return 0x01; case 32: return 0x39; case '0': return 0x0b;
    case 39: return 0x28; case 44: return 0x33; case 45: return 0x0c; case 46: return 0x34; case 47: return 0x35; case 59: return 0x27; case 61: return 0x0d;
    case 91: return 0x1a; case 92: return 0x2b; case 93: return 0x1b; case 96: return 0x29; case 60: case 323: return 0x56; case 127: return 0xd3;
    case 273: return 0xc8; case 274: return 0xd0; case 275: return 0xcd; case 276: return 0xcb; case 277: case 315: return 0xd2;
    case 278: return 0xc7; case 279: return 0xcf; case 280: return 0xc9; case 281: return 0xd1; case 292: return 0x57; case 293: return 0x58;
    case 301: return 0x3a; case 303: return 0x36; case 304: return 0x2a; case 305: return 0x9d; case 306: return 0x1d; case 307: return 0xb8; case 308: return 0x38;
    case 310: case 311: return 0xdb; case 309: case 312: return 0xdc;      /* touches Amiga gauche et droite */
    default: return 0;
    }
}
static void entrees(void) {
    static uint8_t avant[PARTAGE_TOUCHES]; static uint32_t boutons;
    for (unsigned k = 1; k < PARTAGE_TOUCHES; k++) {
        uint8_t v = atomic_load_explicit(&P->touche[k], memory_order_relaxed), s; if (v == avant[k]) continue;
        avant[k] = v; if (!(s = scancode(k))) continue;
        uint8_t b[12] = {255, 0, 0, v ? 1 : 0}; p32(b + 4, k < 128 ? k : 0xffffff); p32(b + 8, s); if (!dire(vnc, b, sizeof b)) perdu("VNC coupé");
    }
    int dx = atomic_exchange(&P->souris_dx, 0), dy = atomic_exchange(&P->souris_dy, 0);
    uint32_t m = atomic_load_explicit(&P->souris_boutons, memory_order_relaxed), n = (m & 1) | (m & 4) >> 1 | (m & 2) << 1;
    if (!dx && !dy && n == boutons) return;
    boutons = n; uint8_t b[6] = {5, (uint8_t)n};
    if (relatif) { if (dx > 500) dx = 500; if (dx < -500) dx = -500; if (dy > 500) dy = 500; if (dy < -500) dy = -500; p16(b + 2, (unsigned)(0x7fff + dx)); p16(b + 4, (unsigned)(0x7fff + dy)); }
    else { px += dx; py += dy; if (px < 0) px = 0; if (py < 0) py = 0; if (px >= (int)larg) px = (int)larg - 1; if (py >= (int)haut) py = (int)haut - 1; p16(b + 2, (unsigned)px); p16(b + 4, (unsigned)py); }
    if (!dire(vnc, b, sizeof b)) perdu("VNC coupé");
}
static void ordres(void) {
    static uint32_t fait; uint32_t n = atomic_load_explicit(&P->ordre_numero, memory_order_acquire); if (n == fait) return;
    fait = n; bool ok = atomic_load(&P->ordre_type) == ORDRE_REDEMARRER; if (ok) ordre_qmp("system_reset");
    atomic_store(&P->ordre_ok, ok); atomic_store_explicit(&P->ordre_fait, n, memory_order_release);
}

int main(int c, char **v) {
    pid_t parent = getppid(); if (parent <= 1) return 5;
    if (c < 5) { fprintf(stderr, "usage : mamiga-ppc <partage> <micrologiciels> <travail> [options] -- [arguments]\n"); return 2; }
    int fd = open(v[1], O_RDWR | O_NOFOLLOW | O_CLOEXEC); struct stat s;
    if (fd < 0 || fstat(fd, &s) || s.st_uid != getuid() || (size_t)s.st_size < sizeof(Partage)) { fprintf(stderr, "partage illisible\n"); return 3; }
    P = mmap(NULL, sizeof(Partage), PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0); close(fd);
    if (P == MAP_FAILED || P->magie != PARTAGE_MAGIE || P->version != PARTAGE_VERSION) { fprintf(stderr, "partage incompatible\n"); return 3; }
    signal(SIGPIPE, SIG_IGN);
    const char *t = getenv("TMPDIR"); snprintf(rep, sizeof rep, "%s/mppcXXXXXX", t && strlen(t) < 80 ? t : "/tmp");
    if (!mkdtemp(rep)) { fprintf(stderr, "dossier provisoire impossible\n"); return 3; }
    snprintf(prise_vnc, sizeof prise_vnc, "%s/v", rep); snprintf(prise_qmp, sizeof prise_qmp, "%s/q", rep);
    char ici[1024], prog[1200], av[200], aq[220]; uint32_t n = sizeof ici; if (_NSGetExecutablePath(ici, &n)) return 3;
    *strrchr(ici, '/') = 0; snprintf(prog, sizeof prog, "%s/mamiga-qemu", ici);
    snprintf(av, sizeof av, "unix:%s,share=ignore", prise_vnc); snprintf(aq, sizeof aq, "unix:%s,server=on,wait=off", prise_qmp);
    char *a[c + 16]; int k = 0, i = 4; while (i < c && strcmp(v[i], "--")) { if (!strncmp(v[i], "ecran=", 6)) setenv("MAMIGA_ECRAN", v[i] + 6, 1); i++; }
    a[k++] = prog; a[k++] = "-L"; a[k++] = v[2]; a[k++] = "-nographic"; a[k++] = "-vnc"; a[k++] = av; a[k++] = "-qmp"; a[k++] = aq; a[k++] = "-monitor"; a[k++] = "none";
    for (i++; i < c; i++) a[k++] = v[i];
    a[k] = NULL;
    if (posix_spawn(&qemu, prog, NULL, NULL, a, environ)) { menage(); etat(MOTEUR_ERREUR); fprintf(stderr, "QEMU introuvable\n"); return 4; }
    garder(); signal(SIGTERM, demande); signal(SIGINT, demande);
    if ((qmp = joindre(prise_qmp)) < 0 || (vnc = joindre(prise_vnc)) < 0) perdu("QEMU ne répond pas");
    fcntl(qmp, F_SETFL, O_NONBLOCK); ordre_qmp("qmp_capabilities"); ouvrir_vnc(); menage(); *prise_vnc = *prise_qmp = *rep = 0;
    atomic_store(&P->frequence_mhz, 60000);
    bool pause = false; etat(MOTEUR_TOURNE);
    while (!arret && !atomic_load_explicit(&P->quitter, memory_order_acquire) && getppid() == parent) {
        struct pollfd q = {vnc, POLLIN, 0}; if (poll(&q, 1, 8) > 0) recevoir();
        bool p = atomic_load(&P->pause); if (p != pause) { pause = p; ordre_qmp(p ? "stop" : "cont"); etat(p ? MOTEUR_PAUSE : MOTEUR_TOURNE); }
        entrees(); ordres(); vider_qmp();
        int st; if (waitpid(qemu, &st, WNOHANG) == qemu) { qemu = 0; finir(WIFEXITED(st) && !WEXITSTATUS(st) ? 0 : 5, MOTEUR_FINI); }
    }
    ordre_qmp("quit"); for (int j = 0; j < 100; j++) { int st; if (waitpid(qemu, &st, WNOHANG) == qemu) { qemu = 0; break; } usleep(10000); }
    finir(0, MOTEUR_FINI);
}
