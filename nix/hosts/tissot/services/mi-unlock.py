"""mi-unlock - ask Xiaomi for the bootloader unlock permission the moment the
daily quota opens.

HyperOS unlocks a bootloader only for an account that was granted the
permission in the Xiaomi Community app ("Unlock bootloader" > "Apply for
unlocking"). The applications are counted per day and the count is used up
within a second of 00:00 Beijing time, so the button has to be pressed exactly
then. This sends what the button sends, POST .../apply/bl-auth, from a machine
that is awake at that hour and can time it.

  mi-unlock login    sign in once: prints a link to open in a browser
  mi-unlock state    what Xiaomi says about the account now
  mi-unlock apply    wait for the next 00:00 (GMT+8) and apply

The requests are the Community app's own, as the MiForge tools (migate,
MiCommunityTool) worked them out. Nothing here unlocks anything: with the
permission granted, the phone is still unlocked by hand, with the unlock tool.
"""
import argparse
import base64
import hashlib
import json
import os
import socket
import struct
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote

import requests

ACCOUNT = "https://account.xiaomi.com"
API = "https://sgp-api.buy.mi.com/bbs/api/global"
# The Community's service id in the Xiaomi account.
SID = "18n_bbs_global"
BEIJING = timezone(timedelta(hours=8))
# The Community app the phone has; the API wants a version in the cookie.
APP_NAME = os.environ.get("MI_UNLOCK_APP_NAME", "5.4.41")
APP_CODE = os.environ.get("MI_UNLOCK_APP_CODE", "500441")

SESSION = Path(os.environ.get(
    "MI_UNLOCK_SESSION", "~/.config/mi-unlock/session.json")).expanduser()
# Written once the permission is there; the timer's unit stops at its sight.
GRANTED = Path(os.environ.get(
    "MI_UNLOCK_GRANTED", "~/.local/state/mi-unlock/granted")).expanduser()
# A command that takes the message as its last argument, e.g. "ntfy-cmd claude".
NOTIFY = os.environ.get("MI_UNLOCK_NOTIFY", "").split()

NTP_SERVERS = ["time.cloudflare.com", "pool.ntp.org", "time.google.com"]


def say(text, notify=False):
    print(text, flush=True)
    if notify and NOTIFY:
        try:
            subprocess.run(NOTIFY + ["mi-unlock: " + text], timeout=30, check=False)
        except (OSError, subprocess.SubprocessError) as e:
            print(f"notify failed: {e}", flush=True)


def account_session():
    s = requests.Session()
    s.headers.update({
        "User-Agent": "Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0",
        "Accept": "application/json;charset=UTF-8",
        "Accept-Language": "en-US,en;q=0.9",
    })
    return s


def account_json(response):
    """The account site prefixes its JSON with &&&START&&&."""
    response.raise_for_status()
    return json.loads(response.text[11:])


def login(_args):
    """Sign in by link: the account site hands out a URL, the browser that
    opens it does the signing in (password, 2FA, captcha), and the long poll
    returns when it is done, with the cookies of a session."""
    s = account_session()
    first = account_json(s.get(f"{ACCOUNT}/pass/serviceLogin",
                               params={"sid": SID, "_json": "true"}, timeout=30))
    params = {
        "sid": SID,
        "serviceParam": first["serviceParam"],
        "qs": first["qs"],
        "callback": first["callback"],
        "_sign": first["_sign"],
        "_json": "False",
    }
    poll = account_json(s.get(f"{ACCOUNT}/longPolling/loginUrl", params=params, timeout=30))
    print("Open this in a browser and sign in to the Xiaomi account:\n", flush=True)
    print(poll["loginUrl"], flush=True)
    print(f"\nWaiting, {poll['timeout']} s at most ...", flush=True)
    try:
        done = account_json(s.get(poll["lp"], timeout=poll["timeout"] + 10))
    except requests.Timeout:
        sys.exit("nobody signed in through the link in time; run it again")

    cookies = s.cookies.get_dict()
    session = {k: str(cookies.get(k) or done.get(k) or "")
               for k in ("deviceId", "passToken", "userId")}
    missing = [k for k, v in session.items() if not v]
    if missing:
        sys.exit(f"no {', '.join(missing)} after the login; the answer was: "
                 f"{ {k: v for k, v in done.items() if 'oken' not in k} }")
    SESSION.parent.mkdir(parents=True, exist_ok=True)
    SESSION.touch(mode=0o600)
    SESSION.chmod(0o600)
    SESSION.write_text(json.dumps(session))
    print(f"Signed in as {session['userId']}; the session is in {SESSION}")


