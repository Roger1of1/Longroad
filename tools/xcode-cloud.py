#!/usr/bin/env python3
"""Read and start Xcode Cloud builds through the App Store Connect API (docs/xcode-cloud.md, "Automatic checks").

Standard library only (Python 3.9 compatible), plus the system `openssl` to sign the API token (ES256). Run it with
`python3 -I tools/xcode-cloud.py <command>`.

Credentials come from the environment, never from the command line or the repository:
  ASC_KEY_ID       the API key's ID (App Store Connect, Users and Access, Integrations, Team Keys)
  ASC_ISSUER_ID    the issuer ID shown on the same page
  ASC_PRIVATE_KEY  the contents of the downloaded .p8 file (PEM; "\\n" escapes and a bare base64 body are accepted), or
  ASC_PRIVATE_KEY_PATH  the path of that file (outside the repository), when the key is not in the environment itself
The key needs a role that can see and start Xcode Cloud builds (Developer or higher). The host api.appstoreconnect.apple.com
must be allowed by the environment's network policy.

Commands:
  workflows                       the products and their workflows
  runs [--workflow W] [--limit N] the latest build runs: number, state, result, commit, issue counts
  show RUN [--workflow W]         one run (its number or ID): actions, issues and failing tests
  logs RUN [--workflow W] [--out DIR] [--tail N]
                                  download the run's log bundles, unpack them under DIR, and print the end of the custom
                                  scripts' logs and every line naming an error
  start --branch B [--workflow W] start a build of branch B (the workflow must allow manual starts of that branch)
  selftest                        sign and verify a token with a throwaway key; check the signature conversion

A workflow is named by its name (case-insensitive) or ID; without --workflow the only workflow of the only product is used,
leaving out a store fixture workflow (a name containing "store fixture"), which must be named.
Exit status: 0, or 1 on an API or argument error (the message says which); `runs` and `show` do not fail on a failed build.
"""

import argparse
import base64
import io
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

API = "https://api.appstoreconnect.apple.com"


class Failure(Exception):
    pass


# MARK: - Token


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def der_to_raw(der, size=32):
    """An ECDSA signature as openssl writes it (DER: SEQUENCE of two INTEGERs) in JOSE form: r and s, each `size` bytes."""
    def read_length(buf, i):
        first = buf[i]
        if first < 0x80:
            return first, i + 1
        count = first & 0x7F
        return int.from_bytes(buf[i + 1:i + 1 + count], "big"), i + 1 + count

    if not der or der[0] != 0x30:
        raise Failure("the signature is not a DER sequence")
    _, i = read_length(der, 1)
    parts = []
    for _ in range(2):
        if der[i] != 0x02:
            raise Failure("the signature's sequence does not hold two integers")
        length, i = read_length(der, i + 1)
        value = der[i:i + length].lstrip(b"\x00")
        if len(value) > size:
            raise Failure("a signature integer is longer than the curve allows")
        parts.append(value.rjust(size, b"\x00"))
        i += length
    return parts[0] + parts[1]


def normalized_pem(text):
    text = text.strip()
    if "\\n" in text and "\n" not in text:
        text = text.replace("\\n", "\n")
    if "BEGIN" not in text:
        body = "".join(text.split())
        lines = [body[i:i + 64] for i in range(0, len(body), 64)]
        text = "-----BEGIN PRIVATE KEY-----\n" + "\n".join(lines) + "\n-----END PRIVATE KEY-----"
    return text + "\n"


def sign_es256(message, pem):
    """ECDSA P-256 / SHA-256 over `message` with the PEM key, through openssl; the key file exists only while openssl reads it."""
    fd, path = tempfile.mkstemp(prefix="asc-key-", suffix=".pem")
    try:
        with os.fdopen(fd, "w") as handle:
            handle.write(pem)
        os.chmod(path, 0o600)
        result = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", path], input=message, capture_output=True, check=False
        )
    finally:
        os.remove(path)
    if result.returncode != 0:
        raise Failure("openssl could not sign with ASC_PRIVATE_KEY: " + result.stderr.decode(errors="replace").strip())
    return der_to_raw(result.stdout)


def token(key_id, issuer_id, pem, now=None):
    issued = int(now if now is not None else time.time())
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    # Apple accepts at most 20 minutes; every command makes a fresh one.
    payload = {"iss": issuer_id, "iat": issued, "exp": issued + 15 * 60, "aud": "appstoreconnect-v1"}
    signing_input = (b64url(json.dumps(header, separators=(",", ":")).encode()) + "." +
                     b64url(json.dumps(payload, separators=(",", ":")).encode())).encode("ascii")
    return signing_input.decode("ascii") + "." + b64url(sign_es256(signing_input, pem))


