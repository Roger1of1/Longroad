"""A stand-in for macOS's hdiutil, for tools/mac-build-volume/tests (28 November 2026). Standard library only.

It keeps its state in the JSON file FAKE_HDIUTIL_STATE names, logs every call there ("calls", one list of arguments each),
and plays the three commands tools/mac-build-volume.sh uses:

- `info`: Apple's text layout. A header (framework, driver), then one block per attached image, each after a line of "=": the
  "image-path      : <path>" line and the image's other fields, then its devices, the whole disk first ("/dev/disk9", then
  "/dev/disk9s1" and "/dev/disk9s2" with the mount point). "layout" picks the device lines' spacing: "padded" (fields padded
  with spaces before each tab, as recent macOS prints them) or "tabs" (tabs only, as older macOS did).
- `detach [-force] <device>`: takes the next status from "detach" (0 when the list is empty). On success it detaches that
  device: the build image's ("device") unmounts its volume (the volume path is removed, whatever it was: a dead mount's
  unreadable path or a folder), another image's (one of "others") leaves the list. A device that is not attached fails.
- `attach <path>`: fails with "attach_error" when set; fails when the path is not the build image or is missing; fails as on
  28 November 2026 ("Bad file descriptor") while the image is still attached; else attaches it and, unless "attach_mounts" is
  false, mounts its volume: at the volume path, or, when something is still at that path, at "<volume> 1", as macOS does.
"""

import json
import os
import shutil
import sys

STATE = os.environ["FAKE_HDIUTIL_STATE"]


def load():
    with open(STATE, encoding="utf-8") as handle:
        return json.load(handle)


def save(state):
    with open(STATE, "w", encoding="utf-8") as handle:
        json.dump(state, handle, ensure_ascii=False, indent=1)


def device_line(layout, device, kind, mount=""):
    if layout == "tabs":
        return f"{device}\t{kind}\t{mount}"
    return f"{device:<20}\t{kind:<31}\t{mount}"


def block(layout, image, device, mount, kind="sparse bundle disk image"):
    fields = [
        ("image-path", image),
        ("image-alias", image),
        ("shadow-path", "<none>"),
        ("icon-path", "/System/Library/PrivateFrameworks/DiskImages.framework/Resources/CDiskImage.icns"),
        ("image-type", kind),
        ("system-image", "TRUE"),
        ("blockcount", "629145600"),
        ("blocksize", "512"),
        ("writeable", "TRUE"),
        ("autodiskmount", "TRUE"),
        ("removable", "TRUE"),
        ("image-encrypted", "false"),
        ("mounting user", "someone"),
        ("mounting mode", "<unknown>"),
        ("process ID", "4321"),
    ]
    lines = [f"{name:<16}: {value}" for name, value in fields]
    lines.append(device_line(layout, device, "GUID_partition_scheme"))
    lines.append(device_line(layout, f"{device}s1", "EFI"))
    lines.append(device_line(layout, f"{device}s2", "Apple_HFS", mount))
    return lines


def info(state):
    layout = state.get("layout", "padded")
    lines = ["framework       : 671.100.2", "driver          : 671.100.2"]
    blocks = [block(layout, other["image"], other["device"], other.get("mount", "")) for other in state.get("others", [])]
    if state.get("attached"):
        ours = block(layout, state["image"], state["device"], state.get("mounted_at", state["volume"]))
        blocks.insert(min(state.get("position", 1), len(blocks)), ours)
    for lines_of_block in blocks:
        lines.append("=" * 48)
        lines.extend(lines_of_block)
    print("\n".join(lines))
    return 0


def remove(path):
    if os.path.islink(path) or os.path.isfile(path):
        os.unlink(path)
    elif os.path.isdir(path):
        shutil.rmtree(path)


def detach(state, args):
    device = args[-1]
    statuses = state.get("detach", [])
    status = statuses.pop(0) if statuses else 0
    if status != 0:
        print(f"hdiutil: detach failed - {state.get('detach_error', 'Resource busy')}", file=sys.stderr)
        return status
    if device == state["device"] and state.get("attached"):
        state["attached"] = False
        remove(state.get("mounted_at", state["volume"]))
        state.pop("mounted_at", None)
        print(f'"{device[len("/dev/"):]}" ejected.')
        return 0
    others = state.get("others", [])
    for other in others:
        if other["device"] == device:
            others.remove(other)
            print(f'"{device[len("/dev/"):]}" ejected.')
            return 0
    print("hdiutil: detach failed - No such file or directory", file=sys.stderr)
    return 1


def attach(state, args):
    path = args[-1]
    if state.get("attach_error"):
        print(f"hdiutil: attach failed - {state['attach_error']}", file=sys.stderr)
        return 1
    if path != state["image"] or not os.path.exists(path):
        print("hdiutil: attach failed - No such file or directory", file=sys.stderr)
        return 1
    if state.get("attached"):
        print("hdiutil: attach failed - Bad file descriptor", file=sys.stderr)
        return 1
    state["attached"] = True
    mount = state["volume"]
    if state.get("attach_mounts", True):
        if os.path.lexists(mount):
            mount = f"{mount} 1"
        os.makedirs(mount)
        state["mounted_at"] = mount
    layout = state.get("layout", "padded")
    print(device_line(layout, state["device"], "GUID_partition_scheme"))
    print(device_line(layout, f"{state['device']}s1", "EFI"))
    print(device_line(layout, f"{state['device']}s2", "Apple_HFS", mount))
    return 0


def main(args):
    state = load()
    state.setdefault("calls", []).append(args)
    command = args[0] if args else ""
    if command == "info":
        status = info(state)
    elif command == "detach":
        status = detach(state, args)
    elif command == "attach":
        status = attach(state, args)
    else:
        print(f"hdiutil: unknown verb {command!r} (a stand-in)", file=sys.stderr)
        status = 1
    save(state)
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
