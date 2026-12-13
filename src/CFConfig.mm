#include "CFConfig.hpp"
#include "CFRuntime.hpp"

#import <Foundation/Foundation.h>
#include <cstring>

namespace cf {

const Palette kPalettes[] = {
    {"Red",      1.00f, 0.16f, 0.16f},
    {"Orange",   1.00f, 0.52f, 0.10f},
    {"Green",    0.20f, 1.00f, 0.35f},
    {"Cyan",     0.15f, 0.85f, 1.00f},
    {"Blue",     0.25f, 0.45f, 1.00f},
    {"Purple",   0.70f, 0.35f, 1.00f},
    {"Pink",     1.00f, 0.35f, 0.75f},
    {"White",    1.00f, 1.00f, 1.00f},
    {"Yellow",   1.00f, 0.92f, 0.20f},
};
const int kPaletteCount = static_cast<int>(sizeof(kPalettes) / sizeof(kPalettes[0]));

void PaletteColor(int index, float outRGBA[4]) {
    if (index < 0 || index >= kPaletteCount) index = 0;
    outRGBA[0] = kPalettes[index].r;
    outRGBA[1] = kPalettes[index].g;
    outRGBA[2] = kPalettes[index].b;
    outRGBA[3] = 1.0f;
}

const char* PaletteName(int index) {
    if (index < 0 || index >= kPaletteCount) index = 0;
    return kPalettes[index].name;
}

Config& Cfg() {
    static Config c;
    return c;
}

// ---------------------------------------------------------------- persistence

static NSUserDefaults* UD() { return [NSUserDefaults standardUserDefaults]; }

static void WriteTo(NSMutableDictionary* d) {
    Config& c = Cfg();
    d[@"wallhack"]  = @(c.wallhack);
    d[@"noCulling"] = @(c.noCulling);
    d[@"aim"]       = @(c.aimAssist);
    d[@"aimPart"]   = @(c.aimPart);
    d[@"fov"]       = @(c.aimFovPx);
    d[@"gain"]      = @(c.aimGain);
    d[@"maxDeg"]    = @(c.aimMaxDegPerTick);
    d[@"ignoreTeam"]= @(c.aimIgnoreTeammates);
    d[@"head"]      = @(c.headHeight);
    d[@"headBias"]  = @(c.aimHeadBias);
    d[@"espBox"]    = @(c.espBox);
    d[@"espHealth"] = @(c.espHealth);
    d[@"espName"]   = @(c.espName);
    d[@"espDist"]   = @(c.espDistance);
    d[@"espTeam"]   = @(c.espTeamCheck);
    d[@"espMax"]    = @(c.espMaxDistance);
    d[@"colEnemy"]  = @(c.colorEnemy);
    d[@"colTeam"]   = @(c.colorTeam);
    d[@"skins"]     = @(c.skinChanger);
    d[@"skinId"]    = @(c.skinId);
    d[@"tickMs"]    = @(c.tickMs);
    d[@"whRefresh"] = @(c.whRefreshSec);
    d[@"fabSize"]   = @(c.fabSize);
    d[@"fabX"]      = @(c.fabX);
    d[@"fabY"]      = @(c.fabY);
    d[@"fabHidden"] = @(c.fabHidden);
    d[@"menu"]      = @(c.showMenu);
}

static void ReadFrom(NSDictionary* d) {
    Config& c = Cfg();
    if (!d) return;
    if (d[@"wallhack"])   c.wallhack = [d[@"wallhack"] boolValue];
    if (d[@"noCulling"])  c.noCulling = [d[@"noCulling"] boolValue];
    if (d[@"aim"])        c.aimAssist = [d[@"aim"] boolValue];
    if (d[@"aimPart"])    c.aimPart = [d[@"aimPart"] intValue];
    if (d[@"fov"])        c.aimFovPx = [d[@"fov"] floatValue];
    if (d[@"gain"])       c.aimGain = [d[@"gain"] floatValue];
    if (d[@"maxDeg"])     c.aimMaxDegPerTick = [d[@"maxDeg"] floatValue];
    if (d[@"ignoreTeam"]) c.aimIgnoreTeammates = [d[@"ignoreTeam"] boolValue];
    if (d[@"head"])       c.headHeight = [d[@"head"] floatValue];
    if (d[@"headBias"])   c.aimHeadBias = [d[@"headBias"] floatValue];
    if (d[@"espBox"])     c.espBox = [d[@"espBox"] boolValue];
    if (d[@"espHealth"])  c.espHealth = [d[@"espHealth"] boolValue];
    if (d[@"espName"])    c.espName = [d[@"espName"] boolValue];
    if (d[@"espDist"])    c.espDistance = [d[@"espDist"] boolValue];
    if (d[@"espTeam"])    c.espTeamCheck = [d[@"espTeam"] boolValue];
    if (d[@"espMax"])     c.espMaxDistance = [d[@"espMax"] floatValue];
    if (d[@"colEnemy"])   c.colorEnemy = [d[@"colEnemy"] intValue];
    if (d[@"colTeam"])    c.colorTeam = [d[@"colTeam"] intValue];
    if (d[@"skins"])      c.skinChanger = [d[@"skins"] boolValue];
    if (d[@"skinId"])     SetSkinId([d[@"skinId"] UTF8String]);
    if (d[@"tickMs"])     c.tickMs = [d[@"tickMs"] intValue];
    if (d[@"whRefresh"])  c.whRefreshSec = [d[@"whRefresh"] floatValue];
    if (d[@"fabSize"])    c.fabSize = [d[@"fabSize"] intValue];
    if (d[@"fabX"])       c.fabX = [d[@"fabX"] floatValue];
    if (d[@"fabY"])       c.fabY = [d[@"fabY"] floatValue];
    if (d[@"fabHidden"])  c.fabHidden = [d[@"fabHidden"] boolValue];
    if (d[@"menu"])       c.showMenu = [d[@"menu"] boolValue];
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

// ---------------------------------------------------------------- named presets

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