def community():
    """A session that speaks to the Community API as the app does: the
    account's session buys a service token for it."""
    try:
        session = json.loads(SESSION.read_text())
    except (OSError, ValueError):
        sys.exit(f"not signed in ({SESSION}): run `mi-unlock login`")

    s = account_session()
    for k, v in session.items():
        s.cookies.set(k, v)
    ticket = account_json(s.get(f"{ACCOUNT}/pass/serviceLogin",
                                params={"sid": SID, "_json": "true"}, timeout=30))
    nonce, ssecurity = ticket.get("nonce"), ticket.get("ssecurity")
    if not nonce or not ssecurity or not ticket.get("location"):
        say("the Xiaomi session has expired: run `mi-unlock login`", notify=True)
        sys.exit(1)
    sign = quote(base64.b64encode(
        hashlib.sha1(f"nonce={nonce}&{ssecurity}".encode()).digest()))
    s.get(f"{ticket['location']}&clientSign={sign}", timeout=30).raise_for_status()
    token = s.cookies.get_dict().get("new_bbs_serviceToken")
    if not token:
        say("Xiaomi gave no Community token for the session", notify=True)
        sys.exit(1)

    api = requests.Session()
    api.headers.update({
        "User-Agent": "okhttp/4.12.0",
        "Accept": "application/json",
        "Accept-Encoding": "gzip",
        "Content-Type": "application/json; charset=utf-8",
        "Cookie": (f"new_bbs_serviceToken={token};versionCode={APP_CODE};"
                   f"versionName={APP_NAME};deviceId={session['deviceId']};"),
    })
    return api


def api_data(response):
    body = response.json()
    if body.get("code") != 0:
        raise RuntimeError(f"the API said {body.get('code')}: {body.get('msg')}")
    return body.get("data") or {}


def read_state(api):
    """(granted, may apply, text)"""
    data = api_data(api.get(f"{API}/user/bl-switch/state", timeout=15))
    deadline = data.get("deadline_format", "")
    if data.get("is_pass") == 1:
        return True, False, f"permission granted, valid until {deadline} Beijing time (mm/dd/yyyy)"
    if data.get("button_state") == 1:
        return False, True, "no permission yet; an application can be sent"
    if data.get("button_state") == 2:
        return False, False, f"the account is held back; no application before {deadline} (mm/dd)"
    return False, False, "the account must be registered for over 30 days"


APPLY_RESULTS = {
    1: "application accepted",
    2: "the account is held back; try again after {deadline} (mm/dd)",
    3: "quota reached; next try after {deadline} (GMT+8)",
    4: "the account is held back; try again after {deadline} (mm/dd)",
    5: "application failed; try again later",
    6: "asked to try again in a minute",
    7: "asked to try again later",
}


def state(_args):
    granted, _, text = read_state(community())
    print(text)
    if granted:
        mark_granted()


def mark_granted():
    GRANTED.parent.mkdir(parents=True, exist_ok=True)
    GRANTED.touch()


def clock_offset():
    """Seconds the true time is ahead of this machine's clock, by SNTP. The
    phone the service runs on keeps time well enough for everything but
    this."""
    for host in NTP_SERVERS:
        try:
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
                sock.settimeout(3)
                sent = time.time()
                sock.sendto(b"\x1b" + 47 * b"\0", (host, 123))
                packet, _ = sock.recvfrom(48)
                received = time.time()
            seconds, fraction = struct.unpack("!II", packet[40:48])
            if seconds == 0:
                continue
            # 1900 to 1970.
            server = seconds - 2208988800 + fraction / 2**32
            return server - (sent + received) / 2
        except (OSError, struct.error):
            continue
    print("no NTP server answered; trusting the system clock", flush=True)
    return 0.0


