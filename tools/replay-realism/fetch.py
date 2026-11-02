#!/usr/bin/env python3
"""
Fetch the smallest useful subset of the open longitudinal wearable datasets that realism.py reads (research TS-6), standard
library only. Run it with `python3 -I` and give it a directory outside the repository: raw data never enters the repository,
only the summary numbers realism.py prints.

    python3 -I tools/replay-realism/fetch.py lifesnaps --out DIR [--sleep-times]
    python3 -I tools/replay-realism/fetch.py bidsleep --out DIR
    python3 -I tools/replay-realism/fetch.py sleep-accel --out DIR

What each one fetches (licences and terms: README.md):

- lifesnaps: the two CSV members of the Zenodo archive `rais_anonymized.zip` (615 MB; record 7229547, version 4),
  `daily_fitbit_sema_df_unprocessed.csv` (2 MB) and `hourly_fitbit_sema_df_unprocessed.csv` (21 MB), read with HTTP range
  requests so the MongoDB dump is not stored. The CSVs carry no sleep clock times; `--sleep-times` streams the 610 MB
  compressed `fitbit.bson` member once through memory (about 4.5 GB decompressed, never written to disk; about 10 minutes)
  and keeps only the top-level fields of the Fitbit sleep logs in `lifesnaps/sleep_sessions.csv` (about 4,100 rows).
- bidsleep: `hr.csv` for every subject-night of the PhysioNet project (version 1.0.1), listed from its SHA256SUMS.txt and
  checked against it; the accelerometry and labels (most of the 28 GB) are not fetched.
- sleep-accel: the 31 `heart_rate/*_heartrate.txt` files (4 MB) of the PhysioNet project (version 1.0.0), from PhysioNet's
  open-data mirror on S3 when physionet.org does not answer, checked against SHA256SUMS.txt.

PMData is not fetched: its two licence statements disagree (README.md).

Members are written under DIR/<dataset>/ with their archive paths; nothing in the archives is executed or imported.
"""
import argparse
import csv
import hashlib
import os
import ssl
import struct
import subprocess
import urllib.request
import zlib

LIFESNAPS_ZIP = "https://zenodo.org/api/records/7229547/files/rais_anonymized.zip/content"
LIFESNAPS_MEMBERS = [
    "rais_anonymized/csv_rais_anonymized/daily_fitbit_sema_df_unprocessed.csv",
    "rais_anonymized/csv_rais_anonymized/hourly_fitbit_sema_df_unprocessed.csv",
]
# PhysioNet serves each file at physionet.org/files/<project>/<version>/; some projects are mirrored on S3 as well.
PHYSIONET_BASES = ["https://physionet.org/files/{project}/{version}/", "https://physionet-open.s3.amazonaws.com/{project}/{version}/"]

CONTEXT = None


def get(url, first=None, last=None):
    headers = {"User-Agent": "longroad-replay-realism/1"}
    if first is not None:
        headers["Range"] = f"bytes={first}-{last}"
    request = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(request, context=CONTEXT, timeout=120) as response:
        body = response.read()
        if first is not None and response.status != 206:
            raise SystemExit(f"{url}: the server ignored the range request (status {response.status})")
        return body


def remote_size(url):
    request = urllib.request.Request(url, method="HEAD", headers={"User-Agent": "longroad-replay-realism/1"})
    with urllib.request.urlopen(request, context=CONTEXT, timeout=120) as response:
        return int(response.headers["Content-Length"])


