"""Reads the DataMall key from src/Secrets.xcconfig and calls the API. Never prints the key."""
import json, pathlib, re, ssl, time, urllib.error, urllib.parse, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
BASE = "https://datamall2.mytransport.sg/ltaodataservice"
PAGE = 500
# python.org builds of Python ship without root certificates, so use the ones in macOS.
TLS = ssl.create_default_context(cafile="/etc/ssl/cert.pem")


def key():
    text = (ROOT / "src/Secrets.xcconfig").read_text()
    match = re.search(r"^\s*LTA_DATAMALL_API_KEY\s*=\s*(\S+)\s*$", text, re.M)
    if not match or match[1] == "your-key":
        raise SystemExit("src/Secrets.xcconfig has no LTA_DATAMALL_API_KEY")
    return match[1]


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
