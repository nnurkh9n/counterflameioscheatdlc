// CFFeatures.hpp - one snapshot per tick, several consumers.
//
// Snapshot is built once, validated, then handed to the visual layer, the aim
// assist and the skin override. No feature reads game memory on its own.

#pragma once

#include <cstdint>
#include <string>
#include <vector>

#include "CFRuntime.hpp"

namespace cf {

struct Entity {
    void*       hull = nullptr;
    void*       controller = nullptr;
    void*       box = nullptr;
    void*       transform = nullptr;
    Vec3        boxSize{0, 0, 0};
    Vec3        feet{0, 0, 0};
    Vec3        chest{0, 0, 0};
    Vec3        head{0, 0, 0};
    float       distance = 0.0f;
    int         health = -1;
    bool        dead = false;
    bool        isLocal = false;
    std::string team;
    std::string nick;
};

// screen-space output of the visual layer
struct EspItem {
    float       x = 0, y = 0, w = 0, h = 0;
    float       health = 0.0f;   // 0..1, <0 = unknown
    float       distance = 0.0f;
    bool        friendly = false;
    bool        visible = false; // inside the viewport
    std::string name;
};

struct Snapshot {
    bool  valid = false;
    double time = 0.0;
    void* camera = nullptr;
    void* camTransform = nullptr;
    Vec3  camPos{0, 0, 0};
    int   width = 0;
    int   height = 0;
    void* localController = nullptr;
    void* localAiming = nullptr;
    std::string localTeam;
    std::vector<Entity> entities;
};

Snapshot& Snap();
void BuildSnapshot();
const std::vector<EspItem>& EspItems();

struct Features {
    static bool InstallHooks();       // identity gate + base log
    static void Tick();               // called from the display link
    static void SetWallhack(bool on); // outline through geometry
    static void SetNoCulling(bool on);
    static void SetSkinChanger(bool on);
    static void ReapplyWallhack();
};

} // namespace cf
