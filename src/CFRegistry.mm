#include "CFRegistry.hpp"
#include "CFRuntime.hpp"
#include "CFHook.hpp"
#include "CFTarget.hpp"

#include <algorithm>
#include <cstring>

namespace cf {

Registry& Reg() {
    static Registry r;
    return r;
}

// ---- Table --------------------------------------------------------------

void Table::Add(void* obj) {
    if (!Alive(obj)) return;
    if (Contains(obj)) return;
    if (items_.size() >= cap_) items_.erase(items_.begin());
    items_.push_back(Entry{obj, *reinterpret_cast<void**>(obj), 0.0});
}

void Table::Remove(void* obj) {
    items_.erase(std::remove_if(items_.begin(), items_.end(),
                                [obj](const Entry& e) { return e.obj == obj; }),
                 items_.end());
}

bool Table::Contains(void* obj) const {
    for (const auto& e : items_)
        if (e.obj == obj) return true;
    return false;
}

size_t Table::Prune() {
    items_.erase(std::remove_if(items_.begin(), items_.end(),
                                [](const Entry& e) {
                                    if (!Alive(e.obj)) return true;
                                    // class pointer change == reused allocation
                                    return *reinterpret_cast<void**>(e.obj) != e.klass;
                                }),
                 items_.end());
    return items_.size();
}

void Registry::Reset() {
    localController = nullptr;
    localAiming = nullptr;
    localHull = nullptr;
}

void Registry::PruneAll() {
    controllers.Prune();
    aimings.Prune();
    cullings.Prune();
    hulls.Prune();
    materialManagers.Prune();
}

bool IsUnder(void* transform, void* root) {
    if (!Alive(transform) || !Alive(root)) return false;
    void* cur = transform;
    for (int i = 0; i < 16 && Alive(cur); ++i) {
        if (cur == root) return true;
        cur = GetParent(cur);
    }
    return false;
}

void* Registry::ResolveLocalController() {
    if (Alive(localController) && controllers.Contains(localController)) return localController;
    localController = nullptr;
    for (size_t i = 0; i < controllers.Size(); ++i) {
        void* pc = controllers.At(i);
        if (!Alive(pc)) continue;
        void* view = FieldPtr(pc, Off::PC_photonView);
        if (PhotonViewIsMine(view)) {
            localController = pc;
            break;
        }
    }
    return localController;
}

void* Registry::ResolveLocalAiming() {
    if (Alive(localAiming)) return localAiming;
    localAiming = nullptr;
    if (!localController) return nullptr;

    void* rootT = GetTransform(localController);
    for (size_t i = 0; i < aimings.Size(); ++i) {
        void* aim = aimings.At(i);
        if (!Alive(aim)) continue;
        if (IsUnder(GetTransform(aim), rootT)) {
            localAiming = aim;
            LogOnce(11, "[reg] local PlayerAiming resolved by hierarchy (%p)", aim);
            return localAiming;
        }
    }
    // Fallback: this prefab exposes a single aiming component in practice.
    if (aimings.Size() == 1) {
        localAiming = aimings.At(0);
        LogOnce(12, "[reg] local PlayerAiming assumed single instance (%p)", localAiming);
    }
    return localAiming;
}

void* Registry::ResolveLocalHull() {
    if (Alive(localHull)) return localHull;
    localHull = nullptr;
    if (!localController) return nullptr;
    void* rootT = GetTransform(localController);
    for (size_t i = 0; i < hulls.Size(); ++i) {
        void* hull = hulls.At(i);
        if (!Alive(hull)) continue;
        if (IsUnder(GetTransform(hull), rootT)) {
            localHull = hull;
            return localHull;
        }
    }
    return nullptr;
}

// ---- hooks --------------------------------------------------------------

static Patch pPCAwake, pAimStart, pCullOn, pCullOff, pHullOn, pHullOff;

static void hook_PCAwake(void* self) {
    Reg().controllers.Add(self);
    LogOnce(21, "[reg] PlayerController registered (%p)", self);
    CallThroughVoid<void (*)(void*)>(pPCAwake, self);
}

static void hook_AimStart(void* self) {
    Reg().aimings.Add(self);
    LogOnce(22, "[reg] PlayerAiming registered (%p)", self);
    CallThroughVoid<void (*)(void*)>(pAimStart, self);
}

static void hook_CullOn(void* self) {
    Reg().cullings.Add(self);
    CallThroughVoid<void (*)(void*)>(pCullOn, self);
}

static void hook_CullOff(void* self) {
    Reg().cullings.Remove(self);
    CallThroughVoid<void (*)(void*)>(pCullOff, self);
}

static void hook_HullOn(void* self) {
    Reg().hulls.Add(self);
    CallThroughVoid<void (*)(void*)>(pHullOn, self);
}

static void hook_HullOff(void* self) {
    Reg().hulls.Remove(self);
    CallThroughVoid<void (*)(void*)>(pHullOff, self);
}

int InstallRegistryHooks() {
    if (!Base()) { Log("[reg] UnityFramework not found"); return 0; }
    int n = 0;
    n += InstallRedirect(pPCAwake, Base() + T::PlayerController_Awake,
                         reinterpret_cast<void*>(&hook_PCAwake));
    n += InstallRedirect(pAimStart, Base() + T::PlayerAiming_Start,
                         reinterpret_cast<void*>(&hook_AimStart));
    n += InstallRedirect(pCullOn, Base() + T::PlayerCulling_OnEnable,
                         reinterpret_cast<void*>(&hook_CullOn));
    n += InstallRedirect(pCullOff, Base() + T::PlayerCulling_OnDisable,
                         reinterpret_cast<void*>(&hook_CullOff));
    n += InstallRedirect(pHullOn, Base() + T::PlayerHull_OnEnable,
                         reinterpret_cast<void*>(&hook_HullOn));
    n += InstallRedirect(pHullOff, Base() + T::PlayerHull_OnDisable,
                         reinterpret_cast<void*>(&hook_HullOff));
    Log("[reg] lifecycle redirects installed: %d/6", n);
    return n;
}

} // namespace cf
