// CFRuntime.hpp - thin layer over the Unity/IL2CPP runtime of this build.
//
// No il2cpp_* API is exported by this image (checked: 0 of 9628 dynamic
// symbols), so resolution is address based and everything is validated at
// run time against the image base and the app identity.

#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace cf {

struct Vec3 { float x, y, z; };
struct Vec4 { float x, y, z, w; };

// ---- image base ---------------------------------------------------------

// Returns the slide base of UnityFramework, or 0 if the image is absent.
uintptr_t Base();
bool      IdentityMatches();   // bundle id / version / build number check
void      Log(const char* fmt, ...) __attribute__((format(printf, 1, 2)));
void      LogOnce(int key, const char* fmt, ...) __attribute__((format(printf, 2, 3)));

template <class F>
inline F Fn(uintptr_t rva) {
    return reinterpret_cast<F>(Base() + rva);
}

// ---- Unity object helpers ----------------------------------------------

// UnityEngine.Object keeps its native pointer at +0x10. Destroyed objects
// keep their managed shell, so this is the lifetime gate used everywhere.
inline bool Alive(void* obj) {
    return obj && *reinterpret_cast<void**>(reinterpret_cast<char*>(obj) + 0x10) != nullptr;
}

inline void* FieldPtr(void* obj, unsigned off) {
    return *reinterpret_cast<void**>(reinterpret_cast<char*>(obj) + off);
}
inline int32_t FieldI32(void* obj, unsigned off) {
    return *reinterpret_cast<int32_t*>(reinterpret_cast<char*>(obj) + off);
}
inline float FieldF32(void* obj, unsigned off) {
    return *reinterpret_cast<float*>(reinterpret_cast<char*>(obj) + off);
}
inline void StorePtr(void* obj, unsigned off, void* v) {
    *reinterpret_cast<void**>(reinterpret_cast<char*>(obj) + off) = v;
}

// ---- engine calls (address based) --------------------------------------

void*   GetTransform(void* component);void*   GetGameObject(void* component);
void*   GetParent(void* transform);
Vec3    GetPosition(void* transform);
Vec3    TransformPoint(void* transform, Vec3 local);
void    SetEulerAngles(void* transform, Vec3 euler);
Vec3    BoxCenter(void* boxCollider);
Vec3    BoxSize(void* boxCollider);
void*   CameraMain();
int     CameraPixelWidth(void* camera);
int     CameraPixelHeight(void* camera);
Vec3    WorldToScreenPoint(void* camera, Vec3 world);
bool    PhotonViewIsMine(void* photonView);

// player state used by the ESP layer
int         ControllerHealth(void* controller);   // 0..100, -1 when unknown
bool        ControllerDead(void* controller);
std::string ControllerNick(void* controller);     // Photon Player.NickName

// ---- managed strings ----------------------------------------------------

// Returns UTF-8 copy of a managed System.String ("(null)" when invalid).
std::string ReadManagedString(void* str);

// Builds a managed System.String with the class pointer copied from
// `shape`. The buffer is permanent (never freed, never moved) and reused per
// distinct content. Layout from the dump: klass@0x0, monitor@0x8,
// length@0x10 (int32), chars@0x14 (UTF-16).
//
// INFERRED: the IL2CPP GC here is a non-moving Boehm collector; a string
// allocated outside its heap is safe as long as the storage stays alive.
// Not verified on device yet - see README verification section.
void* MakeManagedString(const char* utf8, void* shape);

// ---- misc --------------------------------------------------------------

float AngleDelta(float target, float current);   // wrapped to (-180, 180]
float ClampF(float v, float lo, float hi);
float Dist(const Vec3& a, const Vec3& b);

} // namespace cf
