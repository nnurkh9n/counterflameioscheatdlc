// CFMain.mm - dylib entry.
//
// Order matters:
//   1. verify the app identity (refuse to touch another bundle or build)
//   2. install lifecycle redirects (instance discovery)
//   3. install feature hooks
//   4. start the display-link driver (per-frame features)
//   5. present the panel

#import <Foundation/Foundation.h>

#include <cstdlib>

#include "CFConfig.hpp"
#include "CFRuntime.hpp"
#include "CFRegistry.hpp"
#include "CFFeatures.hpp"
#include "CFMenu.hpp"

using namespace cf;

static void Bootstrap() {
    LoadConfig();

    if (!Base()) {
        Log("[init] UnityFramework image not present, abort");
        return;
    }
    if (!IdentityMatches()) {
        Log("[init] identity mismatch, refusing to install hooks");
        return;
    }
    if (getenv("CF_DISABLE")) {
        Log("[init] CF_DISABLE set, abort");
        return;
    }

    int lifecycle = InstallRegistryHooks();
    Features::InstallHooks();

    if (Cfg().wallhack)    Features::SetWallhack(true);
    if (Cfg().noCulling)   Features::SetNoCulling(true);
    if (Cfg().skinChanger) Features::SetSkinChanger(true);

    StartFrameDriver();
    if (Cfg().showMenu) PresentMenu();

    Log("[init] done: lifecycle=%d wh=%d aim=%d skins=%d", lifecycle,
        (int)Cfg().wallhack, (int)Cfg().aimAssist, (int)Cfg().skinChanger);
}

__attribute__((constructor))
static void CFEntry() {
    @autoreleasepool {
        Log("[init] loaded, waiting for Unity to start");
        // Unity is not initialised yet at constructor time; give the app two
        // seconds and a couple of retries before resolving the image.
        dispatch_async(dispatch_get_main_queue(), ^{
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                @try {
                    Bootstrap();
                } @catch (NSException* e) {
                    Log("[init] exception: %s", e.reason.UTF8String ?: "?");
                }
            });
        });
    }
}
