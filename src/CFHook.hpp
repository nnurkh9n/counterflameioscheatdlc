// CFHook.hpp - minimal arm64 patch/hook primitive.
//
// Two shapes are used by this project:
//   1. "redirect + call through" for lifecycle methods we must not break
//      (Awake/Start/OnEnable/Show). The original bytes are restored around
//      the call, so no instruction relocation is needed. This is only safe
//      for methods invoked from the Unity main thread, which is the case for
//      every hook installed here.
//   2. "ret" for methods whose whole behaviour we replace
//      (PlayerController::ApplyRenderersVisibility).

#pragma once

#include <cstdint>
#include <cstring>
#include <utility>
#include <libkern/OSCacheControl.h>

namespace cf {

struct Patch {
    uintptr_t addr = 0;
    uint8_t   saved[16] = {0};
    uint32_t  savedLen = 0;
    bool      installed = false;
    bool      retOnly = false;
};

bool MakeWritable(void* addr, size_t len);
bool InstallRedirect(Patch& p, uintptr_t targetAddr, void* hookFn);
bool InstallRet(Patch& p, uintptr_t targetAddr);
void RemovePatch(Patch& p);

template <class F, class... A>
inline auto CallThrough(Patch& p, A... args) -> decltype(std::declval<F>()(args...)) {
    uint8_t veneer[16];
    if (!p.installed) {
        return reinterpret_cast<F>(p.addr)(args...);
    }
    memcpy(veneer, reinterpret_cast<void*>(p.addr), p.savedLen);
    memcpy(reinterpret_cast<void*>(p.addr), p.saved, p.savedLen);
    sys_icache_invalidate(reinterpret_cast<void*>(p.addr), p.savedLen);

    auto r = reinterpret_cast<F>(p.addr)(args...);

    memcpy(reinterpret_cast<void*>(p.addr), veneer, p.savedLen);
    sys_icache_invalidate(reinterpret_cast<void*>(p.addr), p.savedLen);
    return r;
}

template <class F, class... A>
inline void CallThroughVoid(Patch& p, A... args) {
    uint8_t veneer[16];
    if (!p.installed) {
        reinterpret_cast<F>(p.addr)(args...);
        return;
    }
    memcpy(veneer, reinterpret_cast<void*>(p.addr), p.savedLen);
    memcpy(reinterpret_cast<void*>(p.addr), p.saved, p.savedLen);
    sys_icache_invalidate(reinterpret_cast<void*>(p.addr), p.savedLen);

    reinterpret_cast<F>(p.addr)(args...);

    memcpy(reinterpret_cast<void*>(p.addr), veneer, p.savedLen);
    sys_icache_invalidate(reinterpret_cast<void*>(p.addr), p.savedLen);
}

} // namespace cf
