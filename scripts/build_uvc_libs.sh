#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/uvc-libs"
INC="$ROOT/build/uvc-include"
OBJ="$OUT/obj"
rm -rf "$OUT" "$INC"
mkdir -p "$OBJ" "$INC/IOKit" "$INC/libkern"

SDK_IPHONE="$(xcrun --sdk iphoneos --show-sdk-path)"
SDK_MAC="$(xcrun --sdk macosx --show-sdk-path)"
CC="$(xcrun --sdk iphoneos -f clang)"
LIBTOOL="$(xcrun -f libtool)"
TARGET="arm64e-apple-ios26.0"

# Use the macOS IOKit USB headers (IOUSBLib.h / IOUSBHostFamilyDefinitions.h)
# while compiling against the iPhoneOS SDK.
cp -R "$SDK_MAC/System/Library/Frameworks/IOKit.framework/Headers/." "$INC/IOKit/"
if [ -f "$SDK_MAC/usr/include/libkern/OSTypes.h" ]; then
  cp "$SDK_MAC/usr/include/libkern/OSTypes.h" "$INC/libkern/"
fi

COMMON_CFLAGS=(
  -target "$TARGET"
  -isysroot "$SDK_IPHONE"
  -O2
  -fno-common
  -DPLATFORM_POSIX=1
  -I"$ROOT/vendor/libusb"
  -I"$ROOT/vendor/libusb/libusb"
  -I"$ROOT/vendor/libusb/libusb/os"
  -I"$ROOT/vendor/uvc/include"
  -I"$INC"
  -Wno-deprecated-declarations
)

echo "[uvc-libs] compiling libusb for $TARGET"
LIBUSB_SRCS=(
  core.c descriptor.c hotplug.c io.c strerror.c sync.c
  os/darwin_usb.c os/events_posix.c os/threads_posix.c
)
LIBUSB_OBJS=()
for rel in "${LIBUSB_SRCS[@]}"; do
  name="$(echo "$rel" | tr '/' '_')"
  obj="$OBJ/libusb_${name%.c}.o"
  "$CC" "${COMMON_CFLAGS[@]}" -c "$ROOT/vendor/libusb/libusb/$rel" -o "$obj"
  LIBUSB_OBJS+=("$obj")
done
"$LIBTOOL" -static -o "$OUT/libusb-1.0.a" "${LIBUSB_OBJS[@]}"

echo "[uvc-libs] compiling libuvc for $TARGET"
LIBUVC_SRCS=(
  ctrl-gen.c ctrl.c device.c diag.c frame.c init.c misc.c stream.c
)
LIBUVC_OBJS=()
for rel in "${LIBUVC_SRCS[@]}"; do
  name="${rel%.c}"
  obj="$OBJ/libuvc_$name.o"
  "$CC" "${COMMON_CFLAGS[@]}" -c "$ROOT/vendor/uvc/src/$rel" -o "$obj"
  LIBUVC_OBJS+=("$obj")
done
"$LIBTOOL" -static -o "$OUT/libuvc.a" "${LIBUVC_OBJS[@]}"

echo "[uvc-libs] built:"
ls -l "$OUT/libusb-1.0.a" "$OUT/libuvc.a"