#!/usr/bin/env bash
# The build cache volume on Roger's T7, mounted and readable before a Mac script uses it (28 November 2026). At 00:25 PST that
# morning a round stopped a minute in: the T7 had dropped off and come back, and the image's volume ("Longroad Build",
# /dev/disk9s2) was still listed as mounted while every read of it gave "Input/output error". The script's test of the folder
# failed, `hdiutil attach` failed because the image was still attached ("错误的文件描述符"), and the round died on mkdir in the
# volume. The scripts that use the volume call this after the build lock (tools/mac-build-lock.sh): tools/mac-close-out.sh
# before it pulls, tools/testflight-upload.sh before it builds, tools/widget-sim-check.sh before it picks its folders.
#
# Usage: tools/mac-build-volume.sh <calling script>
#   Readable (a listing of the volume succeeds and it is writable): prints one line and exits 0, without calling hdiutil.
#   Mounted, but macOS refuses this process the listing ("Operation not permitted", "Permission denied"): exits 1 without
#   calling hdiutil, since that is a permission, not a dead mount.
#   The image not there (the T7 not connected): exits 1 without calling hdiutil.
#   Attached, by `hdiutil info` (a block whose image-path is exactly the image), but unreadable: a dead attachment. Detaches that
#   image's whole-disk device (`hdiutil detach /dev/diskN`, then `hdiutil detach -force` if that fails) and attaches the image
#   again. Not attached: attaches it.
#   Then reads the volume again: prints one line and exits 0 when it is readable, else says what went wrong and what to do
#   (Chinese first, then English) and exits 1. A caller then builds on the Mac's own disk, or stops when a variable it was given
#   points into the volume.
# It only ever detaches the device of that one image: never another disk image, never the T7 itself, and it deletes, moves or
# formats nothing (detaching only unmounts; the image and its files stay as they are).
# LONGROAD_BUILD_VOLUME and LONGROAD_BUILD_IMAGE override the volume and the image (the callers read LONGROAD_BUILD_VOLUME too);
# hdiutil is found on PATH. Tested on Linux with a stand-in for hdiutil (tools/mac-build-volume/tests). Written for the bash 3.2
# macOS ships.
set -u

if [ $# -lt 1 ] || [ -z "$1" ]; then
  echo "usage: tools/mac-build-volume.sh <calling script>" >&2
  exit 2
fi
WHO=$1
VOLUME=${LONGROAD_BUILD_VOLUME:-"/Volumes/Longroad Build"}
IMAGE=${LONGROAD_BUILD_IMAGE:-"/Volumes/T7 Shield/Longroad 编译缓存 (Longroad build cache).sparsebundle"}

# What to do when the volume cannot be had: the T7 again, else the Mac's own disk.
ELSEWHERE="or run without LONGROAD_DERIVED_DATA, LONGROAD_LOG_ROOT and LONGROAD_SWIFT_SCRATCH pointing into it, to build on
  the Mac's own disk."
PLUG_IN="Plug the T7 back in and run again; ${ELSEWHERE}"
EJECT="Eject \"Longroad Build\" in Finder (or unplug the T7 and plug it back in), or restart the Mac, and run again;
  ${ELSEWHERE}"
# When even \`hdiutil detach -force\` is refused ("resource busy"), the image's helper process holds the attachment: on
# 28 November 2026 Roger ejected and replugged the T7 and the same /dev/disk9 stayed, under the same helper PID. Only a restart
# of the Mac clears it, so say that and nothing else.
RESTART="Restart the Mac (with the T7 plugged in) and run again: when even a forced detach is refused, ejecting or replugging
  the T7 leaves this attachment behind; ${ELSEWHERE}"

# Whether the volume can be used: a real read of it (on a dead mount it fails with "Input/output error"), and writable.
usable() {
  [ -d "${VOLUME}" ] && ls -A "${VOLUME}/" >/dev/null 2>&1 && [ -w "${VOLUME}" ]
}

# The whole-disk device (/dev/diskN) of each attachment of the image, from `hdiutil info`: blocks separated by a line of "=",
# each with an "image-path      : <path>" line and then the image's devices, the whole disk first ("/dev/disk9", then
# "/dev/disk9s1", "/dev/disk9s2 ... /Volumes/Longroad Build"). Only a block whose image-path is exactly the image counts.
attached_devices() {
  hdiutil info 2>/dev/null | LONGROAD_IMAGE_PATH="${IMAGE}" awk '
    BEGIN { image = ENVIRON["LONGROAD_IMAGE_PATH"] }
    /^=+[ \t]*$/ { ours = 0; next }
    /^image-path[ \t]*:/ { path = $0; sub(/^image-path[ \t]*:[ \t]?/, "", path); ours = (path == image); next }
    ours && $1 ~ /^\/dev\/disk[0-9]+$/ { print $1; ours = 0 }
  '
}

# A command's output on one line, for a message.
one_line() {
  printf '%s' "$1" | tr '\n\t' '  ' | cut -c1-300
}

# Stops with $1 (Chinese), $2 (English) and $3, what to do.
fail() {
  {
    echo "${WHO}：T7 上的编译缓存（${VOLUME}）用不了：$1"
    echo "  ${WHO}: the build cache volume ${VOLUME} cannot be used: $2."
    echo "  $3"
  } >&2
  exit 1
}

if usable; then
  echo "== ${WHO}: the build cache volume is mounted and readable (${VOLUME})"
  exit 0
fi
# A live volume that macOS will not let this process read (its privacy settings, or the folder's permissions) is not a dead
# mount: detaching it would not help, and something may be using it. Say so and leave it. (A dead mount fails earlier, on the
# folder test itself, or with "Input/output error".)
if [ -d "${VOLUME}" ]; then
  WHY=$(LC_ALL=C ls -A "${VOLUME}/" 2>&1 >/dev/null)
  case "${WHY}" in
    *"Operation not permitted"* | *"Permission denied"*)
      fail "macOS 不让这个程序读它（权限），所以没有卸下重挂。" \
        "macOS does not let this process read it ($(one_line "${WHY}")), so nothing was detached" \
        "Allow the app that runs the script (Terminal, or Claude) in System Settings → Privacy & Security → Files and Folders
  (Removable Volumes) or Full Disk Access, and run again; ${ELSEWHERE}" ;;
  esac
