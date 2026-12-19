TARGET = iphone:clang:latest:14.0
ARCHS = arm64 arm64e
export DEBUG = 0
INSTALL_TARGET_PROCESSES = Aweme

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DYYYApiDownload
DYYYApiDownload_FILES = Tweak.xm
DYYYApiDownload_CFLAGS = -fobjc-arc -w
DYYYApiDownload_FRAMEWORKS = UIKit Photos AVFoundation
DYYYApiDownload_LOGOS_DEFAULT_GENERATOR = internal
export THEOS_STRICT_LOGOS = 0
export ERROR_ON_WARNINGS = 0

include $(THEOS_MAKE_PATH)/tweak.mk
