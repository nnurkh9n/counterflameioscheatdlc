#include "CFConfig.hpp"
#include "CFRuntime.hpp"

#import <Foundation/Foundation.h>
#include <cstring>

namespace cf {

const Palette kPalettes[] = {
    {"Red", 1.00f, 0.16f, 0.16f}, {"Orange", 1.00f, 0.52f, 0.10f},
    {"Green", 0.20f, 1.00f, 0.35f}, {"Cyan", 0.15f, 0.85f, 1.00f},
    {"Blue", 0.25f, 0.45f, 1.00f}, {"Purple", 0.70f, 0.35f, 1.00f},
    {"Pink", 1.00f, 0.35f, 0.75f}, {"White", 1.00f, 1.00f, 1.00f},
    {"Yellow", 1.00f, 0.92f, 0.20f},
};
const int kPaletteCount = sizeof(kPalettes) / sizeof(kPalettes[0]);

void PaletteColor(int index, float outRGBA[4]) {
    if (index < 0 || index >= kPaletteCount) index = 0;
    outRGBA[0] = kPalettes[index].r; outRGBA[1] = kPalettes[index].g;
    outRGBA[2] = kPalettes[index].b; outRGBA[3] = 1.0f;
}
const char* PaletteName(int index) {
    if (index < 0 || index >= kPaletteCount) index = 0;
    return kPalettes[index].name;
}

Config& Cfg() { static Config c; return c; }

// ---- generated persistence tables ---------------------------------------
template <typename T> struct Field { const char* key; T Config::*at; };

#define CF_TBL_B(name, key, def) {key, &Config::name},
#define CF_TBL_F(name, key, def) {key, &Config::name},
#define CF_TBL_I(name, key, def) {key, &Config::name},
static const Field<bool>  kBools[]  = { CF_BOOL_FIELDS(CF_TBL_B) };
static const Field<float> kFloats[] = { CF_FLOAT_FIELDS(CF_TBL_F) };
static const Field<int>   kInts[]   = { CF_INT_FIELDS(CF_TBL_I) };
#undef CF_TBL_B
#undef CF_TBL_F
#undef CF_TBL_I

static const char* kStrings[] = {
    "skinId", "invWeaponId", "invKnifeId", "invGlovesId",
    "identityName", "identityTag", "killSayText", "deathSayText",
};
static char* StringAt(Config& c, int i) {
    switch (i) {
        case 0: return c.skinId;      case 1: return c.invWeaponId;
        case 2: return c.invKnifeId;  case 3: return c.invGlovesId;
        case 4: return c.identityName;case 5: return c.identityTag;
        case 6: return c.killSayText; case 7: return c.deathSayText;
    }
    return c.skinId;
}

static NSUserDefaults* UD() { return [NSUserDefaults standardUserDefaults]; }

static void WriteTo(NSMutableDictionary* d) {
    Config& c = Cfg();
    for (const auto& f : kBools)  d[@(f.key)] = @((c.*f.at));
    for (const auto& f : kFloats) d[@(f.key)] = @((c.*f.at));
    for (const auto& f : kInts)   d[@(f.key)] = @((c.*f.at));
    for (int i = 0; i < 8; ++i) {
        NSString* k = @(kStrings[i]);
        id v = d[k];
        d[k] = @(StringAt(c, i) ?: "");
        (void)v;
    }
}

static void ReadFrom(NSDictionary* d) {
    if (!d) return;
    Config& c = Cfg();
    for (const auto& f : kBools) {
        id v = d[@(f.key)];
        if (v) c.*f.at = [v boolValue];
    }
    for (const auto& f : kFloats) {
        id v = d[@(f.key)];
        if (v) c.*f.at = [v floatValue];
    }
    for (const auto& f : kInts) {
        id v = d[@(f.key)];
        if (v) c.*f.at = [v intValue];
    }
    for (int i = 0; i < 8; ++i) {
        id v = d[@(kStrings[i])];
        if ([v isKindOfClass:[NSString class]]) {
            strncpy(StringAt(c, i), [v UTF8String],
                    (i == 0 || (i >= 1 && i <= 3)) ? 63 : ((i == 4) ? 47 : ((i == 5) ? 31 : 95)));
        }
    }
}

void LoadConfig() {
    NSDictionary* root = [UD() dictionaryForKey:@"cf.state"];
    ReadFrom(root);
    if (root) Log("[config] state restored (skin=%s)", Cfg().skinId);
    else      Log("[config] no saved state, defaults");
}

void SaveConfig() {
    NSMutableDictionary* d = [NSMutableDictionary dictionary];
    WriteTo(d);
    [UD() setObject:d forKey:@"cf.state"];
    [UD() synchronize];
}

void SaveUi() { SaveConfig(); }

void SetSkinId(const char* id) {
    if (!id) return;
    strncpy(Cfg().skinId, id, sizeof(Cfg().skinId) - 1);
    Cfg().skinId[sizeof(Cfg().skinId) - 1] = 0;
}

void ResetDefaults() {
    Config fresh;
    char keepSkin[64];
    strncpy(keepSkin, Cfg().skinId, sizeof(keepSkin));
    Cfg() = fresh;
    strncpy(Cfg().skinId, keepSkin, sizeof(Cfg().skinId));
    SaveConfig();
    Log("[config] defaults restored");
}

void SaveNamedConfig(const std::string& name) {
    if (name.empty()) return;
    NSMutableDictionary* all = [NSMutableDictionary dictionaryWithDictionary:
                                ([UD() dictionaryForKey:@"cf.presets"] ?: @{})];
    NSMutableDictionary* d = [NSMutableDictionary dictionary];
    WriteTo(d);
    all[@(name.c_str())] = d;
    [UD() setObject:all forKey:@"cf.presets"];
    [UD() synchronize];
    Log("[config] preset \"%s\" saved", name.c_str());
}

bool LoadNamedConfig(const std::string& name) {
    NSDictionary* all = [UD() dictionaryForKey:@"cf.presets"];
    NSDictionary* d = all[@(name.c_str())];
    if (!d) return false;
    ReadFrom(d);
    SaveConfig();
    Log("[config] preset \"%s\" loaded", name.c_str());
    return true;
}

void DeleteNamedConfig(const std::string& name) {
    NSMutableDictionary* all = [NSMutableDictionary dictionaryWithDictionary:
                                ([UD() dictionaryForKey:@"cf.presets"] ?: @{})];
    [all removeObjectForKey:@(name.c_str())];
    [UD() setObject:all forKey:@"cf.presets"];
    [UD() synchronize];
}

std::vector<std::string> ListNamedConfigs() {
    std::vector<std::string> out;
    NSDictionary* all = [UD() dictionaryForKey:@"cf.presets"];
    for (NSString* key in all.allKeys) out.push_back(key.UTF8String);
    return out;
}

} // namespace cf