def central_directory(url):
    """The archive's entries: name -> (method, compressed size, uncompressed size, local header offset)."""
    size = remote_size(url)
    tail_length = min(size, 1 << 20)
    tail = get(url, size - tail_length, size - 1)
    base = size - tail_length
    end = tail.rfind(b"PK\x05\x06")
    if end < 0:
        raise SystemExit(f"{url}: no end-of-central-directory record in the last MB")
    count, cd_size, cd_offset = struct.unpack("<HII", tail[end + 10:end + 20])
    locator = tail.rfind(b"PK\x06\x07")
    if locator >= 0:
        (zip64_end,) = struct.unpack("<Q", tail[locator + 8:locator + 16])
        record = tail[zip64_end - base:zip64_end - base + 56] if zip64_end >= base else get(url, zip64_end, zip64_end + 55)
        count, cd_size, cd_offset = struct.unpack("<QQQ", record[32:56])
    directory = tail[cd_offset - base:cd_offset - base + cd_size] if cd_offset >= base else get(
        url, cd_offset, cd_offset + cd_size - 1
    )
    entries = {}
    p = 0
    for _ in range(count):
        fields = struct.unpack("<IHHHHHHIIIHHHHHII", directory[p:p + 46])
        method, compressed, uncompressed = fields[4], fields[8], fields[9]
        name_length, extra_length, comment_length, offset = fields[10], fields[11], fields[12], fields[16]
        name = directory[p + 46:p + 46 + name_length].decode("utf-8", "replace")
        extra = directory[p + 46 + name_length:p + 46 + name_length + extra_length]
        if 0xFFFFFFFF in (compressed, uncompressed, offset):
            q = 0
            while q + 4 <= len(extra):
                tag, length = struct.unpack("<HH", extra[q:q + 4])
                if tag == 0x0001:
                    values = list(struct.unpack(f"<{length // 8}Q", extra[q + 4:q + 4 + 8 * (length // 8)]))
                    if uncompressed == 0xFFFFFFFF:
                        uncompressed = values.pop(0)
                    if compressed == 0xFFFFFFFF:
                        compressed = values.pop(0)
                    if offset == 0xFFFFFFFF:
                        offset = values.pop(0)
                q += 4 + length
        entries[name] = (method, compressed, uncompressed, offset)
        p += 46 + name_length + extra_length + comment_length
    return entries


def extract(url, entry, destination):
    method, compressed, uncompressed, offset = entry
    header = get(url, offset, offset + 29)
    name_length, extra_length = struct.unpack("<HH", header[26:30])
    start = offset + 30 + name_length + extra_length
    data = get(url, start, start + compressed - 1) if compressed else b""
    if method == 8:
        data = zlib.decompressobj(-15).decompress(data)
    elif method != 0:
        raise SystemExit(f"unsupported compression method {method}")
    if len(data) != uncompressed:
        raise SystemExit(f"{destination}: expected {uncompressed} bytes, got {len(data)}")
    os.makedirs(os.path.dirname(destination), exist_ok=True)
    with open(destination, "wb") as handle:
        handle.write(data)
    return len(data)


def fetch_zip_members(url, names, out):
    entries = central_directory(url)
    total = 0
    for name in names:
        if name not in entries:
            raise SystemExit(f"{name} is not in the archive")
        total += extract(url, entries[name], os.path.join(out, name))
        print(f"  {name}")
    print(f"{len(names)} members, {total / 1e6:.1f} MB written under {out}")
    return entries


def bson_document(buffer, p):
    """One BSON document from `buffer` at `p` (a minimal decoder for the types the LifeSnaps dump uses): (dict, end)."""
    (length,) = struct.unpack_from("<i", buffer, p)
    end = p + length
    p += 4
    document = {}
    while p < end - 1:
        kind = buffer[p]
        p += 1
        q = buffer.index(b"\x00", p)
        key = buffer[p:q].decode("utf-8", "replace")
        p = q + 1
        if kind == 0x01:
            (value,) = struct.unpack_from("<d", buffer, p)
            p += 8
        elif kind == 0x02:
            (size,) = struct.unpack_from("<i", buffer, p)
            value = buffer[p + 4:p + 4 + size - 1].decode("utf-8", "replace")
            p += 4 + size
        elif kind in (0x03, 0x04):
            value, p = bson_document(buffer, p)
            if kind == 0x04:
                value = list(value.values())
        elif kind == 0x07:
            value = buffer[p:p + 12].hex()
            p += 12
        elif kind == 0x08:
            value = buffer[p] != 0
            p += 1
        elif kind in (0x09, 0x11, 0x12):
            (value,) = struct.unpack_from("<q", buffer, p)
            p += 8
        elif kind == 0x0A:
            value = None
        elif kind == 0x10:
            (value,) = struct.unpack_from("<i", buffer, p)
            p += 4
        else:
            raise ValueError(f"BSON type {kind:#x} not handled")
        document[key] = value
    return document, end


SLEEP_FIELDS = [
    "dateOfSleep", "startTime", "endTime", "duration", "minutesAsleep", "minutesAwake", "timeInBed", "mainSleep",
    "efficiency", "type",
]


def stream_lifesnaps_sleep(entries, out):
    """Stream `fitbit.bson` once and keep the top-level fields of its `sleep` documents (nothing else is kept)."""
    method, compressed, _, offset = entries["rais_anonymized/mongo_rais_anonymized/fitbit.bson"]
    header = get(LIFESNAPS_ZIP, offset, offset + 29)
    name_length, extra_length = struct.unpack("<HH", header[26:30])
    start = offset + 30 + name_length + extra_length
    request = urllib.request.Request(
        LIFESNAPS_ZIP, headers={"User-Agent": "longroad-replay-realism/1", "Range": f"bytes={start}-{start + compressed - 1}"}
    )
    # Every document is {_id: ObjectId, id: ObjectId, type: string, data: document}: the type element starts 37 bytes in.
    marker = b"\x02type\x00\x06\x00\x00\x00sleep\x00"
    decompressor = zlib.decompressobj(-15)
    buffer = b""
    rows = []
    seen = 0
    with urllib.request.urlopen(request, context=CONTEXT, timeout=300) as response:
        if response.status != 206 or method != 8:
            raise SystemExit("fitbit.bson: expected a deflated member served by range")
        while True:
            chunk = response.read(1 << 20)
            if not chunk:
                break
            seen += len(chunk)
            buffer += decompressor.decompress(chunk)
            position = 0
            keep = max(0, len(buffer) - 64)
            while True:
                found = buffer.find(marker, position)
                if found < 0:
                    keep = max(position, len(buffer) - 64)
                    break
                begin = found - 37
                if begin < 0 or buffer[begin + 4:begin + 9] != b"\x07_id\x00":
                    position = found + 1
                    continue
                (length,) = struct.unpack_from("<i", buffer, begin)
                if begin + length > len(buffer):
                    keep = begin
                    break
                document, position = bson_document(buffer, begin)
                data = document.get("data") or {}
                rows.append([document.get("id", "")] + [data.get(field, "") for field in SLEEP_FIELDS])
            buffer = buffer[keep:]
            if seen % (64 << 20) < (1 << 20):
                print(f"  {seen / 1e6:.0f} of {compressed / 1e6:.0f} MB streamed, {len(rows)} sleep logs", flush=True)
    destination = os.path.join(out, "lifesnaps", "sleep_sessions.csv")
    os.makedirs(os.path.dirname(destination), exist_ok=True)
    with open(destination, "w", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(["id"] + SLEEP_FIELDS)
        writer.writerows(rows)
    print(f"{len(rows)} sleep logs written to {destination}")


def fetch_lifesnaps(out, sleep_times=False):
    entries = fetch_zip_members(LIFESNAPS_ZIP, LIFESNAPS_MEMBERS, os.path.join(out, "lifesnaps"))
    if sleep_times:
        stream_lifesnaps_sleep(entries, out)


def fetch_physionet(project, version, wanted, target):
    """Every file of a PhysioNet project whose SHA256SUMS.txt path satisfies `wanted`, verified against its digest."""
    sums = None
    for template in PHYSIONET_BASES:
        base = template.format(project=project, version=version)
        try:
            sums = get(base + "SHA256SUMS.txt").decode("utf-8")
            break
        except OSError as error:
            print(f"  {base}: {error}")
    if sums is None:
        raise SystemExit(f"{project}: neither physionet.org nor its S3 mirror answered; try again later")
    files = []
    for line in sums.splitlines():
        parts = line.split(maxsplit=1)
        if len(parts) == 2 and wanted(parts[1]) and ".." not in parts[1] and not parts[1].startswith("/"):
            files.append((parts[0], parts[1]))
    total = 0
    for digest, path in files:
        destination = os.path.join(target, path)
        if os.path.exists(destination):
            with open(destination, "rb") as handle:
                if hashlib.sha256(handle.read()).hexdigest() == digest:
                    continue
        body = get(base + path)
        if hashlib.sha256(body).hexdigest() != digest:
            raise SystemExit(f"{path}: SHA-256 mismatch")
        os.makedirs(os.path.dirname(destination), exist_ok=True)
        with open(destination, "wb") as handle:
            handle.write(body)
        total += len(body)
    print(f"{len(files)} files ({total / 1e6:.1f} MB new) under {target} from {base}")


def fetch_bidsleep(out):
    fetch_physionet("bidsleep-dataset", "1.0.1", lambda path: path.endswith("/hr.csv"), os.path.join(out, "bidsleep"))


def fetch_sleep_accel(out):
    fetch_physionet(
        "sleep-accel", "1.0.0", lambda path: path.startswith("heart_rate/") and path.endswith("_heartrate.txt"),
        os.path.join(out, "sleep-accel"),
    )


def main():
    global CONTEXT
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("dataset", choices=["lifesnaps", "bidsleep", "sleep-accel"])
    parser.add_argument("--out", required=True, help="a directory outside the repository")
    parser.add_argument("--sleep-times", action="store_true", help="lifesnaps: also stream the sleep logs out of fitbit.bson")
    args = parser.parse_args()
    out = os.path.realpath(args.out)
    here = os.path.dirname(os.path.realpath(__file__))
    try:
        root = subprocess.run(
            ["git", "-C", here, "rev-parse", "--show-toplevel"], capture_output=True, text=True, check=True
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        root = os.path.dirname(os.path.dirname(here))
    if out == root or out.startswith(root + os.sep):
        raise SystemExit("--out must be outside the repository: raw data never enters it")
    # The default context verifies against the system store (or SSL_CERT_FILE); verification is never turned off.
    CONTEXT = ssl.create_default_context()
    if args.dataset == "lifesnaps":
        fetch_lifesnaps(out, sleep_times=args.sleep_times)
    elif args.dataset == "bidsleep":
        fetch_bidsleep(out)
    else:
        fetch_sleep_accel(out)


if __name__ == "__main__":
    main()