fi
if [ ! -e "${IMAGE}" ]; then
  fail "T7 上没有它的磁盘映像（T7 没插上？）。" "its image is not there (is the T7 connected?): ${IMAGE}" "${PLUG_IN}"
fi

DONE="mounted the T7's image"
DEVICES=$(attached_devices)
if [ -n "${DEVICES}" ]; then
  # Attached, yet the volume cannot be read: the T7 dropped off and came back, and this attachment is dead. hdiutil cannot
  # attach the image again while it is listed, so detach it first: that image's own whole disk and nothing else.
  while IFS= read -r device; do
    device_ok=0
    case "${device}" in
      /dev/disk | /dev/disk*[!0-9]*) ;;
      /dev/disk[0-9]*) device_ok=1 ;;
    esac
    if [ "${device_ok}" != 1 ]; then
      fail "hdiutil info 给的设备名不对（${device}），什么也没卸。" \
        "hdiutil info named \"${device}\" for the image, not a whole disk; nothing was detached" "${EJECT}"
    fi
    if ! out=$(hdiutil detach "${device}" 2>&1); then
      if ! out=$(hdiutil detach -force "${device}" 2>&1); then
        fail "映像还挂着（${device}），可是读不了，也卸不下来。拔插 T7 没用，要重启 Mac。" \
          "the image is attached as ${device} but cannot be read, and \`hdiutil detach -force ${device}\` failed: $(one_line "${out}")" \
          "${RESTART}"
      fi
    fi
  done <<<"${DEVICES}"
  DONE="the volume could not be read (a dead attachment, after the T7 dropped off): detached $(one_line "${DEVICES}") and attached the image again"
fi
if ! out=$(hdiutil attach "${IMAGE}" 2>&1); then
  fail "映像挂不上。" "\`hdiutil attach\` failed: $(one_line "${out}")" "${PLUG_IN}"
fi
if ! usable; then
  fail "映像挂上了，可还是读不了。" \
    "the image is attached, but ${VOLUME} still cannot be read or written (it may have mounted under another name: see \`hdiutil info\`)" \
    "${EJECT}"
fi
echo "== ${WHO}: ${DONE}; the build cache volume is readable (${VOLUME})"
exit 0
