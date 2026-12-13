export ARCHS = armv7 arm64
export TARGET := iphone:clang:latest:9.0
INSTALL_TARGET_PROCESSES = Spotify SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Spitide
Spitide_FILES = Tweak.x SPDMedia.m SPDLyrics.m SPDPrefs.m SPDDump.m SPDTools.m SPDTheme.m SPDBackground.m SPDSBMini.m SPDSettings.m SPDPanel.m SPDOverlay.m
Spitide_FRAMEWORKS = UIKit Foundation CoreGraphics MediaPlayer QuartzCore AVFoundation CoreMedia
Spitide_USE_MODULES = 0
Spitide_CFLAGS = -fobjc-arc -Os -Wno-deprecated-declarations -Wno-deprecated-module-dot-map -fno-modules

include $(THEOS_MAKE_PATH)/tweak.mk
