# Reads (never changes) what App Store Connect says about our uploads and builds.
# The logs are public: print only versions, states and Apple's error texts.
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt

BUNDLE = "com.neoss75.clock"
now = int(time.time())
token = jwt.encode(
    {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
    open(sys.argv[1]).read(), algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]})


def get(path, **query):
    url = "https://api.appstoreconnect.apple.com/v1/" + path + "?" + urllib.parse.urlencode(query)
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"Authorization": "Bearer " + token}), timeout=30) as r:
            return json.load(r)["data"]
    except urllib.error.HTTPError as e:
        print(path.split("/")[-1], "HTTP", e.code, [x.get("detail") for x in json.load(e).get("errors", [])])
        return []


apps = [a for a in get("apps", **{"filter[bundleId]": BUNDLE}) if a["attributes"]["bundleId"] == BUNDLE]
print("apps with this bundle id:", len(apps))
for app in apps:
    for u in get(f"apps/{app['id']}/buildUploads", limit=10):
        a = u["attributes"]
        print("UPLOAD", a.get("cfBundleShortVersionString"), a.get("cfBundleVersion"), a.get("uploadedDate"),
              json.dumps(a.get("state"), ensure_ascii=False))
    for b in get("builds", **{"filter[app]": app["id"], "limit": 10}):
        a = b["attributes"]
        print("BUILD", a.get("version"), a.get("processingState"), a.get("uploadedDate"), "expired:", a.get("expired"))
