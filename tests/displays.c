/* Print the screens and modes that Windows programs see. */
#include <windows.h>
#include <stdio.h>
static BOOL CALLBACK mon(HMONITOR m, HDC d, LPRECT r, LPARAM p) { printf("monitor %ld,%ld %ldx%ld\n", r->left, r->top, r->right - r->left, r->bottom - r->top); return TRUE; }
int main(void)
{
    DEVMODEA m = { .dmSize = sizeof(m) }; int i;
    printf("screen %dx%d\n", GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN));
    EnumDisplayMonitors(0, 0, mon, 0);
    EnumDisplaySettingsA(0, ENUM_CURRENT_SETTINGS, &m); printf("current %lux%lu\n", m.dmPelsWidth, m.dmPelsHeight);
    EnumDisplaySettingsA(0, ENUM_REGISTRY_SETTINGS, &m); printf("saved %lux%lu\nmodes:", m.dmPelsWidth, m.dmPelsHeight);
    for (i = 0; EnumDisplaySettingsA(0, i, &m); i++) if (m.dmBitsPerPel == 32) printf(" %lux%lu", m.dmPelsWidth, m.dmPelsHeight);
    puts(""); return 0;
}
