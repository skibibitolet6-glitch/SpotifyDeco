export ARCHS = armv7
export TARGET := iphone:clang:latest:9.0
INSTALL_TARGET_PROCESSES = Spotify

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SpotifyDeco
SpotifyDeco_FILES = Tweak.x SPDMedia.m SPDLyrics.m SPDOverlay.m
SpotifyDeco_FRAMEWORKS = UIKit Foundation MediaPlayer QuartzCore
SpotifyDeco_CFLAGS = -fobjc-arc -Os -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/tweak.mk