def apply(args):
    api = community()
    granted, may_apply, text = read_state(api)
    print(text, flush=True)
    if granted:
        mark_granted()
        say(text, notify=True)
        return
    if not may_apply:
        say(text, notify=True)
        return

    offset = clock_offset()

    def now():
        return time.time() + offset

    here = datetime.fromtimestamp(now(), BEIJING)
    target = (here + timedelta(days=1)).replace(hour=0, minute=0, second=0, microsecond=0)
    wait = target.timestamp() - now()
    print(f"clock is off by {-offset:+.3f} s; {wait:.0f} s to {target:%m/%d %H:%M} (GMT+8)",
          flush=True)
    if wait > args.max_wait * 60:
        sys.exit(f"that is more than {args.max_wait} min away; start nearer the hour "
                 "(the token would go stale) or raise --max-wait")

    # Up to ten seconds before: sleep. Then open the connection the
    # application will travel on and time a request over it.
    time.sleep(max(0, target.timestamp() - now() - 10))
    api.get(f"{API}/user/bl-switch/state", timeout=15)
    started = time.monotonic()
    api.get(f"{API}/user/bl-switch/state", timeout=15)
    round_trip = time.monotonic() - started
    # The request should reach the server just after the hour: one that is
    # early is refused for the old day. Half the round trip is the way there.
    if args.lead_ms is None:
        lead = min(round_trip / 2, 1.0) - 0.03
    else:
        lead = args.lead_ms / 1000
    print(f"round trip {round_trip * 1000:.0f} ms; sending {lead * 1000:.0f} ms before the hour",
          flush=True)
    send_at = target.timestamp() - lead
    while True:
        left = send_at - now()
        if left <= 0:
            break
        time.sleep(left - 0.01 if left > 0.02 else 0.0002)

    text, result = "", None
    for attempt in range(1, args.tries + 1):
        sent = datetime.fromtimestamp(now(), BEIJING)
        try:
            data = api_data(api.post(f"{API}/apply/bl-auth", json={"is_retry": True}, timeout=15))
        except (requests.RequestException, RuntimeError, ValueError) as e:
            text, result = f"the application failed: {e}", None
            print(f"try {attempt}, sent {sent:%H:%M:%S.%f}: {text}", flush=True)
            continue
        result = data.get("apply_result")
        deadline = data.get("deadline_format", "")
        text = APPLY_RESULTS.get(result, f"unknown answer {data}").format(deadline=deadline)
        print(f"try {attempt}, sent {sent:%H:%M:%S.%f}: {text}", flush=True)
        # Refused with "after <the day we aimed at>": we were early, the
        # quota of that day is not open yet. Again, at once.
        if not (result == 3 and deadline.startswith(target.strftime("%m/%d"))):
            break

    if result == 1:
        granted, _, after = read_state(api)
        if granted:
            mark_granted()
        text = f"{text}; {after}"
    say(text, notify=True)


def main():
    parser = argparse.ArgumentParser(prog="mi-unlock", description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("login", help="sign in by a link opened in a browser").set_defaults(run=login)
    sub.add_parser("state", help="what Xiaomi says about the account").set_defaults(run=state)
    p = sub.add_parser("apply", help="apply at the next 00:00 (GMT+8)")
    p.add_argument("--lead-ms", type=float, default=None,
                   help="send this long before the hour (default: half the measured round trip)")
    p.add_argument("--tries", type=int, default=4,
                   help="applications to send while the answer says we were early")
    p.add_argument("--max-wait", type=float, default=20,
                   help="refuse to wait longer than this many minutes")
    p.set_defaults(run=apply)
    args = parser.parse_args()
    args.run(args)


if __name__ == "__main__":
    main()