def credentials():
    key = os.environ.get("ASC_PRIVATE_KEY")
    path = os.environ.get("ASC_PRIVATE_KEY_PATH")
    if not key and path:
        try:
            with open(os.path.expanduser(path)) as handle:
                key = handle.read()
        except OSError as error:
            raise Failure("ASC_PRIVATE_KEY_PATH: " + str(error))
    missing = [name for name in ("ASC_KEY_ID", "ASC_ISSUER_ID") if not os.environ.get(name)]
    if not key:
        missing.append("ASC_PRIVATE_KEY (or ASC_PRIVATE_KEY_PATH)")
    if missing:
        raise Failure("missing environment variables: " + ", ".join(missing) + " (docs/xcode-cloud.md, \"Automatic checks\")")
    return os.environ["ASC_KEY_ID"].strip(), os.environ["ASC_ISSUER_ID"].strip(), normalized_pem(key)


# MARK: - API


class Client:
    def __init__(self):
        self.key_id, self.issuer_id, self.pem = credentials()

    def request(self, method, path, body=None):
        url = path if path.startswith("https://") else API + path
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(url, data=data, method=method)
        req.add_header("Authorization", "Bearer " + token(self.key_id, self.issuer_id, self.pem))
        if data is not None:
            req.add_header("Content-Type", "application/json")
        try:
            with urllib.request.urlopen(req, timeout=60) as response:
                raw = response.read()
        except urllib.error.HTTPError as error:
            detail = error.read().decode(errors="replace")
            try:
                errors = json.loads(detail).get("errors", [])
                detail = "; ".join("{} {}: {}".format(e.get("status"), e.get("title"), e.get("detail")) for e in errors) or detail
            except ValueError:
                pass
            raise Failure("{} {} → HTTP {}: {}".format(method, url, error.code, detail[:600]))
        except urllib.error.URLError as error:
            raise Failure("{} {} → {} (is api.appstoreconnect.apple.com allowed by the network policy?)".format(method, url, error.reason))
        return json.loads(raw) if raw else {}

    def get_all(self, path, limit=None):
        """Every item of a list endpoint, following `links.next`; at most `limit` items."""
        items = []
        separator = "&" if "?" in path else "?"
        next_url = path + separator + "limit=" + str(min(limit or 200, 200))
        while next_url:
            page = self.request("GET", next_url)
            items.extend(page.get("data", []))
            if limit is not None and len(items) >= limit:
                return items[:limit]
            next_url = page.get("links", {}).get("next")
        return items


# A workflow whose name contains this runs in store fixture mode (ci_scripts/ci_post_xcodebuild.sh) and is never the default.
FIXTURE_WORKFLOW_MARK = "store fixture"


def workflow(client, name):
    products = client.get_all("/v1/ciProducts")
    found = []
    for product in products:
        for item in client.get_all("/v1/ciProducts/{}/workflows".format(product["id"])):
            found.append((product, item))
    if name:
        chosen = [pair for pair in found if pair[1]["id"] == name or pair[1]["attributes"].get("name", "").lower() == name.lower()]
    else:
        # The store fixture workflow (Tests/StorageTests/Fixtures/README.md) is a manual one-off: name it to use it.
        chosen = [pair for pair in found if FIXTURE_WORKFLOW_MARK not in pair[1]["attributes"].get("name", "").lower()]
    if len(chosen) != 1:
        names = ", ".join("'{}' ({})".format(w["attributes"].get("name"), w["id"]) for _, w in found) or "none"
        raise Failure("{} workflow(s) match {}; the workflows are: {}".format(len(chosen), repr(name) if name else "(no name)", names))
    return chosen[0]


def runs(client, workflow_id, limit):
    """The workflow's build runs, newest first. Asked of the API sorted by number; if the endpoint refuses the sort, all of them
    are read and sorted here (unverified against the live API when this was written, 1 November 2026)."""
    try:
        return client.get_all("/v1/ciWorkflows/{}/buildRuns?sort=-number".format(workflow_id), limit=limit)
    except Failure as failure:
        if "HTTP 400" not in str(failure):
            raise
    every = client.get_all("/v1/ciWorkflows/{}/buildRuns".format(workflow_id))
    every.sort(key=lambda run: run["attributes"].get("number") or 0, reverse=True)
    return every[:limit] if limit is not None else every


def find_run(client, workflow_id, ref):
    if ref.isdigit():
        for run in runs(client, workflow_id, None):
            if str(run["attributes"].get("number")) == ref:
                return run
        raise Failure("no build run number {} in this workflow".format(ref))
    return client.request("GET", "/v1/ciBuildRuns/{}".format(ref))["data"]


