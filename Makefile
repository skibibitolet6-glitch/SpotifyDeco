export ARCHS = armv7
export TARGET := iphone:clang:latest:9.0
INSTALL_TARGET_PROCESSES = Spotify

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SpotifyDeco
SpotifyDeco_FILES = Tweak.x SPDMedia.m SPDLyrics.m SPDPrefs.m SPDDump.m SPDSettings.m SPDOverlay.m
SpotifyDeco_FRAMEWORKS = UIKit Foundation CoreGraphics MediaPlayer QuartzCore
SpotifyDeco_USE_MODULES = 0
SpotifyDeco_CFLAGS = -fobjc-arc -Os -Wno-deprecated-declarations -Wno-deprecated-module-dot-map -fno-modules

include $(THEOS_MAKE_PATH)/tweak.mk
