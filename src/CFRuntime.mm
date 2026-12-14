#include "CFRuntime.hpp"
#include "CFTarget.hpp"
#import <Foundation/Foundation.h>
#import <os/log.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <cstdarg>
#include <cstdio>
#include <cmath>
#include <cstring>
#include <mutex>
#include <unordered_map>

namespace cf {

static uintptr_t gBase = 0;
static bool      gBaseResolved = false;

uintptr_t Base() {
    if (gBaseResolved) return gBase;
    gBaseResolved = true;
    for (uint32_t i = 0; i < _dyld_image_count(); ++i) {
        const char* name = _dyld_get_image_name(i);
        if (!name) continue;
        if (strstr(name, T::kImage) && strstr(name, ".framework")) {
            gBase = reinterpret_cast<uintptr_t>(_dyld_get_image_header(i));
            break;
        }
    }
    return gBase;
}

bool IdentityMatches() {
    NSBundle* b = [NSBundle mainBundle];
    NSString* bundleId = [b bundleIdentifier];
    NSString* version  = [b objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    NSString* build    = [b objectForInfoDictionaryKey:@"CFBundleVersion"];
    NSArray<NSString*>* parts = bundleId ? [bundleId componentsSeparatedByString:@"."] : nil;
    BOOL ok = parts && [parts containsObject:@"CounterFlame"] &&
              version && [version isEqualToString:@(T::kVersion)];
    Log("[identity] %s %s (%s) matches=%d base=%p",
        bundleId.UTF8String ?: "?", version.UTF8String ?: "?", build.UTF8String ?: "?",
        (int)ok, (void*)Base());
    return ok;
}

void Log(const char* fmt, ...) {
    char buf[1024];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
    os_log(OS_LOG_DEFAULT, "[CF] %{public}s", buf);
}

void LogOnce(int key, const char* fmt, ...) {
    static std::mutex m;
    static std::unordered_map<int, char> seen;
    std::lock_guard<std::mutex> lock(m);
    if (seen.count(key)) return;
    seen[key] = 1;
    char buf[1024];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
    os_log(OS_LOG_DEFAULT, "[CF] %{public}s", buf);
}

// ---- engine calls -------------------------------------------------------

void* GetTransform(void* component) {
    if (!Alive(component)) return nullptr;
    auto f = Fn<void* (*)(void*)>(T::Component_get_transform);
    return f(component);
}

void* GetGameObject(void* component) {
    if (!Alive(component)) return nullptr;
    auto f = Fn<void* (*)(void*)>(T::Component_get_gameObject);
    return f(component);
}

void* GetParent(void* transform) {
    if (!Alive(transform)) return nullptr;
    auto f = Fn<void* (*)(void*)>(T::Transform_get_parent);
    return f(transform);
}

Vec3 GetPosition(void* transform) {
    if (!Alive(transform)) return Vec3{0, 0, 0};
    auto f = Fn<Vec3 (*)(void*)>(T::Transform_get_position);
    return f(transform);
}

Vec3 TransformPoint(void* transform, Vec3 local) {
    if (!Alive(transform)) return local;
    auto f = Fn<Vec3 (*)(void*, Vec3)>(T::Transform_TransformPoint);
    return f(transform, local);
}

void SetEulerAngles(void* transform, Vec3 euler) {
    if (!Alive(transform)) return;
    auto f = Fn<void (*)(void*, Vec3)>(T::Transform_set_eulerAngles);
    f(transform, euler);
}

Vec3 BoxCenter(void* box) {
    if (!Alive(box)) return Vec3{0, 0, 0};
    auto f = Fn<Vec3 (*)(void*)>(T::BoxCollider_get_center);
    return f(box);
}

Vec3 BoxSize(void* box) {
    if (!Alive(box)) return Vec3{0, 0, 0};
    auto f = Fn<Vec3 (*)(void*)>(T::BoxCollider_get_size);
    return f(box);
}

void* CameraMain() {
    auto f = Fn<void* (*)(void)>(T::Camera_get_main);
    return f();
}

int CameraPixelWidth(void* camera) {
    if (!Alive(camera)) return 0;
    auto f = Fn<int (*)(void*)>(T::Camera_get_pixelWidth);
    return f(camera);
}

int CameraPixelHeight(void* camera) {
    if (!Alive(camera)) return 0;
    auto f = Fn<int (*)(void*)>(T::Camera_get_pixelHeight);
    return f(camera);
}

Vec3 WorldToScreenPoint(void* camera, Vec3 world) {
    if (!Alive(camera)) return Vec3{0, 0, -1};
    auto f = Fn<Vec3 (*)(void*, Vec3)>(T::Camera_WorldToScreenPoint);
    return f(camera, world);
}

bool PhotonViewIsMine(void* view) {
    if (!Alive(view)) return false;
    auto f = Fn<bool (*)(void*)>(T::PhotonView_get_IsMine);
    return f(view);
}

int ControllerHealth(void* controller) {
    if (!Alive(controller)) return -1;
    auto f = Fn<int (*)(void*)>(T::PlayerController_get_Health);
    return f(controller);
}

bool ControllerDead(void* controller) {
    if (!Alive(controller)) return true;
    auto f = Fn<bool (*)(void*)>(T::PlayerController_get_IsDeath);
    return f(controller);
}

std::string ControllerNick(void* controller) {
    if (!Alive(controller)) return {};
    auto getPlayer = Fn<void* (*)(void*)>(T::PlayerController_get_Player);
    void* player = getPlayer(controller);
    if (!Alive(player)) return {};
    auto getNick = Fn<void* (*)(void*)>(T::PhotonPlayer_get_NickName);
    return ReadManagedString(getNick(player));
}

// ---- managed strings ----------------------------------------------------

std::string ReadManagedString(void* str) {
    if (!Alive(str)) return "(null)";
    int32_t len = *reinterpret_cast<int32_t*>(reinterpret_cast<char*>(str) + Off::String_length);
    if (len < 0 || len > 512) return "(bad-len)";
    const uint16_t* chars = reinterpret_cast<const uint16_t*>(
        reinterpret_cast<char*>(str) + Off::String_chars);
    std::string out;
    out.reserve(static_cast<size_t>(len));
    for (int32_t i = 0; i < len; ++i) {
        uint16_t c = chars[i];
        out.push_back(c < 0x80 ? static_cast<char>(c) : '?');
    }
    return out;
}

void* MakeManagedString(const char* utf8, void* shape) {
    if (!utf8 || !Alive(shape)) return nullptr;

    static std::mutex m;
    static std::unordered_map<std::string, void*> cache;
    std::lock_guard<std::mutex> lock(m);

    auto it = cache.find(utf8);
    if (it != cache.end()) return it->second;

    size_t len = strlen(utf8);
    if (len > 90) len = 90;

    size_t bytes = Off::String_chars + (len + 1) * 2;
    bytes = (bytes + 15) & ~static_cast<size_t>(15);
    void* buf = calloc(1, bytes);
    if (!buf) return nullptr;

    // Copy the class pointer from a live string so the object presents the
    // same System.String type the runtime already knows.
    *reinterpret_cast<void**>(buf) = *reinterpret_cast<void**>(shape);

    *reinterpret_cast<int32_t*>(reinterpret_cast<char*>(buf) + Off::String_length) =
        static_cast<int32_t>(len);

    uint16_t* chars = reinterpret_cast<uint16_t*>(
        reinterpret_cast<char*>(buf) + Off::String_chars);
    for (size_t i = 0; i < len; ++i) chars[i] = static_cast<uint8_t>(utf8[i]);
    chars[len] = 0;

    cache[utf8] = buf;
    Log("[string] built managed string \"%s\" at %p", utf8, buf);
    return buf;
}

// ---- misc ---------------------------------------------------------------

float AngleDelta(float target, float current) {
    float d = fmodf(target - current, 360.0f);
    if (d > 180.0f)  d -= 360.0f;
    if (d < -180.0f) d += 360.0f;
    return d;
}

float ClampF(float v, float lo, float hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

float Dist(const Vec3& a, const Vec3& b) {
    float dx = a.x - b.x, dy = a.y - b.y, dz = a.z - b.z;
    return sqrtf(dx * dx + dy * dy + dz * dz);
}

} // namespace cf
