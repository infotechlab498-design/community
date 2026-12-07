"""Write ephemeral Android signing files, or check a bundle's certificate."""
import argparse
import base64
import binascii
import os
from pathlib import Path
import re


def fingerprint(value):
    cleaned = re.sub(r"[:\s]", "", value).upper()
    if not re.fullmatch(r"[0-9A-F]{64}", cleaned):
        raise SystemExit("Set PLAY_UPLOAD_CERT_SHA256 to the Play upload certificate SHA-256.")
    return cleaned


def java_property(value):
    if not value or any(c in value for c in "\r\n\0"):
        raise SystemExit("A signing value is missing or contains a newline.")
    result = []
    for ch in value:
        codepoint = ord(ch)
        if ch in "\\ :=#!":
            result.append("\\" + ch)
        elif 0x21 <= codepoint <= 0x7e:
            result.append(ch)
        else:
            data = ch.encode("utf-16-be")
            result.extend("\\u" + data[i:i+2].hex() for i in range(0, len(data), 2))
    return "".join(result)


def verify_bundle_certificate(path, expected):
    report = path.read_text()
    if len(re.findall(r"(?m)^Signer #\d+:", report)) != 1:
        raise SystemExit("Expected exactly one signer on the Android bundle.")
    match = re.search(r"(?m)^\s*SHA256:\s*([0-9A-Fa-f:]+)\s*$", report)
    if not match or fingerprint(match.group(1)) != expected:
        raise SystemExit("Bundle signer does not match the current Play upload certificate.")
    print("Bundle signer matches the registered Play upload certificate.")


def write_signing_files():
    key = Path(os.environ["RUNNER_TEMP"]) / "neighborhub-upload-keystore"
    props = {"storeFile": str(key), "storePassword": os.environ.get("UPLOAD_STORE_PASSWORD", ""),
             "keyAlias": os.environ.get("UPLOAD_KEY_ALIAS", ""),
             "keyPassword": os.environ.get("UPLOAD_KEY_PASSWORD", "")}
    properties = "".join(f"{k}={java_property(v)}\n" for k, v in props.items())
    try:
        raw = base64.b64decode("".join(os.environ.get("UPLOAD_KEYSTORE_B64", "").split()), validate=True)
    except (binascii.Error, ValueError):
        raise SystemExit("Android upload keystore secret is not valid Base64.") from None
    if not raw:
        raise SystemExit("Set the Android upload keystore secret.")
    os.umask(0o077)
    with key.open("xb") as f:
        f.write(raw)
    with Path("android/key.properties").open("x", encoding="ascii") as f:
        f.write(properties)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify-bundle-cert", type=Path)
    args = parser.parse_args()
    cert = fingerprint(os.environ.get("UPLOAD_CERT_SHA256", ""))
    if args.verify_bundle_cert:
        verify_bundle_certificate(args.verify_bundle_cert, cert)
    else:
        write_signing_files()
