"""Reads the DataMall key from the login keychain, like the app build, and calls the API. Never prints the key."""
import json, ssl, subprocess, time, urllib.error, urllib.parse, urllib.request

BASE = "https://datamall2.mytransport.sg/ltaodataservice"
PAGE = 500
# python.org builds of Python ship without root certificates, so use the ones in macOS.
TLS = ssl.create_default_context(cafile="/etc/ssl/cert.pem")


def key():
    found = subprocess.run(["security", "find-generic-password", "-s", "lta-datamall-api-key", "-w"], capture_output=True, text=True)
    if not found.stdout.strip():
        raise SystemExit(f"No LTA DataMall key. security exited with {found.returncode}. {found.stderr.strip()} Run this and paste the key: security add-generic-password -U -a datamall -s lta-datamall-api-key -w")
    return found.stdout.strip()


def get(path, _key=None, retries=3, **params):
    query = urllib.parse.urlencode(params, safe="$")
    request = urllib.request.Request(f"{BASE}/{path}?{query}", headers={"AccountKey": _key or key()})
    for attempt in range(retries + 1):
        try:
            with urllib.request.urlopen(request, timeout=30, context=TLS) as response:
                return json.load(response)
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError):
            if attempt == retries:
                raise
            time.sleep(2**attempt)
