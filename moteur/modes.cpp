// Modes d'écran proposés aux cartes graphiques. Le cœur n'en annonce qu'un (1920 x 1080), sauf si sa liste est déjà remplie :
// on la remplit donc avant son démarrage, avec ceux reçus de l'appli (« 1280x720,2560x1440 »).
#include "sysconfig.h"
#include "sysdeps.h"
#include "options.h"
#include "amiberry_gfx.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
extern "C" void preparer_modes(const char* liste);
void preparer_modes(const char* liste)
{
	static struct PicassoResolution modes[16];
	int n = 0;
	auto ajouter = [&](int l, int h) {
		if (n >= 15 || l < 320 || h < 200 || l > 2560 || h > 1600) return;
		for (int i = 0; i < n; i++) if ((int)modes[i].res.width == l && (int)modes[i].res.height == h) return;
		modes[n].inuse = true; modes[n].res.width = l; modes[n].res.height = h; modes[n].refresh[0] = 60;
		snprintf(modes[n].name, sizeof modes[n].name, "%dx%d", l, h); n++;
	};
	ajouter(1920, 1080);
	for (const char* p = liste; p && *p; p = strchr(p, ',') ? strchr(p, ',') + 1 : nullptr) { int l = 0, h = 0; if (sscanf(p, "%dx%d", &l, &h) == 2) ajouter(l, h); }
	Displays[0].DisplayModes = modes;
}
