# CounterFlame 1.4.1 iOS — wallhack / aim assist / skin override

Dylib control layer for the decrypted App Store ipa in this folder.

```
build id      CounterFlame 1.4.1 (build 7)
bundle        com.ScarletWork.CounterFlame
minimum iOS   15.0 (SDK 26.1), thin arm64
ipa           CounterFlame-1.4.1-c7-ios.ipa  (1746 MiB)
flash status  decrypted — UnityFramework LC_ENCRYPTION_INFO_64 cryptid = 0
runtime       Unity IL2CPP, metadata v31, CodeRegistration 0x38B7478,
              MetadataRegistration 0x39B23E0
networking    Photon PUN; skins replicate with a PunRPC (WeaponMaterialManager.LoadMaterial)
assets        Addressables 1.19.19, 294 weapon skins bundled locally in
              Data/Raw/aa/iOS (id form: ak47_asiimov, awp_atheris, glock_fade, …)
il2cpp API    0 of 9628 dynamic symbols exported → address-based resolution
```

Everything in `src/CFTarget.hpp` is build-specific and comes from
`dump/dump.cs` (Il2CppDumper 6.7.46 over `Data/Managed/Metadata/global-metadata.dat`
+ `Frameworks/UnityFramework.framework/UnityFramework`). Regenerate the table
for any other build.

## What each feature actually does

| Menu item | CS2-style name | Mechanism on this build |
|---|---|---|
| Aimbot / Enabled | Aim assist | nearest-to-crosshair selection, bounded write into `PlayerAiming::realRotation` |
| Aimbot / Field of view | FOV | screen-space radius in px |
| Aimbot / Smoothing | Smoothness | gain applied to the remaining error |
| Aimbot / Max deg / tick | Speed cap | hard clamp per tick, no jumps |
| Aimbot / Hitbox | Hitbox | Head (`feet + headHeight`) or Chest (`feet + 0.62·boxHeight`) |
| Aimbot / Team check | Team check | skips players with the local hull team string |
| Visuals / Outline through walls | Wallhack | `TournamentWallHack::SetOnOutline` driven per player, team colour, refreshed |
| Visuals / Remove occlusion culling | Glow | `PlayerController::ApplyRenderersVisibility` overwritten with `ret` |
| Visuals / Box, Health, Name, Distance | ESP | projected hull box, `get_Health`, Photon `NickName`, camera distance |
| Skins / Enabled + id | Skin changer | `WeaponMaterial.SkinId` swapped inside `WeaponMaterialManager::Show` |
| Configs | Configs | named presets in `NSUserDefaults` (`cf.presets`) |

UI: dark panel with a left rail (`Aimbot / Visuals / Skins / Configs`), a draggable
circular button that opens it, pinch to resize the circle, long-press to hide it
(three taps on the small dot restores it), drag to move.

Discovery has no il2cpp entry point, so instances are collected by
redirecting lifecycle methods (`Awake` / `Start` / `OnEnable` / `OnDisable`)
and then validated every tick (`m_CachedPtr != 0` and class pointer unchanged,
which is the generation check).

## Resolved chain (this build only)

```
PlayerController.Awake                    0x163615C   hook: registry + ownership
PlayerController.ApplyRenderersVisibility 0x163C060   ret: nothing gets hidden
PlayerController.SetOccluded              0x162EF74   reference (hiddenMask bit 4)
PlayerAiming.Start                        0x16E7F60   hook: registry
PlayerAiming.Update                       0x16E7F84   reference: consumes realRotation
PlayerCulling.OnEnable/OnDisable          0x162D528 / 0x162D60C   hook: registry
PlayerHull.OnEnable/OnDisable             0x15536A8 / 0x155386C   hook: registry
TournamentWallHack.SetOnOutline           0x14E5B00   called by us (Color in s0–s3)
WeaponMaterialManager.Show                0x150F718   hook: skin override
Camera.WorldToScreenPoint(Vector3)        0x2D0F5B0
Camera.get_main / pixelWidth / pixelHeight 0x2D0F77C / 0x2D0EEAC / 0x2D0EEEC
Transform.get_position / get_parent       0x2D5055C / 0x2D5041C
Transform.TransformPoint / set_eulerAngles 0x2D51E8C / 0x2D507E4
Component.get_transform                   0x2D45EA0
BoxCollider.get_center / get_size         0x2D96D74 / 0x2D96ECC
PhotonView.get_IsMine                     0x266A290
```

