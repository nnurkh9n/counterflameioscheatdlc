// CFRegistry.hpp - instance discovery without il2cpp exports.
//
// The image exports no il2cpp_* symbols, so classes cannot be looked up by
// name. Instead each lifecycle method we need is redirected once: the hook
// records `this` (with its class pointer and a liveness/generation check) and
// then runs the original code unchanged.

#pragma once

#include <cstdint>
#include <vector>

namespace cf {

struct Entry {
    void*  obj = nullptr;
    void*  klass = nullptr;
    double seenAt = 0;
};

class Table {
public:
    explicit Table(size_t cap = 96) : cap_(cap) {}

    void Add(void* obj);
    void Remove(void* obj);
    size_t Prune();          // drops dead or reused objects, returns live count
    void* At(size_t i) const { return items_[i].obj; }
    size_t Size() const { return items_.size(); }
    const std::vector<Entry>& Items() const { return items_; }
    bool Contains(void* obj) const;

private:
    std::vector<Entry> items_;
    size_t cap_;
};

struct Registry {
    Table controllers;
    Table aimings;
    Table cullings;
    Table hulls;
    Table materialManagers;

    // resolved once per tick
    void* localController = nullptr;
    void* localAiming = nullptr;
    void* localHull = nullptr;

    void  Reset();
    void  PruneAll();
    void* ResolveLocalController();
    void* ResolveLocalAiming();
    void* ResolveLocalHull();
};

Registry& Reg();

// installs every lifecycle redirect; returns number installed
int InstallRegistryHooks();

// hierarchy helper: is `transform` inside `root`?
bool IsUnder(void* transform, void* root);

} // namespace cf
