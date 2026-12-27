// Pistes audio de CD : Ogg Vorbis vers WAV 44,1 kHz stéréo 16 bits, le seul format que lit le moteur. Fichiers non sûrs : tout est borné.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Weverything"
#define STB_VORBIS_NO_PUSHDATA_API
#include "stb_vorbis.h"
#pragma clang diagnostic pop
#include "Partage.h"
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static void le32(uint8_t *p, uint32_t v) { for (int i = 0; i < 4; i++) p[i] = (uint8_t)(v >> (8 * i)); }
static void entete(FILE *f, uint32_t octets) {
    uint8_t h[44] = "RIFF    WAVEfmt "; le32(h + 4, octets + 36); le32(h + 16, 16); h[20] = 1; h[22] = 2;
    le32(h + 24, 44100); le32(h + 28, 176400); h[32] = 4; h[34] = 16; memcpy(h + 36, "data", 4); le32(h + 40, octets);
    rewind(f); fwrite(h, 1, 44, f);
}
int partage_ogg_wav(const char *entree, const char *sortie) {
    int e = 0; stb_vorbis *v = stb_vorbis_open_filename(entree, &e, NULL); if (!v) return 0;
    stb_vorbis_info i = stb_vorbis_get_info(v); FILE *f = i.sample_rate >= 4000 && i.sample_rate <= 192000 ? fopen(sortie, "wb") : NULL;
    if (!f) { stb_vorbis_close(v); return 0; }
    entete(f, 0);
    enum { N = 4096, MAX = 800 << 20 };          // un CD entier tient dans 800 Mo
    short b[N * 2], s[2], avant[2] = {0, 0}; double pas = i.sample_rate / 44100.0, pos = 0; uint32_t octets = 0; int n;
    while (octets < MAX && (n = stb_vorbis_get_samples_short_interleaved(v, 2, b, N * 2)) > 0) {
        if (i.sample_rate == 44100) { fwrite(b, 4, (size_t)n, f); octets += (uint32_t)n * 4; continue; }
        // Interpolation linéaire ; pos est relative au bloc, -1 désignant le dernier échantillon du précédent.
        for (; pos < n; pos += pas) {
            int k = (int)pos; double r = pos - k;
            for (int c = 0; c < 2; c++) { short x = k ? b[(k - 1) * 2 + c] : avant[c]; s[c] = (short)(x + (b[k * 2 + c] - x) * r); }
            fwrite(s, 4, 1, f); octets += 4;
        }
        pos -= n; avant[0] = b[n * 2 - 2]; avant[1] = b[n * 2 - 1];
    }
    static const uint8_t vide[2352]; uint32_t reste = (2352 - octets % 2352) % 2352; fwrite(vide, 1, reste, f); octets += reste;
    entete(f, octets); int ok = !ferror(f) && octets > reste; stb_vorbis_close(v); return fclose(f) == 0 && ok;
}