Field offsets are in `src/CFTarget.hpp::Off` (e.g. `PC_photonView = 0x80`,
`Aim_realRotation = 0x34`, `Cull_wallHacks = 0x40`, `WM_skinId = 0x18`).

`PlayerAiming.Update` math, read from the disassembly (used as the contract
for the aim write):

```
realRotation.x = clamp(realRotation.x - Input.GetAxisRaw(verAxis) * sensitivityMultiplier * verticalSensitivity,
                       minYRotation, maxYRotation)      // positive = looking down
realRotation.y = realRotation.y + Input.GetAxisRaw(horAxis) * sensitivityMultiplier * horizontalSensitivity
bodyTransform.set_eulerAngles(realRotation)             // world-space view angles
```

## Build

Local (macOS + theos):

```
export THEOS=~/theos
make FINALPACKAGE=1
# .theos/obj/arm64/CounterFlame.dylib
```

No macOS? Push the folder to a repo and run `.github/workflows/build.yml`
(macos-14 + theos + iPhoneOS16.5.sdk, uploads the dylib as an artifact).

## Deploy (sideload with a certificate)

1. Take the decrypted ipa from this folder.
2. Sideloadly → device → *Advanced options* → add `CounterFlame.dylib`
   (Sideloadly inserts the load command and re-signs). Esign works the same way.
3. Manual alternative: `python tools/inject_dylib.py in.ipa out.ipa CounterFlame.dylib`,
   then re-sign the resulting ipa with zsign / Sideloadly before installing.
4. Launch the game; the panel (`CF 1.4.1`) appears in the top-right corner,
   drag the header, tap it to open.

Features are off by default and persisted in `NSUserDefaults`
(`cf.wallhack`, `cf.aim`, `cf.skins`, `cf.skinId`, …). Set `CF_DISABLE=1` in
the environment to skip installation entirely.

## Verification

Statistically verified (this session, from the ipa and the dump):

- ipa decrypt status, architecture, minimum OS, bundle identity — OBSERVED
- metadata version, every RVA and field offset quoted above — OBSERVED in the dump
- `realRotation` semantics and pitch sign — OBSERVED in the disassembly
- tournament outline outlined shader takes `Color` by value in `s0–s3` — OBSERVED
- 294 skin ids present in the local Addressables catalog — OBSERVED

Not verified yet (not run on a device):

- compilation of the dylib (no iOS toolchain on the build machine used here)
- that a `ret` on `ApplyRenderersVisibility` is enough on this build without the outline
- the aim write converging at the expected rate (`gain`, `maxDegPerTick`)
- the pseudo `System.String` (klass copied from a live string, storage outside
  the GC heap, Boehm is non-moving) being accepted by the JIT/GC — INFERRED

First-run checklist:

1. `log stream --predicate 'eventMessage CONTAINS "[CF]"'` (or Console) →
   expect `identity … matches=1`, `lifecycle redirects installed: 6/6`.
2. Enter a match → `PlayerController registered` lines, then the panel status
   line `pc N hull N ent N local ok aim ok cam ok`.
3. Wallhack on → outlines through geometry, colour by team.
4. Aim on → the crosshair closes to the head within a bounded number of ticks,
   and stops the moment the switch is off.
5. Skin on with `ak47_asiimov` → log line `overriding SkinId "…" -> "ak47_asiimov"`,
   then the weapon changes; if nothing changes, log the previous id and copy
   its exact form into the field.

Report build identity, mechanism, what was observed, and what stayed UNKNOWN —
never "undetected".

## Layout

```
src/CFTarget.hpp     build table: RVAs + field offsets
src/CFRuntime.*      image base, engine wrappers, managed strings
src/CFHook.*         arm64 patch primitive (redirect + call-through, ret)
src/CFRegistry.*     lifecycle redirects, instance tables, local player resolution
src/CFFeatures.*     snapshot, wallhack, aim assist, skin override
src/CFMenu.*         UIKit panel + display-link driver
src/CFMain.mm        dylib entry, identity gate
dump/                dump.cs, il2cpp.h, script.json, DummyDll
tools/               macho_info.py, symbols.py, disasm*.py, rvas.py, inject_dylib.py
```
