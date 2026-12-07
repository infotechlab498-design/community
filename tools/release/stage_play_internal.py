"""Upload one AAB and stage an internal draft; never roll out or send for review."""
import argparse
import json
import os
from pathlib import Path

PACKAGE = "com.neighborhub1.app"
TRACK = "internal"
HOST = "https://androidpublisher.googleapis.com"
API = f"{HOST}/androidpublisher/v3/applications/{PACKAGE}/edits"
UPLOAD = f"{HOST}/upload/androidpublisher/v3/applications/{PACKAGE}/edits"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"


def stage(session, bundle, version):
    def request(method, endpoint, **kwargs):
        try:
            response = session.request(method, endpoint, timeout=(15, 180),
                                       allow_redirects=False, **kwargs)
        except Exception:
            raise SystemExit("Play API request failed in transit. Check Play Console before retrying.") from None
        if not 200 <= response.status_code < 300:
            raise SystemExit(
                f"Play API refused {method} ({response.status_code}). "
                "Check the app-specific permissions and Play Console release state. "
                "Do not retry by enabling automatic review."
            )
        return response.json() if response.content else {}

    edit = request("POST", API, json={})["id"]
    path = f"{API}/{edit}"
    existing = request("GET", f"{path}/bundles").get("bundles", [])
    tracks = request("GET", f"{path}/tracks").get("tracks", [])
    known = [int(info["versionCode"]) for info in existing]
    known.extend(int(code) for track in tracks for release in track.get("releases", [])
                 for code in release.get("versionCodes", []))
    if known and version <= max(known):
        raise SystemExit(f"Choose a version code above the highest code found on Play ({max(known)}).")
    internal = next((t for t in tracks if t.get("track") == TRACK), {})
    if any(r.get("status") != "completed" for r in internal.get("releases", [])):
        raise SystemExit("An unfinished Internal Testing release already exists. Handle it in Play Console first.")
    with bundle.open("rb") as f:
        uploaded = request("POST", f"{UPLOAD}/{edit}/bundles",
                           params={"uploadType": "media"},
                           headers={"Content-Type": "application/octet-stream"}, data=f)
    if int(uploaded["versionCode"]) != version:
        raise SystemExit("Uploaded version code does not match the requested release. Nothing was committed.")
    request("PUT", f"{path}/tracks/{TRACK}", json={
        "track": TRACK,
        "releases": [*internal.get("releases", []),
                     {"name": f"Internal test {version}", "versionCodes": [str(version)], "status": "draft"}],
    })
    request("POST", f"{path}:commit", params={"changesNotSentForReview": "true"})
    print(f"Version {version} staged as a draft on {TRACK}; no rollout was requested.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("version", type=int)
    args = parser.parse_args()
    if not args.bundle.is_file() or not 1 <= args.version <= 2_100_000_000:
        raise SystemExit("Supply a valid AAB and Android version code.")
    if os.environ.get("GITHUB_REF") != "refs/heads/main":
        raise SystemExit("Play staging is restricted to reviewed main.")
    from google.auth.transport.requests import AuthorizedSession
    from google.oauth2 import service_account
    try:
        info = json.loads(os.environ["PLAY_INTERNAL_SERVICE_ACCOUNT_JSON"])
        credentials = service_account.Credentials.from_service_account_info(info, scopes=[SCOPE])
    except (KeyError, TypeError, ValueError):
        raise SystemExit("Set a valid Play service account credential in GitHub Secrets.") from None
    with AuthorizedSession(credentials) as session:
        stage(session, args.bundle, args.version)


if __name__ == "__main__":
    main()
