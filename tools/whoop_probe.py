#!/usr/bin/env python3
"""
WHOOP API v2 runtime-behaviour probe (to be run by the project owner with a real
developer app; this session had no WHOOP client credentials).

Sub-commands
  pkce-test   : one-shot test of the three token-endpoint questions
                (a) code exchange with S256 code_verifier and NO client_secret
                (b) refresh_token without client_secret
                (c) full error bodies on failure
  poll        : every N minutes, GET /v2/cycle?limit=1, /v2/cycle/{id}/recovery,
                /v2/activity/sleep?limit=2 and append one JSON line per tick to
                a log file. Run >= 10 days, then `summarize`.
  raw         : GET an arbitrary API path once and pretty-print the JSON, e.g.
                `raw /v2/cycle?limit=2` for field-validation item 0 (which cycle
                records the morning settlement actually sees, and in what order).
  summarize   : per day: main-sleep end, first time recovery row seen, first time
                score_state == SCORED, whether PENDING_SCORE was observed,
                user_calibrating, updated_at changes (sleep edits); prints median
                and p90 of (first SCORED - sleep end).

Rate budget: 3 requests / 5 min = 864 req/day  (< 10,000/day, < 100/min).
Env: WHOOP_CLIENT_ID, WHOOP_CLIENT_SECRET (optional for pkce-test), WHOOP_REDIRECT_URI,
     WHOOP_TOKEN_JSON (path to a file holding {"access_token","refresh_token"}).
"""
import base64, hashlib, json, os, secrets, statistics, sys, time, urllib.parse, urllib.request
from datetime import datetime, timezone

AUTH = "https://api.prod.whoop.com/oauth/oauth2/auth"
TOKEN = "https://api.prod.whoop.com/oauth/oauth2/token"
API = "https://api.prod.whoop.com/developer"

