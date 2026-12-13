#include "CFFeatures.hpp"
#include "CFConfig.hpp"
#include "CFHook.hpp"
#include "CFRegistry.hpp"
#include "CFTarget.hpp"

#include <mach/mach_time.h>
#include <cmath>
#include <cstring>

namespace cf {

Snapshot& Snap() {
    static Snapshot s;
    return s;
}

static std::vector<EspItem>& EspStore() {
    static std::vector<EspItem> v;
    return v;
}

const std::vector<EspItem>& EspItems() { return EspStore(); }

static double NowSeconds() {
    static mach_timebase_info_data_t tb = {0, 0};
    if (tb.denom == 0) mach_timebase_info(&tb);
    return static_cast<double>(mach_absolute_time()) * tb.numer / tb.denom / 1e9;
}

// ---- snapshot -----------------------------------------------------------

static void AppendEntity(void* hull, void* controller, const Vec3& camPos,
                         void* localController, const std::string& localTeam,
                         Snapshot& out) {
    if (!Alive(hull)) return;
    void* box = FieldPtr(hull, Off::Hull_box);
    if (!Alive(box)) return;

    void* t = GetTransform(box);
    if (!Alive(t)) return;

    Vec3 centerWorld = TransformPoint(t, BoxCenter(box));
    Vec3 size = BoxSize(box);
    if (!std::isfinite(centerWorld.x) || !std::isfinite(size.y) || size.y <= 0.01f)
        return;

    Entity e;
    e.hull = hull;
    e.controller = controller;
    e.box = box;
    e.transform = t;
    e.boxSize = size;
    e.feet = Vec3{centerWorld.x, centerWorld.y - size.y * 0.5f, centerWorld.z};
    e.chest = Vec3{centerWorld.x, e.feet.y + size.y * 0.62f, centerWorld.z};

    float candidate = e.feet.y + Cfg().headHeight + Cfg().aimHeadBias;
    float top = centerWorld.y + size.y * 0.5f - 0.10f;
    float headY = candidate < top ? candidate : top;
    e.head = Vec3{centerWorld.x, headY, centerWorld.z};

    e.distance = Dist(camPos, e.head);
    e.isLocal = (controller && controller == localController);
    e.team = ReadManagedString(FieldPtr(hull, Off::Hull_team));
    if (Alive(controller)) {
        e.health = ControllerHealth(controller);
        e.dead = ControllerDead(controller);
        e.nick = ControllerNick(controller);
    }

    if (e.distance > 0.05f && e.distance < 500.0f) out.entities.push_back(e);
}

void BuildSnapshot() {
    Snapshot& s = Snap();
    s = Snapshot{};
    s.time = NowSeconds();

    Registry& r = Reg();
    r.PruneAll();
    r.Reset();

    void* local = r.ResolveLocalController();
    s.localController = local;

    // camera ownership is resolved independently from entity ownership
    if (Alive(local)) {
        void* cam = FieldPtr(local, Off::PC_fpsCamera);
        if (!Alive(cam)) cam = FieldPtr(local, Off::PC_mainCamera);
        if (!Alive(cam)) cam = CameraMain();
        if (Alive(cam)) {
            s.camera = cam;
            s.width = CameraPixelWidth(cam);
            s.height = CameraPixelHeight(cam);
            s.camTransform = GetTransform(cam);
            s.camPos = GetPosition(s.camTransform);
        }
    }

    if (!s.camera || s.width <= 0 || s.height <= 0) return;

    void* aiming = r.ResolveLocalAiming();
    s.localAiming = aiming;

    std::vector<void*> controllers;
    controllers.reserve(r.controllers.Size());
    for (size_t i = 0; i < r.controllers.Size(); ++i) {
        void* pc = r.controllers.At(i);
        if (Alive(pc)) controllers.push_back(pc);
    }

    void* localRootT = Alive(local) ? GetTransform(local) : nullptr;

    for (size_t i = 0; i < r.hulls.Size(); ++i) {
        void* hull = r.hulls.At(i);
        void* hullT = GetTransform(hull);
        void* owner = nullptr;
        for (void* pc : controllers) {
            if (IsUnder(hullT, GetTransform(pc))) { owner = pc; break; }
        }
        if (!owner && localRootT && IsUnder(hullT, localRootT)) owner = local;
        // team is needed for filtering, so resolve the local team on demand
        AppendEntity(hull, owner, s.camPos, local, s.localTeam, s);
    }

    for (auto& e : s.entities) {
        if (e.isLocal) { s.localTeam = e.team; break; }
    }

    s.valid = !s.entities.empty();
}

// ---- visuals ------------------------------------------------------------

static void BuildEsp() {
    EspStore().clear();
    Snapshot& s = Snap();
    if (!s.valid) return;
    if (!Cfg().espBox && !Cfg().espHealth && !Cfg().espName && !Cfg().espDistance) return;

    const float maxD = Cfg().espMaxDistance > 1.0f ? Cfg().espMaxDistance : 250.0f;

    for (const auto& e : s.entities) {
        if (e.isLocal) continue;
        if (e.dead) continue;
        if (e.distance > maxD) continue;

        bool friendly = !s.localTeam.empty() && e.team == s.localTeam;
        if (Cfg().espTeamCheck && friendly) continue;

        Vec3 c = BoxCenter(e.box);
        Vec3 sz = e.boxSize;
        const float hx = sz.x * 0.5f, hy = sz.y * 0.5f, hz = sz.z * 0.5f;

        float minX = 1e9f, minY = 1e9f, maxX = -1e9f, maxY = -1e9f;
        bool anyFront = false;

        for (int i = 0; i < 8; ++i) {
            Vec3 corner{c.x + ((i & 1) ? hx : -hx),
                        c.y + ((i & 2) ? hy : -hy),
                        c.z + ((i & 4) ? hz : -hz)};
            Vec3 world = TransformPoint(e.transform, corner);
            Vec3 sp = WorldToScreenPoint(s.camera, world);
            if (!std::isfinite(sp.x) || !std::isfinite(sp.y)) continue;
            if (sp.z <= 0.0f) continue;
            anyFront = true;
            if (sp.x < minX) minX = sp.x;
            if (sp.y < minY) minY = sp.y;
            if (sp.x > maxX) maxX = sp.x;
            if (sp.y > maxY) maxY = sp.y;
        }
        if (!anyFront) continue;

        const float w = maxX - minX;
        const float h = maxY - minY;
        if (w < 1.0f || h < 1.0f || w > 4000.0f || h > 4000.0f) continue;

        EspItem it;
        it.x = minX;
        it.y = minY;          // Unity space, bottom-up; flipped in the view
        it.w = w;
        it.h = h;
        it.health = e.health >= 0 ? e.health / 100.0f : -1.0f;
        it.distance = e.distance;
        it.friendly = friendly;
        it.name = e.nick;
        it.visible = true;
        EspStore().push_back(it);
    }
}

// ---- skin override ------------------------------------------------------

static Patch pShow;
static bool  gSkinHooked = false;
static char  gLastApplied[64] = {0};

static void hook_MaterialShow(void* self, void* parameters, void* info, bool record) {
    if (Cfg().skinChanger && Alive(info) && Cfg().skinId[0]) {
        void* current = FieldPtr(info, Off::WM_skinId);
        if (Alive(current)) {
            if (strcmp(gLastApplied, Cfg().skinId) != 0) {
                Log("[skin] overriding SkinId \"%s\" -> \"%s\"",
                    ReadManagedString(current).c_str(), Cfg().skinId);
                strncpy(gLastApplied, Cfg().skinId, sizeof(gLastApplied) - 1);
            }
            void* replacement = MakeManagedString(Cfg().skinId, current);
            if (replacement) StorePtr(info, Off::WM_skinId, replacement);
        } else {
            LogOnce(31, "[skin] WeaponMaterial.SkinId was null, override skipped");
        }
    }
    CallThroughVoid<void (*)(void*, void*, void*, bool)>(pShow, self, parameters, info, record);
}

void Features::SetSkinChanger(bool on) {
    Cfg().skinChanger = on;
    if (on && !gSkinHooked) {
        gSkinHooked = InstallRedirect(pShow, Base() + T::WeaponMaterialManager_Show,
                                      reinterpret_cast<void*>(&hook_MaterialShow));
        Log("[skin] Show redirect installed=%d", (int)gSkinHooked);
    }
    if (!on) {
        gLastApplied[0] = 0;
        Log("[skin] disabled");
    }
}

// ---- wallhack -----------------------------------------------------------

static Patch pApplyVis;
static bool  gVisPatched = false;
static double gLastOutline = 0.0;

void TurnOutlinesOff();

void Features::SetNoCulling(bool on) {
    Cfg().noCulling = on;
    if (on && !gVisPatched) {
        // Whatever asks to hide a player's renderers, the answer stays "visible".
        gVisPatched = InstallRet(pApplyVis, Base() + T::PlayerController_ApplyRenderVis);
        Log("[wh] ApplyRenderersVisibility suppressed=%d", (int)gVisPatched);
    }
    if (!on && gVisPatched) {
        RemovePatch(pApplyVis);
        gVisPatched = false;
        Log("[wh] renderer visibility restored");
    }
}

void Features::SetWallhack(bool on) {
    Cfg().wallhack = on;
    if (!on) {
        TurnOutlinesOff();
        Log("[wh] outline disabled");
    }
}

void TurnOutlinesOff() {
    Registry& r = Reg();
    for (size_t i = 0; i < r.cullings.Size(); ++i) {
        void* cull = r.cullings.At(i);
        if (!Alive(cull)) continue;
        void* arr = FieldPtr(cull, Off::Cull_wallHacks);
        if (!Alive(arr)) continue;
        int32_t count = *reinterpret_cast<int32_t*>(reinterpret_cast<char*>(arr) + 0x18);
        if (count <= 0 || count > 8) continue;
        auto off = Fn<void (*)(void*)>(T::TournamentWallHack_SetOff);
        for (int32_t k = 0; k < count; ++k) {
            void* wh = *reinterpret_cast<void**>(reinterpret_cast<char*>(arr) + 0x20 + k * 8);
            if (Alive(wh)) off(wh);
        }
    }
}

void Features::ReapplyWallhack() {
    if (!Cfg().wallhack) return;
    Snapshot& s = Snap();
    if (!s.valid) return;

    float enemy[4], team[4];
    PaletteColor(Cfg().colorEnemy, enemy);
    PaletteColor(Cfg().colorTeam, team);

    Registry& r = Reg();
    for (size_t i = 0; i < r.cullings.Size(); ++i) {
        void* cull = r.cullings.At(i);
        if (!Alive(cull)) continue;

        void* controller = FieldPtr(cull, Off::Cull_controller);
        void* arr = FieldPtr(cull, Off::Cull_wallHacks);
        if (!Alive(arr) || !Alive(controller)) continue;

        int32_t count = *reinterpret_cast<int32_t*>(reinterpret_cast<char*>(arr) + 0x18);
        if (count <= 0 || count > 8) continue;

        bool isLocal = (controller == s.localController);

        const Entity* match = nullptr;
        for (const auto& e : s.entities) {
            if (e.controller == controller) { match = &e; break; }
        }
        bool friendly = match && !s.localTeam.empty() && match->team == s.localTeam;
        const float* col = friendly ? team : enemy;

        for (int32_t k = 0; k < count; ++k) {
            void* wh = *reinterpret_cast<void**>(reinterpret_cast<char*>(arr) + 0x20 + k * 8);
            if (!Alive(wh)) continue;

            if (isLocal) {
                auto off = Fn<void (*)(void*)>(T::TournamentWallHack_SetOff);
                off(wh);
            } else {
                Vec4 color{col[0], col[1], col[2], col[3]};
                auto on = Fn<void (*)(void*, Vec4)>(T::TournamentWallHack_SetOnOutline);
                on(wh, color);
                *reinterpret_cast<bool*>(reinterpret_cast<char*>(wh) + Off::WH_isEnabled) = true;
            }
        }
    }
    gLastOutline = NowSeconds();
}

// ---- aim assist ---------------------------------------------------------

static void TickAim(const Snapshot& s) {
    if (!Cfg().aimAssist) return;
    if (!s.valid || !Alive(s.localAiming)) return;

    const float cx = s.width * 0.5f;
    const float cy = s.height * 0.5f;

    const Entity* best = nullptr;
    float bestPx = Cfg().aimFovPx;
    Vec3 bestPoint{0, 0, 0};

    for (const auto& e : s.entities) {
        if (e.isLocal || e.dead) continue;
        if (Cfg().aimIgnoreTeammates && !s.localTeam.empty() && e.team == s.localTeam) continue;

        Vec3 point = (Cfg().aimPart == AimChest) ? e.chest : e.head;
        Vec3 screen = WorldToScreenPoint(s.camera, point);
        if (!std::isfinite(screen.x) || !std::isfinite(screen.y)) continue;
        if (screen.z <= 0.0f) continue;   // behind the camera

        float dx = screen.x - cx;
        float dy = screen.y - cy;
        float px = sqrtf(dx * dx + dy * dy);
        if (px < bestPx) { bestPx = px; best = &e; bestPoint = point; }
    }

    if (!best) return;

    Vec3 dir{bestPoint.x - s.camPos.x,
             bestPoint.y - s.camPos.y,
             bestPoint.z - s.camPos.z};
    float len = sqrtf(dir.x * dir.x + dir.y * dir.y + dir.z * dir.z);
    if (len < 0.01f) return;

    float targetYaw = atan2f(dir.x, dir.z) * 180.0f / static_cast<float>(M_PI);
    float targetPitch = -asinf(ClampF(dir.y / len, -1.0f, 1.0f)) * 180.0f /
                        static_cast<float>(M_PI);

    void* aim = s.localAiming;
    float minY = FieldF32(aim, Off::Aim_minYRotation);
    float maxY = FieldF32(aim, Off::Aim_maxYRotation);
    if (std::isfinite(minY) && std::isfinite(maxY) && maxY > minY)
        targetPitch = ClampF(targetPitch, minY, maxY);

    float* rot = reinterpret_cast<float*>(reinterpret_cast<char*>(aim) + Off::Aim_realRotation);
    if (!std::isfinite(rot[0]) || !std::isfinite(rot[1])) return;

    float dYaw = AngleDelta(targetYaw, rot[1]);
    float dPitch = targetPitch - rot[0];

    float stepYaw = ClampF(dYaw * Cfg().aimGain, -Cfg().aimMaxDegPerTick, Cfg().aimMaxDegPerTick);
    float stepPitch = ClampF(dPitch * Cfg().aimGain, -Cfg().aimMaxDegPerTick,
                             Cfg().aimMaxDegPerTick);

    rot[1] += stepYaw;
    rot[0] += stepPitch;

    LogOnce(41, "[aim] first convergence: dYaw=%.2f dPitch=%.2f px=%.1f", dYaw, dPitch, bestPx);
}

// ---- tick ---------------------------------------------------------------

static double gLastTick = 0.0;

void Features::Tick() {
    double now = NowSeconds();
    double budget = (Cfg().tickMs <= 0 ? 4 : Cfg().tickMs) / 1000.0;
    if (now - gLastTick < budget) return;
    gLastTick = now;

    BuildSnapshot();

    if (Cfg().wallhack) {
        if (now - gLastOutline >= (Cfg().whRefreshSec <= 0 ? 0.35 : Cfg().whRefreshSec))
            ReapplyWallhack();
    }

    BuildEsp();
    TickAim(Snap());
}

bool Features::InstallHooks() {
    if (!Base()) return false;
    Log("[features] base=%p", (void*)Base());
    return true;
}

} // namespace cf