def describe_run(run):
    a = run["attributes"]
    commit = (a.get("sourceCommit") or {}).get("commitSha", "")[:9]
    counts = a.get("issueCounts") or {}
    return "#{:<4} {:<9} {:<10} commit {:<9} created {}  errors {} warnings {} test failures {}".format(
        a.get("number"), a.get("executionProgress", ""), a.get("completionStatus") or "-", commit or "?",
        a.get("createdDate", "")[:16], counts.get("errors", 0), counts.get("warnings", 0), counts.get("testFailures", 0))


# MARK: - Commands


def cmd_workflows(client, args):
    for product in client.get_all("/v1/ciProducts"):
        print("product {} ({})".format(product["attributes"].get("name"), product["id"]))
        for item in client.get_all("/v1/ciProducts/{}/workflows".format(product["id"])):
            a = item["attributes"]
            print("  workflow '{}' ({}) enabled={}".format(a.get("name"), item["id"], a.get("isEnabled")))


def cmd_runs(client, args):
    _, wf = workflow(client, args.workflow)
    for run in runs(client, wf["id"], args.limit):
        print(describe_run(run) + "  id " + run["id"])


def cmd_show(client, args):
    _, wf = workflow(client, args.workflow)
    run = find_run(client, wf["id"], args.run)
    print(describe_run(run))
    message = ((run["attributes"].get("sourceCommit") or {}).get("message") or "").splitlines()
    if message:
        print("  commit message: " + message[0])
    for action in client.get_all("/v1/ciBuildRuns/{}/actions".format(run["id"])):
        a = action["attributes"]
        print("action '{}' {} {} {}".format(a.get("name"), a.get("actionType"), a.get("executionProgress"), a.get("completionStatus") or "-"))
        for issue in client.get_all("/v1/ciBuildActions/{}/issues".format(action["id"])):
            i = issue["attributes"]
            source = i.get("fileSource") or {}
            where = "{}:{}".format(source.get("path", ""), source.get("lineNumber", "")) if source else ""
            print("  {:<16} {} {}".format(i.get("issueType", ""), (i.get("message") or "").strip(), where).rstrip())
        if a.get("actionType") == "TEST":
            for result in client.get_all("/v1/ciBuildActions/{}/testResults".format(action["id"])):
                r = result["attributes"]
                if r.get("status") not in ("SUCCESS", "SKIPPED", "EXPECTED_FAILURE"):
                    print("  TEST {} {}.{}: {}".format(r.get("status"), r.get("className"), r.get("name"), (r.get("message") or "").strip()))


def cmd_logs(client, args):
    _, wf = workflow(client, args.workflow)
    run = find_run(client, wf["id"], args.run)
    out = args.out or tempfile.mkdtemp(prefix="xcode-cloud-logs-")
    os.makedirs(out, exist_ok=True)
    error_line = re.compile(r"error:|Fatal error|unexpected signal|recorded an issue|failed after|exited with code|\*\* .* FAILED \*\*")
    for action in client.get_all("/v1/ciBuildRuns/{}/actions".format(run["id"])):
        name = action["attributes"].get("name", action["id"])
        for artifact in client.get_all("/v1/ciBuildActions/{}/artifacts".format(action["id"])):
            a = artifact["attributes"]
            if a.get("fileType") != "LOG_BUNDLE" or not a.get("downloadUrl"):
                continue
            target = os.path.join(out, re.sub(r"[^A-Za-z0-9._-]+", "_", name))
            try:
                with urllib.request.urlopen(a["downloadUrl"], timeout=300) as response:
                    archive = zipfile.ZipFile(io.BytesIO(response.read()))
            except urllib.error.URLError as error:
                host = urllib.parse.urlparse(a["downloadUrl"]).hostname
                raise Failure("could not download the log bundle from {}: {} (allow that host in the network policy)".format(host, error))
            archive.extractall(target)
            print("== action '{}': {} unpacked into {}".format(name, a.get("fileName"), target))
            for root, _, files in os.walk(target):
                for file in sorted(files):
                    path = os.path.join(root, file)
                    try:
                        with open(path, encoding="utf-8", errors="replace") as handle:
                            lines = handle.read().splitlines()
                    except OSError:
                        continue
                    relative = os.path.relpath(path, out)
                    if "ci_" in file and file.endswith((".log", ".txt")):
                        print("-- {} (last {} lines)".format(relative, args.tail))
                        for line in lines[-args.tail:]:
                            print("   " + line)
                    hits = [line for line in lines if error_line.search(line)]
                    if hits:
                        print("-- {}: {} line(s) naming an error (at most 40)".format(relative, len(hits)))
                        for line in hits[:40]:
                            print("   " + line.strip()[:300])
    print("logs in " + out)


