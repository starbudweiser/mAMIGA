#include "Module.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>
typedef struct { const int8_t *d; uint32_t n, boucle, tour; int8_t accord; uint8_t vol; } Son;
typedef struct { const Son *s; double pos, pas; int vol, per, but, vit, accord, arp, eff, par, vib, vibv, vibp, trem, tremv, tremp, boucle, tours, decal, attente; const Son *attends; int peratt; } Voie;
struct Module { uint8_t *copie; size_t n; char titre[21]; Son sons[31]; const uint8_t *ordre; const uint8_t *motifs; int nmotifs, longueur, voies, f, pos, lig, tic, vitesse, tempo, reste, saut, casse, retard; bool fin; Voie v[8]; };
static const int SINUS[32] = {0,24,49,74,97,120,141,161,180,197,212,224,235,244,250,253,255,253,250,244,235,224,212,197,180,161,141,120,97,74,49,24};
static uint32_t mot(const uint8_t *p) { return ((uint32_t)p[0] << 8 | p[1]) * 2; }
static int borne(int x, int a, int b) { return x < a ? a : x > b ? b : x; }
Module *module_ouvrir(const uint8_t *d, size_t n, int f) {
    if (n < 1084 || f < 8000) return NULL;
    const char *t = (const char *)d + 1080; int voies = 0;
    if (!memcmp(t, "M.K.", 4) || !memcmp(t, "M!K!", 4) || !memcmp(t, "FLT4", 4) || !memcmp(t, "4CHN", 4)) voies = 4;
    else if (!memcmp(t, "6CHN", 4)) voies = 6; else if (!memcmp(t, "8CHN", 4)) voies = 8;
    if (!voies) return NULL;
    Module *m = calloc(1, sizeof *m); if (!m) return NULL;
    m->copie = malloc(n); if (!m->copie) { free(m); return NULL; }
    memcpy(m->copie, d, n); d = m->copie; m->n = n; m->voies = voies; m->f = f; memcpy(m->titre, d, 20);
    for (int i = 0; i < 20; i++) if (m->titre[i] && ((unsigned char)m->titre[i] < 32 || (unsigned char)m->titre[i] > 126)) m->titre[i] = ' ';
    m->longueur = borne(d[950], 1, 128); m->ordre = d + 952; m->motifs = d + 1084;
    for (int i = 0; i < 128; i++) if (m->ordre[i] < 128 && m->ordre[i] + 1 > m->nmotifs) m->nmotifs = m->ordre[i] + 1;
    size_t o = 1084 + (size_t)m->nmotifs * 256 * (size_t)voies; if (o > n) { module_fermer(m); return NULL; }
    for (int i = 0; i < 31; i++) {
        const uint8_t *h = d + 20 + i * 30; uint32_t l = mot(h + 22), b = mot(h + 26), r = mot(h + 28); if (o >= n) l = 0; else if (l > n - o) l = (uint32_t)(n - o);
        if (b >= l) { b = 0; r = 0; } if (b + r > l) r = l - b;
        int a = h[24] & 15; m->sons[i] = (Son){(const int8_t *)d + o, l, b, r > 2 ? r : 0, (int8_t)(a > 7 ? a - 16 : a), (uint8_t)borne(h[25], 0, 64)}; o += l;
    }
    m->vitesse = 6; m->tempo = 125; m->saut = m->casse = -1; return m;
}
void module_fermer(Module *m) { if (m) { free(m->copie); free(m); } }
const char *module_titre(const Module *m) { return m->titre; }
int module_voies(const Module *m) { return m->voies; }
int module_position(const Module *m) { return m->pos; }
int module_longueur(const Module *m) { return m->longueur; }
void module_aller(Module *m, int p) { m->pos = borne(p, 0, m->longueur - 1); m->lig = m->tic = 0; m->reste = 0; for (int i = 0; i < 8; i++) m->v[i].s = NULL; }
static void hauteur(Module *m, Voie *v, int per) { if (per < 20) { v->pas = 0; return; } v->pas = 3546895.0 / per * pow(2, v->accord / 96.0) / m->f; }
static void ligne(Module *m) {
    int k = m->ordre[m->pos]; if (k >= m->nmotifs) k = 0;
    const uint8_t *c = m->motifs + ((size_t)k * 64 + (size_t)m->lig) * 4 * (size_t)m->voies;
    for (int i = 0; i < m->voies; i++, c += 4) {
        Voie *v = &m->v[i]; int ins = (c[0] & 0xf0) | c[2] >> 4, per = (c[0] & 15) << 8 | c[1], e = c[2] & 15, p = c[3];
        v->eff = e; v->par = p; v->attends = NULL; v->attente = -1; v->peratt = 0;
        const Son *neuf = NULL;
        if (ins >= 1 && ins <= 31) { neuf = &m->sons[ins - 1]; v->vol = neuf->vol; v->accord = neuf->accord; }
        if (e == 14 && p >> 4 == 5) { int a = p & 15; v->accord = a > 7 ? a - 16 : a; }
        if (per) {
            if ((e == 3 || e == 5) && v->s) v->but = per;
            else if (e == 14 && p >> 4 == 13 && (p & 15)) { v->attente = p & 15; v->attends = neuf ? neuf : v->s; v->peratt = per; }
            else { if (neuf) v->s = neuf; v->per = per; v->pos = 0; v->vibp = v->tremp = 0; if (e == 9) { if (p) v->decal = p; v->pos = v->decal * 256.0; if (v->s && v->pos >= v->s->n) v->pos = v->s->n; } }
        } else if (neuf && neuf != v->s && e != 3 && e != 5) { v->s = neuf; }
        switch (e) {
        case 3: if (p) v->vit = p; break;
        case 4: if (p & 15) v->vibv = p & 15; if (p >> 4) v->vib = p >> 4; break;
        case 7: if (p & 15) v->tremv = p & 15; if (p >> 4) v->trem = p >> 4; break;
        case 11: m->saut = p; break;
        case 12: v->vol = borne(p, 0, 64); break;
        case 13: m->casse = borne((p >> 4) * 10 + (p & 15), 0, 63); break;
        case 15: if (p >= 32) m->tempo = p; else if (p) m->vitesse = p; break;
        case 14: switch (p >> 4) {
            case 1: v->per = borne(v->per - (p & 15), 113, 856); break; case 2: v->per = borne(v->per + (p & 15), 113, 856); break;
            case 6: if (!(p & 15)) v->boucle = m->lig; else if (v->tours == 0) { v->tours = p & 15; m->casse = 1000 + v->boucle; } else if (--v->tours) m->casse = 1000 + v->boucle; break;
            case 10: v->vol = borne(v->vol + (p & 15), 0, 64); break; case 11: v->vol = borne(v->vol - (p & 15), 0, 64); break;
            case 14: if (!m->retard) m->retard = (p & 15) + 1; break; } break;
        }
        hauteur(m, v, v->per);
    }
}
static void glisse(Voie *v) { v->vol = borne(v->vol + (v->par >> 4 ? v->par >> 4 : -(v->par & 15)), 0, 64); }
static void porta(Voie *v) { if (!v->but) return; if (v->per < v->but) { v->per += v->vit; if (v->per >= v->but) { v->per = v->but; v->but = 0; } } else { v->per -= v->vit; if (v->per <= v->but) { v->per = v->but; v->but = 0; } } }
static void effets(Module *m) {
    for (int i = 0; i < m->voies; i++) {
        Voie *v = &m->v[i]; int per; 
        if (v->attente == m->tic && v->attends) { v->s = v->attends; v->per = v->peratt; v->pos = 0; v->attente = -1; }
        switch (v->eff) {
        case 1: v->per = borne(v->per - v->par, 113, 856); break; case 2: v->per = borne(v->per + v->par, 113, 856); break;
        case 3: porta(v); break; case 5: porta(v); glisse(v); break; case 6: case 10: glisse(v); break;
        case 14: if (v->par >> 4 == 9 && (v->par & 15) && m->tic % (v->par & 15) == 0) v->pos = 0; if (v->par >> 4 == 12 && m->tic == (v->par & 15)) v->vol = 0; break; }
        per = v->per;
        if (v->eff == 0 && v->par) { int d = m->tic % 3 == 1 ? v->par >> 4 : m->tic % 3 == 2 ? v->par & 15 : 0; per = (int)(per / pow(2, d / 12.0) + .5); }
        if (v->eff == 4 || v->eff == 6) { int x = SINUS[v->vibp & 31] * v->vibv / 128; per += v->vibp & 32 ? -x : x; v->vibp = (v->vibp + v->vib) & 63; }
        hauteur(m, v, per);
    }
}
static void avancer(Module *m) {
    if (m->tic == 0) { if (!m->retard || m->retard < 0) ligne(m); } else effets(m);
    if (++m->tic >= m->vitesse) {
        m->tic = 0; if (m->retard > 1) { m->retard--; m->tic = 1; return; } m->retard = 0;
        if (m->casse >= 1000) m->lig = m->casse - 1000;
        else if (m->saut >= 0 || m->casse >= 0) { int p = m->saut >= 0 ? m->saut : m->pos + 1; if (p <= m->pos || p >= m->longueur) { m->fin = true; if (p >= m->longueur) p = 0; } m->pos = p; m->lig = m->casse >= 0 ? m->casse : 0; }
        else if (++m->lig >= 64) { m->lig = 0; if (++m->pos >= m->longueur) { m->pos = 0; m->fin = true; } }
        m->saut = m->casse = -1;
    }
}
bool module_jouer(Module *m, float *g, float *d, int n) {
    m->fin = false; float gain = 1.6f / (float)m->voies;
    for (int i = 0; i < n; i++) {
        if (m->reste <= 0) { avancer(m); m->reste = (int)(m->f * 2.5 / m->tempo); } m->reste--;
        float a = 0, b = 0;
        for (int k = 0; k < m->voies; k++) {
            Voie *v = &m->v[k]; const Son *s = v->s; if (!s || !s->n || v->pas <= 0) continue;
            if (v->pos >= (s->tour ? s->boucle + s->tour : s->n)) { if (!s->tour) continue; v->pos = s->boucle + fmod(v->pos - s->boucle, s->tour); }
            uint32_t p = (uint32_t)v->pos, q = p + 1; if (p >= s->n) continue; if (q >= (s->tour ? s->boucle + s->tour : s->n)) q = s->tour ? s->boucle : p; float t = (float)(v->pos - p);
            float x = ((float)s->d[p] * (1 - t) + (float)s->d[q] * t) / 128.f * (float)v->vol / 64.f; int c = k & 3;
            if (c == 0 || c == 3) { a += x; b += x * .35f; } else { b += x; a += x * .35f; }
            v->pos += v->pas;
        }
        g[i] = a * gain; d[i] = b * gain;
    }
    return !m->fin;
}
