# Theos build for the CounterFlame control dylib.
#
# Produces .theos/obj/arm64/CounterFlame.dylib, which is what gets injected
# into Payload/CounterFlame.app/Frameworks/UnityFramework.framework/.

ARCHS = arm64 arm64e
TARGET = iphone:clang:16.5:15.0
INSTALL_TARGET_PROCESSES = CounterFlame

include $(THEOS)/makefiles/common.mk

LIBRARY_NAME = CounterFlame

CounterFlame_FILES = \
	src/CFRuntime.mm \
	src/CFHook.mm \
	src/CFConfig.mm \
	src/CFRegistry.mm \
	src/CFFeatures.mm \
	src/CFMenu.mm \
	src/CFMain.mm

CounterFlame_CFLAGS = -fobjc-arc -std=c++17 -O2 -Wall \
	-Wno-unused-function -Wno-deprecated-declarations
CounterFlame_CCFLAGS = -fobjc-arc -std=c++17 -O2
CounterFlame_FRAMEWORKS = UIKit Foundation QuartzCore
CounterFlame_LDFLAGS = -undefined dynamic_lookup -Wl,-not_for_dyld_shared_cache

include $(THEOS_MAKE_PATH)/library.mk
