/* Creates a D3D11 window, draws, reads the pixel back, presents and resizes. */
#define COBJMACROS
#include <windows.h>
#include <d3d11.h>
#include <stdio.h>
#include <stdlib.h>
#define CHECK(x) do { HRESULT h = (x); if (FAILED(h)) { printf("FAIL %s 0x%08lx\n", #x, h); return 1; } } while (0)
static IDXGISwapChain *sc; static ID3D11Device *dev; static ID3D11DeviceContext *ctx;
static void pump(void) { MSG m; while (PeekMessageA(&m, 0, 0, 0, PM_REMOVE)) { TranslateMessage(&m); DispatchMessageA(&m); } }
static int frames(int n, UINT w, UINT h)
{
    float c[4] = {1.0f, 0.0f, 1.0f, 1.0f};
    for (int i = 0; i < n; i++) {
        ID3D11Texture2D *bb, *st; ID3D11RenderTargetView *rtv; D3D11_TEXTURE2D_DESC d; D3D11_MAPPED_SUBRESOURCE m;
        CHECK(IDXGISwapChain_GetBuffer(sc, 0, &IID_ID3D11Texture2D, (void **)&bb));
        CHECK(ID3D11Device_CreateRenderTargetView(dev, (ID3D11Resource *)bb, NULL, &rtv));
        ID3D11DeviceContext_ClearRenderTargetView(ctx, rtv, c);
        if (!i) {
            ID3D11Texture2D_GetDesc(bb, &d);
            if (d.Width != w || d.Height != h) { printf("FAIL size %ux%u\n", d.Width, d.Height); return 1; }
            d.Usage = D3D11_USAGE_STAGING; d.BindFlags = 0; d.CPUAccessFlags = D3D11_CPU_ACCESS_READ; d.MiscFlags = 0;
            CHECK(ID3D11Device_CreateTexture2D(dev, &d, NULL, &st));
            ID3D11DeviceContext_CopyResource(ctx, (ID3D11Resource *)st, (ID3D11Resource *)bb);
            CHECK(ID3D11DeviceContext_Map(ctx, (ID3D11Resource *)st, 0, D3D11_MAP_READ, 0, &m));
            unsigned p = *(unsigned *)m.pData; ID3D11DeviceContext_Unmap(ctx, (ID3D11Resource *)st, 0); ID3D11Texture2D_Release(st);
            if (p != 0xffff00ff) { printf("FAIL pixel %08x\n", p); return 1; }
        }
        ID3D11RenderTargetView_Release(rtv); ID3D11Texture2D_Release(bb);
        CHECK(IDXGISwapChain_Present(sc, 1, 0)); pump();
    }
    return 0;
}
int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    WNDCLASSA wc = {0}; wc.lpfnWndProc = DefWindowProcA; wc.lpszClassName = "ob"; wc.hInstance = GetModuleHandleA(0); RegisterClassA(&wc);
    RECT r = {0, 0, 640, 400}; AdjustWindowRect(&r, WS_OVERLAPPEDWINDOW, FALSE);
    HWND w = CreateWindowA("ob", "OpenBottle test", WS_OVERLAPPEDWINDOW | WS_VISIBLE, 100, 100, r.right - r.left, r.bottom - r.top, 0, 0, wc.hInstance, 0);
    pump();
    DXGI_SWAP_CHAIN_DESC sd = {0}; sd.BufferCount = 2; sd.BufferDesc.Width = 640; sd.BufferDesc.Height = 400;
    sd.BufferDesc.Format = DXGI_FORMAT_R8G8B8A8_UNORM; sd.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT; sd.OutputWindow = w;
    sd.SampleDesc.Count = 1; sd.Windowed = TRUE; sd.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD;
    D3D_FEATURE_LEVEL fl;
    CHECK(D3D11CreateDeviceAndSwapChain(0, D3D_DRIVER_TYPE_HARDWARE, 0, 0, 0, 0, D3D11_SDK_VERSION, &sd, &sc, &dev, &fl, &ctx));
    IDXGIDevice *dd; IDXGIAdapter *ad; DXGI_ADAPTER_DESC desc;
    CHECK(ID3D11Device_QueryInterface(dev, &IID_IDXGIDevice, (void **)&dd)); CHECK(IDXGIDevice_GetAdapter(dd, &ad)); CHECK(IDXGIAdapter_GetDesc(ad, &desc));
    printf("adapter: %ls, feature level 0x%x\n", desc.Description, fl);
    printf("winemetal loaded: %s\n", GetModuleHandleA("winemetal.dll") ? "yes" : "NO");
    if (frames(60, 640, 400)) return 1;
    printf("draw/present ok\n");
    SetWindowPos(w, 0, 150, 150, 900, 640, SWP_NOZORDER); pump();
    GetClientRect(w, &r); CHECK(IDXGISwapChain_ResizeBuffers(sc, 0, r.right, r.bottom, DXGI_FORMAT_UNKNOWN, 0));
    if (frames(60, r.right, r.bottom)) return 1;
    printf("resize ok %ldx%ld\n", r.right, r.bottom);
    if (getenv("OB_HOLD")) for (int i = 0, n = atoi(getenv("OB_HOLD")); i < n; i++) if (frames(1, r.right, r.bottom)) return 1;
    IDXGISwapChain_Release(sc); ID3D11DeviceContext_ClearState(ctx); ID3D11DeviceContext_Flush(ctx); DestroyWindow(w); pump();
    printf("PASS\n"); return 0;
}