def post_form(url, form):
    data = urllib.parse.urlencode(form).encode()
    req = urllib.request.Request(url, data=data, headers={"Content-Type": "application/x-www-form-urlencoded"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, r.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()

def get_json(path, token):
    req = urllib.request.Request(API + path, headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()

def pkce_test():
    cid = os.environ["WHOOP_CLIENT_ID"]; redirect = os.environ["WHOOP_REDIRECT_URI"]
    verifier = base64.urlsafe_b64encode(secrets.token_bytes(32)).rstrip(b"=").decode()
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
    state = secrets.token_urlsafe(16)
    q = dict(response_type="code", client_id=cid, redirect_uri=redirect, scope="offline read:recovery read:sleep read:cycles",
             state=state, code_challenge=challenge, code_challenge_method="S256")
    print("Open this URL, authorize, then paste the full callback URL:\n", AUTH + "?" + urllib.parse.urlencode(q))
    cb = input("callback URL> ").strip()
    code = urllib.parse.parse_qs(urllib.parse.urlparse(cb).query)["code"][0]
    print("\n(a) exchange WITHOUT client_secret, WITH code_verifier")
    st, body = post_form(TOKEN, dict(grant_type="authorization_code", code=code, redirect_uri=redirect, client_id=cid, code_verifier=verifier))
    print(st, body)
    if st != 200 and os.environ.get("WHOOP_CLIENT_SECRET"):
        print("\n(a') same code WITH client_secret + code_verifier (note: code may be single-use; re-authorize if invalid_grant)")
        st, body = post_form(TOKEN, dict(grant_type="authorization_code", code=code, redirect_uri=redirect, client_id=cid,
                                         client_secret=os.environ["WHOOP_CLIENT_SECRET"], code_verifier=verifier))
        print(st, body)
    if st == 200:
        tok = json.loads(body)
        print("\n(b) refresh WITHOUT client_secret")
        st2, body2 = post_form(TOKEN, dict(grant_type="refresh_token", refresh_token=tok["refresh_token"], client_id=cid, scope="offline"))
        print(st2, body2)
        if st2 != 200 and os.environ.get("WHOOP_CLIENT_SECRET"):
            print("\n(b') refresh WITH client_secret")
            st3, body3 = post_form(TOKEN, dict(grant_type="refresh_token", refresh_token=tok["refresh_token"], client_id=cid,
                                               client_secret=os.environ["WHOOP_CLIENT_SECRET"], scope="offline"))
            print(st3, body3)
            if st3 == 200: tok = json.loads(body3)
        else:
            tok = json.loads(body2)
        json.dump(tok, open(os.environ.get("WHOOP_TOKEN_JSON", "whoop_token.json"), "w"))

def refresh(tok):
    form = dict(grant_type="refresh_token", refresh_token=tok["refresh_token"], client_id=os.environ["WHOOP_CLIENT_ID"], scope="offline")
    if os.environ.get("WHOOP_CLIENT_SECRET"): form["client_secret"] = os.environ["WHOOP_CLIENT_SECRET"]
    st, body = post_form(TOKEN, form)
    if st != 200: raise SystemExit(f"refresh failed {st} {body}")
    tok = json.loads(body); tok["obtained_at"] = time.time()
    json.dump(tok, open(os.environ.get("WHOOP_TOKEN_JSON", "whoop_token.json"), "w")); return tok

def raw(path):
    tp = os.environ.get("WHOOP_TOKEN_JSON", "whoop_token.json"); tok = json.load(open(tp))
    if time.time() - tok.get("obtained_at", 0) > tok.get("expires_in", 3600) - 120: tok = refresh(tok)
    st, body = get_json(path, tok["access_token"])
    print(datetime.now(timezone.utc).isoformat(), "HTTP", st)
    print(json.dumps(body, indent=2, ensure_ascii=False) if isinstance(body, (dict, list)) else body)

def poll(minutes=5, log="whoop_poll.jsonl"):
    path = os.environ.get("WHOOP_TOKEN_JSON", "whoop_token.json"); tok = json.load(open(path))
    while True:
        if time.time() - tok.get("obtained_at", 0) > tok.get("expires_in", 3600) - 120: tok = refresh(tok)
        now = datetime.now(timezone.utc).isoformat()
        rec = {"t": now}
        st, cyc = get_json("/v2/cycle?limit=1", tok["access_token"]); rec["cycle"] = cyc if st == 200 else {"err": st, "body": cyc}
        if st == 200 and cyc.get("records"):
            cid = cyc["records"][0]["id"]
            st2, r = get_json(f"/v2/cycle/{cid}/recovery", tok["access_token"]); rec["recovery"] = r if st2 == 200 else {"err": st2}
        st3, sl = get_json("/v2/activity/sleep?limit=2", tok["access_token"]); rec["sleep"] = sl if st3 == 200 else {"err": st3, "body": sl}
        with open(log, "a") as f: f.write(json.dumps(rec) + "\n")
        print(now, "cycle", rec["cycle"].get("records", [{}])[0].get("id") if isinstance(rec["cycle"], dict) else None,
              "rec", (rec.get("recovery") or {}).get("score_state"), "sleep", [(s.get("end"), s.get("score_state"), s.get("nap")) for s in (rec["sleep"].get("records", []) if isinstance(rec["sleep"], dict) else [])])
        time.sleep(minutes * 60)

def summarize(log="whoop_poll.jsonl"):
    ticks = [json.loads(l) for l in open(log)]
    by_sleep = {}
    for tk in ticks:
        for s in (tk.get("sleep") or {}).get("records", []):
            if s.get("nap"): continue
            d = by_sleep.setdefault(s["id"], {"end": s["end"], "first_seen": tk["t"], "first_scored": None, "pending_seen": False, "updated": set(), "cal": None, "rec_first_seen": None, "rec_first_scored": None, "rec_updated": set()})
            d["updated"].add(s["updated_at"]); d["end"] = s["end"]
            if s["score_state"] == "PENDING_SCORE": d["pending_seen"] = True
            if s["score_state"] == "SCORED" and not d["first_scored"]: d["first_scored"] = tk["t"]
        r = tk.get("recovery")
        if isinstance(r, dict) and r.get("sleep_id") in by_sleep:
            d = by_sleep[r["sleep_id"]]
            d["rec_first_seen"] = d["rec_first_seen"] or tk["t"]; d["rec_updated"].add(r.get("updated_at"))
            if r.get("score_state") == "PENDING_SCORE": d["pending_seen"] = True
            if r.get("score_state") == "SCORED":
                d["rec_first_scored"] = d["rec_first_scored"] or tk["t"]; d["cal"] = (r.get("score") or {}).get("user_calibrating")
    lags = []
    P = lambda s: datetime.fromisoformat(s.replace("Z", "+00:00"))
    for sid, d in sorted(by_sleep.items(), key=lambda kv: kv[1]["end"]):
        lag = (P(d["rec_first_scored"]) - P(d["end"])).total_seconds() / 60 if d["rec_first_scored"] else None
        if lag is not None: lags.append(lag)
        print(f"sleep_end={d['end']} rec_first_seen={d['rec_first_seen']} rec_SCORED={d['rec_first_scored']} lag_min={lag} pending={d['pending_seen']} calibrating={d['cal']} sleep_updated_at_versions={len(d['updated'])} rec_updated_at_versions={len(d['rec_updated'])}")
    if lags:
        lags.sort(); print(f"\nn={len(lags)} median={statistics.median(lags):.0f} min  p90={lags[int(0.9*(len(lags)-1))]:.0f} min  max={lags[-1]:.0f} min (resolution = poll interval)")

if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "poll"
    {"pkce-test": pkce_test,
     "poll": lambda: poll(int(sys.argv[2]) if len(sys.argv) > 2 else 5),
     "raw": lambda: raw(sys.argv[2]),
     "summarize": summarize}[cmd]()
