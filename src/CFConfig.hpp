// CFConfig.hpp - feature switches, tuning and named presets.
//
// Everything is off by default. Values are conservative starting points, not
// claims about the target.

#pragma once

#include <cstring>
#include <string>
#include <vector>

namespace cf {

struct Palette {
    const char* name;
    float r, g, b;
};

extern const Palette kPalettes[];
extern const int     kPaletteCount;
void PaletteColor(int index, float outRGBA[4]);
const char* PaletteName(int index);

enum AimPart { AimHead = 0, AimChest = 1 };

struct Config {
    // ---- master switches ----
    bool  wallhack     = false;   // tournament outline through geometry
    bool  noCulling    = false;   // nothing may hide a player renderer
    bool  aimAssist    = false;
    bool  skinChanger  = false;
    bool  showMenu     = true;

    // ---- aim ----
    int   aimPart           = AimHead;
    float aimFovPx          = 140.0f;
    float aimGain           = 0.30f;
    float aimMaxDegPerTick  = 6.0f;
    bool  aimIgnoreTeammates = true;
    float headHeight        = 1.62f;
    float aimHeadBias       = 0.00f;

    // ---- visuals ----
    bool  espBox        = false;
    bool  espHealth     = false;
    bool  espName       = false;
    bool  espDistance   = false;
    bool  espTeamCheck  = false;   // draw teammates too when false
    float espMaxDistance = 250.0f;
    int   colorEnemy    = 0;       // palette index
    int   colorTeam     = 2;

    // ---- skins ----
    char  skinId[64]    = "ak47_asiimov";

    // ---- ui ----
    int   fabSize       = 56;
    float fabX          = -1.0f;   // <0 = default position
    float fabY          = -1.0f;
    bool  fabHidden     = false;

    // ---- runtime ----
    int   tickMs        = 4;
    float whRefreshSec  = 0.35f;
    bool  verbose       = true;
    bool  dumpOnce      = true;
};

Config& Cfg();

void LoadConfig();
void SaveConfig();
void SetSkinId(const char* id);
void ResetDefaults();

// named presets (Configs tab)
void                          SaveNamedConfig(const std::string& name);
bool                          LoadNamedConfig(const std::string& name);
void                          DeleteNamedConfig(const std::string& name);
std::vector<std::string>      ListNamedConfigs();
void                          SaveUi();

} // namespace cf
