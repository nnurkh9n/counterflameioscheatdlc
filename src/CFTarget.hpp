// CFTarget.hpp - single source of truth for build-specific data.
//
// Target : CounterFlame 1.4.1 (build 7), bundle com.ScarletWork.CounterFlame
// Runtime: Unity IL2CPP, metadata v31, thin arm64, UnityFramework image
// Evidence: App Store ipa decrypted (LC_ENCRYPTION_INFO_64 cryptid = 0),
//           offsets produced by Il2CppDumper v6.7.46 against
//           Data/Managed/Metadata/global-metadata.dat + UnityFramework.
//
// Every address below is a file offset / RVA inside UnityFramework
// (__TEXT starts at vmaddr 0, so RVA == file offset). Runtime address is
// unityframework_base + RVA. These values are valid for this build only;
// a new build needs a new dump and a new table.

#pragma once

#include <cstdint>

namespace cf {

struct Target {
    // ---- build identity -------------------------------------------------
    static constexpr const char* kTitle       = "CounterFlame";
    static constexpr const char* kBundleId    = "com.ScarletWork.CounterFlame";
    static constexpr const char* kVersion     = "1.4.1";
    static constexpr const char* kBuildNumber = "7";
    static constexpr const char* kImage       = "UnityFramework";
    static constexpr uint32_t    kMetadataVersion = 31;

    static constexpr uintptr_t kCodeRegistration     = 0x038B7478;
    static constexpr uintptr_t kMetadataRegistration = 0x039B23E0;

    // ---- game methods ---------------------------------------------------
    static constexpr uintptr_t PlayerController_Awake            = 0x163615C;
    static constexpr uintptr_t PlayerController_ApplyRenderVis   = 0x163C060;
    static constexpr uintptr_t PlayerController_SetOccluded      = 0x162EF74;
    static constexpr uintptr_t PlayerController_get_Health       = 0x1634EE0;
    static constexpr uintptr_t PlayerController_get_Player       = 0x1634ED0;
    static constexpr uintptr_t PlayerController_get_IsDeath      = 0x1634EC0;
    static constexpr uintptr_t PhotonPlayer_get_NickName         = 0x260CCE8;
    static constexpr uintptr_t PlayerAiming_Start                = 0x16E7F60;
    static constexpr uintptr_t PlayerAiming_Update               = 0x16E7F84; // reference only
    static constexpr uintptr_t PlayerCulling_OnEnable            = 0x162D528;
    static constexpr uintptr_t PlayerCulling_OnDisable           = 0x162D60C;
    static constexpr uintptr_t PlayerHull_Awake                  = 0x15533C8;
    static constexpr uintptr_t PlayerHull_OnEnable               = 0x15536A8;
    static constexpr uintptr_t PlayerHull_OnDisable              = 0x155386C;
    static constexpr uintptr_t TournamentWallHack_SetOnOutline   = 0x14E5B00;
    static constexpr uintptr_t TournamentWallHack_SetOff         = 0x14E5D24;
    static constexpr uintptr_t WeaponMaterialManager_Show        = 0x150F718;

    // ---- engine methods -------------------------------------------------
    static constexpr uintptr_t Camera_get_main                   = 0x2D0F77C;
    static constexpr uintptr_t Camera_WorldToScreenPoint         = 0x2D0F5B0;
    static constexpr uintptr_t Camera_get_pixelWidth             = 0x2D0EEAC;
    static constexpr uintptr_t Camera_get_pixelHeight            = 0x2D0EEEC;
    static constexpr uintptr_t Component_get_transform           = 0x2D45EA0;
    static constexpr uintptr_t Component_get_gameObject          = 0x2D45EE0;
    static constexpr uintptr_t Transform_get_position            = 0x2D5055C;
    static constexpr uintptr_t Transform_get_parent              = 0x2D5041C;
    static constexpr uintptr_t Transform_TransformPoint          = 0x2D51E8C;
    static constexpr uintptr_t Transform_set_eulerAngles         = 0x2D507E4;
    static constexpr uintptr_t BoxCollider_get_center            = 0x2D96D74;
    static constexpr uintptr_t BoxCollider_get_size              = 0x2D96ECC;
    static constexpr uintptr_t PhotonView_get_IsMine             = 0x266A290;

    // ---- field offsets (bytes, from the same dump) ----------------------
    struct Off {
        // UnityEngine.Object
        static constexpr unsigned Object_cachedPtr          = 0x10;
        // System.String
        static constexpr unsigned String_length              = 0x10;
        static constexpr unsigned String_chars               = 0x14;
        // PlayerController
        static constexpr unsigned PC_fpsCamera               = 0x28;
        static constexpr unsigned PC_mainCamera              = 0x30;
        static constexpr unsigned PC_mainCameraHolder        = 0x38;
        static constexpr unsigned PC_movementController      = 0x40;
        static constexpr unsigned PC_photonView              = 0x80;
        static constexpr unsigned PC_hiddenMask              = 0xC4;
        // PlayerAiming
        static constexpr unsigned Aim_bodyTransform          = 0x18;
        static constexpr unsigned Aim_sensitivityMultiplier  = 0x20;
        static constexpr unsigned Aim_horizontalSensitivity  = 0x24;
        static constexpr unsigned Aim_verticalSensitivity    = 0x28;
        static constexpr unsigned Aim_minYRotation           = 0x2C;
        static constexpr unsigned Aim_maxYRotation           = 0x30;
        static constexpr unsigned Aim_realRotation           = 0x34; // x=pitch, y=yaw, z=roll (degrees)
        // PlayerCulling
        static constexpr unsigned Cull_controller            = 0x18;
        static constexpr unsigned Cull_wallHacks             = 0x40;
        static constexpr unsigned Cull_occluded              = 0x48;
        // PlayerHull
        static constexpr unsigned Hull_box                   = 0x18;
        static constexpr unsigned Hull_ducked                = 0x28;
        static constexpr unsigned Hull_team                  = 0x30;
        // TournamentWallHack
        static constexpr unsigned WH_renderers               = 0x28;
        static constexpr unsigned WH_isEnabled               = 0x30;
        // WeaponMaterial
        static constexpr unsigned WM_weaponPath              = 0x10;
        static constexpr unsigned WM_skinId                  = 0x18;
        static constexpr unsigned WM_stickers                = 0x20;
    };
};

// Convenience alias: the build table is used everywhere as cf::T.
using T = Target;
using Off = Target::Off;

} // namespace cf