def cmd_start(client, args):
    _, wf = workflow(client, args.workflow)
    repository = client.request("GET", "/v1/ciWorkflows/{}/repository".format(wf["id"]))["data"]
    wanted = {args.branch, "refs/heads/" + args.branch}
    reference = None
    for item in client.get_all("/v1/scmRepositories/{}/gitReferences".format(repository["id"])):
        a = item["attributes"]
        if a.get("kind") == "BRANCH" and (a.get("name") in wanted or a.get("canonicalName") in wanted):
            reference = item
            break
    if reference is None:
        raise Failure("the repository has no branch named {} (pushed?)".format(args.branch))
    body = {"data": {"type": "ciBuildRuns", "relationships": {
        "workflow": {"data": {"type": "ciWorkflows", "id": wf["id"]}},
        "sourceBranchOrTag": {"data": {"type": "scmGitReferences", "id": reference["id"]}},
    }}}
    run = client.request("POST", "/v1/ciBuildRuns", body)["data"]
    print("started " + describe_run(run) + "  id " + run["id"])


def cmd_selftest(args):
    with tempfile.TemporaryDirectory() as folder:
        key = os.path.join(folder, "key.pem")
        public = os.path.join(folder, "public.pem")
        subprocess.run(["openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256", "-out", key],
                       check=True, capture_output=True)
        subprocess.run(["openssl", "pkey", "-in", key, "-pubout", "-out", public], check=True, capture_output=True)
        with open(key) as handle:
            pem = handle.read()
        for variant in (pem, pem.strip().replace("\n", "\\n"),
                        "".join(line for line in pem.splitlines() if "-----" not in line)):
            jwt = token("KEYID12345", "issuer-0000", normalized_pem(variant), now=1_800_000_000)
            head, body, signature = jwt.split(".")
            raw = base64.urlsafe_b64decode(signature + "=" * (-len(signature) % 4))
            assert len(raw) == 64, "a JOSE ES256 signature is 64 bytes"
            # Back to DER and verify with openssl, so the conversion and the signature are both checked.
            def integer(part):
                part = part.lstrip(b"\x00") or b"\x00"
                if part[0] & 0x80:
                    part = b"\x00" + part
                return b"\x02" + bytes([len(part)]) + part
            sequence = integer(raw[:32]) + integer(raw[32:])
            der = b"\x30" + bytes([len(sequence)]) + sequence
            signature_file = os.path.join(folder, "sig.der")
            with open(signature_file, "wb") as handle:
                handle.write(der)
            verified = subprocess.run(["openssl", "dgst", "-sha256", "-verify", public, "-signature", signature_file],
                                      input=(head + "." + body).encode(), capture_output=True)
            assert verified.returncode == 0, verified.stderr.decode()
            claims = json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
            assert claims == {"iss": "issuer-0000", "iat": 1_800_000_000, "exp": 1_800_000_900, "aud": "appstoreconnect-v1"}, claims
            header = json.loads(base64.urlsafe_b64decode(head + "=" * (-len(head) % 4)))
            assert header == {"alg": "ES256", "kid": "KEYID12345", "typ": "JWT"}, header
    # A short integer (leading zero bytes) still makes 32 bytes.
    assert der_to_raw(b"\x30\x08\x02\x02\x00\x81\x02\x02\x01\x02") == b"\x00" * 31 + b"\x81" + b"\x00" * 30 + b"\x01\x02"
    print("selftest: ES256 tokens verify under three key encodings; the DER conversion pads short integers")


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("workflows")
    p = sub.add_parser("runs")
    p.add_argument("--workflow")
    p.add_argument("--limit", type=int, default=10)
    p = sub.add_parser("show")
    p.add_argument("run")
    p.add_argument("--workflow")
    p = sub.add_parser("logs")
    p.add_argument("run")
    p.add_argument("--workflow")
    p.add_argument("--out")
    p.add_argument("--tail", type=int, default=60)
    p = sub.add_parser("start")
    p.add_argument("--branch", required=True)
    p.add_argument("--workflow")
    sub.add_parser("selftest")
    args = parser.parse_args()
    try:
        if args.command == "selftest":
            cmd_selftest(args)
            return 0
        client = Client()
        {"workflows": cmd_workflows, "runs": cmd_runs, "show": cmd_show, "logs": cmd_logs, "start": cmd_start}[args.command](client, args)
    except Failure as failure:
        print("xcode-cloud: " + str(failure), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
