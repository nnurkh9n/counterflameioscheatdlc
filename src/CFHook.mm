#include "CFHook.hpp"

#include <libkern/OSCacheControl.h>
#include <sys/mman.h>
#include <unistd.h>

namespace cf {

static constexpr uint32_t kLdrX16 = 0x58000050u;  // ldr x16, #8
static constexpr uint32_t kBrX16  = 0xD61F0200u;  // br  x16
static constexpr uint32_t kRet    = 0xD65F03C0u;  // ret

bool MakeWritable(void* addr, size_t len) {
    long page = sysconf(_SC_PAGESIZE);
    if (page <= 0) return false;
    uintptr_t start = reinterpret_cast<uintptr_t>(addr) & ~static_cast<uintptr_t>(page - 1);
    uintptr_t end = (reinterpret_cast<uintptr_t>(addr) + len + page - 1) &
                    ~static_cast<uintptr_t>(page - 1);
    return mprotect(reinterpret_cast<void*>(start), end - start,
                    PROT_READ | PROT_WRITE | PROT_EXEC) == 0;
}

bool InstallRedirect(Patch& p, uintptr_t targetAddr, void* hookFn) {
    if (!targetAddr || !hookFn) return false;
    if (!MakeWritable(reinterpret_cast<void*>(targetAddr), 16)) return false;

    p.addr = targetAddr;
    p.savedLen = 16;
    p.retOnly = false;
    memcpy(p.saved, reinterpret_cast<void*>(targetAddr), 16);

    uint8_t veneer[16];
    reinterpret_cast<uint32_t*>(veneer)[0] = kLdrX16;
    reinterpret_cast<uint32_t*>(veneer)[1] = kBrX16;
    memcpy(veneer + 8, &hookFn, 8);

    memcpy(reinterpret_cast<void*>(targetAddr), veneer, 16);
    sys_icache_invalidate(reinterpret_cast<void*>(targetAddr), 16);
    p.installed = true;
    return true;
}

bool InstallRet(Patch& p, uintptr_t targetAddr) {
    if (!targetAddr) return false;
    if (!MakeWritable(reinterpret_cast<void*>(targetAddr), 4)) return false;

    p.addr = targetAddr;
    p.savedLen = 4;
    p.retOnly = true;
    memcpy(p.saved, reinterpret_cast<void*>(targetAddr), 4);

    uint32_t insn = kRet;
    memcpy(reinterpret_cast<void*>(targetAddr), &insn, 4);
    sys_icache_invalidate(reinterpret_cast<void*>(targetAddr), 4);
    p.installed = true;
    return true;
}

void RemovePatch(Patch& p) {
    if (!p.installed) return;
    if (MakeWritable(reinterpret_cast<void*>(p.addr), p.savedLen)) {
        memcpy(reinterpret_cast<void*>(p.addr), p.saved, p.savedLen);
        sys_icache_invalidate(reinterpret_cast<void*>(p.addr), p.savedLen);
    }
    p.installed = false;
}

} // namespace cf
