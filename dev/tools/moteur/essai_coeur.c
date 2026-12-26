/* Charge le cœur Amiberry sans fenêtre, fait tourner N images, mesure image et son.
   Usage : essai_coeur <coeur.dylib> <dossier systeme> <dossier sauvegardes> <images> <sortie.ppm> [contenu] */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <dlfcn.h>
#include <time.h>
#include "libretro.h"
static const char *sysdir, *savedir; static char kick[1024];
static unsigned fmt, W, H, nvideo; static size_t naudio; static int peak; static unsigned char *last; static size_t lastpitch;
static void logcb(enum retro_log_level l, const char *f, ...) { va_list a; va_start(a, f); if (l >= RETRO_LOG_WARN || getenv("BAVARD")) vfprintf(stderr, f, a); va_end(a); }
static bool env(unsigned c, void *d) {
  switch (c) {
    case RETRO_ENVIRONMENT_GET_LOG_INTERFACE: ((struct retro_log_callback *)d)->log = logcb; return true;
    case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY: *(const char **)d = sysdir; return true;
    case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY: *(const char **)d = savedir; return true;
    case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT: fmt = *(unsigned *)d; return true;
    case RETRO_ENVIRONMENT_SET_SUPPORT_NO_GAME: return true;
    case RETRO_ENVIRONMENT_GET_VARIABLE: {
      struct retro_variable *v = d;
      if (!strcmp(v->key, "amiberry_model")) { v->value = "A1200"; return true; }
      if (!strcmp(v->key, "amiberry_kickstart")) { v->value = getenv("KICK") ? kick : "auto"; return true; }
      if (!strcmp(v->key, "amiberry_audio_rate")) { v->value = "48000"; return true; }
      v->value = NULL; return false; }
    default: return false; } }
static void video(const void *p, unsigned w, unsigned h, size_t pitch) { nvideo++; if (!p) return; W = w; H = h; lastpitch = pitch; last = realloc(last, pitch * h); memcpy(last, p, pitch * h); }
static void acc(int16_t v) { int a = v < 0 ? -v : v; if (a > peak) peak = a; }
static void a1(int16_t l, int16_t r) { naudio++; acc(l); acc(r); }
static size_t ab(const int16_t *d, size_t n) { naudio += n; for (size_t i = 0; i < 2 * n; i++) acc(d[i]); return n; }
static void poll(void) {}
static int16_t st(unsigned a, unsigned b, unsigned c, unsigned d) { return 0; }
#define S(n) __typeof__(n) *p_##n = dlsym(h, #n)
int main(int c, char **v) {
  if (c < 6) return 2;
  void *h = dlopen(v[1], RTLD_NOW); if (!h) { puts(dlerror()); return 1; }
  sysdir = v[2]; savedir = v[3]; snprintf(kick, sizeof kick, "%s/aros-rom.bin", sysdir); int n = atoi(v[4]);
  S(retro_set_environment); S(retro_set_video_refresh); S(retro_set_audio_sample); S(retro_set_audio_sample_batch); S(retro_set_input_poll); S(retro_set_input_state);
  S(retro_init); S(retro_load_game); S(retro_run); S(retro_get_system_av_info); S(retro_serialize_size); S(retro_unload_game); S(retro_deinit);
  void (*extra)(int, const char *const *) = dlsym(h, "amiberry_libretro_set_extra_args");
  char ext[1100]; snprintf(ext, sizeof ext, "kickstart_ext_rom_file=%s/aros-ext.bin", sysdir);
  const char *args[] = {"-s", ext}; if (extra) extra(2, args); else puts("set_extra_args : absent");
  p_retro_set_environment(env); p_retro_set_video_refresh(video); p_retro_set_audio_sample(a1); p_retro_set_audio_sample_batch(ab); p_retro_set_input_poll(poll); p_retro_set_input_state(st);
  p_retro_init(); struct retro_game_info gi = { v[6 < c ? 6 : 0], NULL, 0, NULL }; if (!p_retro_load_game(c > 6 ? &gi : NULL)) { puts("chargement refusé"); return 1; }
  struct retro_system_av_info av; p_retro_get_system_av_info(&av);
  struct timespec a, b; clock_gettime(CLOCK_MONOTONIC, &a); double worst = 0;
  for (int i = 0; i < n; i++) { struct timespec x, y; clock_gettime(CLOCK_MONOTONIC, &x); p_retro_run(); clock_gettime(CLOCK_MONOTONIC, &y); double ms = (y.tv_sec - x.tv_sec) * 1e3 + (y.tv_nsec - x.tv_nsec) / 1e6; if (i > 50 && ms > worst) worst = ms; }
  clock_gettime(CLOCK_MONOTONIC, &b); double s = (b.tv_sec - a.tv_sec) + (b.tv_nsec - a.tv_nsec) / 1e9;
  printf("annoncé %.2f Hz, son %.0f Hz | %d appels en %.2f s (%.0f images/s, pire %.1f ms) | vidéo %u images %ux%u format %u | son %zu échantillons, crête %d | état %zu o\n", av.timing.fps, av.timing.sample_rate, n, s, n / s, worst, nvideo, W, H, fmt, naudio, peak, p_retro_serialize_size());
  FILE *f = fopen(v[5], "wb"); if (f && last) { fprintf(f, "P6 %u %u 255\n", W, H); for (unsigned y = 0; y < H; y++) for (unsigned x = 0; x < W; x++) { unsigned char o[3]; if (fmt == 1) { unsigned q = ((unsigned *)(last + y * lastpitch))[x]; o[0] = q >> 16; o[1] = q >> 8; o[2] = q; } else { unsigned q = ((unsigned short *)(last + y * lastpitch))[x]; o[0] = (q >> 11) << 3; o[1] = ((q >> 5) & 63) << 2; o[2] = (q & 31) << 3; } fwrite(o, 1, 3, f); } fclose(f); }
  p_retro_unload_game(); p_retro_deinit(); return 0; }
