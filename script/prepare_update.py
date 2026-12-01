#!/usr/bin/env python3
"""Prepare a verified Sparkle feed next to a packaged Hydrogen DMG."""
import argparse
import base64
import html
import json
import plistlib
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from email.utils import format_datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPARKLE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", SPARKLE)


def read_package(dmg):
    with tempfile.TemporaryDirectory(prefix="hydrogen-update-") as mount:
        subprocess.run(["hdiutil", "attach", "-readonly", "-nobrowse", "-mountpoint", mount, dmg],
                       check=True, stdout=subprocess.DEVNULL)
        try:
            app = Path(mount) / "Hydrogen.app"
            subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
            info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
            version = info["CFBundleShortVersionString"]
            expected_name = f"Hydrogen-{version}-arm64.dmg"
            if dmg.name != expected_name or info["CFBundleIdentifier"] != "com.maxchang.MDrop":
                raise SystemExit("The disk image name or application identifier does not match the bundle.")
            notes = app / f"Contents/Resources/ReleaseNotes-{version}.json"
            return info, json.loads(notes.read_text())["announcement"]
        finally:
            subprocess.run(["hdiutil", "detach", mount], check=True, stdout=subprocess.DEVNULL)


def verify_signature(dmg, public_key, signature):
    # Verify against the installed client's public key, including when reusing a supplied signature.
    if len(base64.b64decode(signature, validate=True)) != 64:
        raise SystemExit("Invalid signature length.")
    swift = """
import CryptoKit
import Foundation
let args = CommandLine.arguments
let key = try Curve25519.Signing.PublicKey(rawRepresentation: Data(base64Encoded: args[2])!)
let bytes = try Data(contentsOf: URL(fileURLWithPath: args[1]), options: .mappedIfSafe)
guard key.isValidSignature(Data(base64Encoded: args[3])!, for: bytes) else { exit(1) }
"""
    subprocess.run(["xcrun", "swift", "-", dmg, public_key, signature], input=swift, text=True, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dmg", type=Path)
    parser.add_argument("--signature", help="Reuse the public Ed25519 signature for this exact DMG.")
    args = parser.parse_args()
    dmg = args.dmg.resolve()
    info, notes = read_package(dmg)
    version, build = info["CFBundleShortVersionString"], info["CFBundleVersion"]
    feed = ET.parse(ROOT / "appcast.xml")
    channel = feed.find("channel")
    builds = [int(item.findtext(f"{{{SPARKLE}}}version")) for item in channel.findall("item")]
    if builds and int(build) <= max(builds):
        raise SystemExit("The build number must exceed the builds in the published feed.")
    signature = args.signature
    if not signature:
        candidates = [ROOT / prefix / "sparkle/Sparkle/bin/sign_update" for prefix in
                      (".build/artifacts", "DerivedData/SourcePackages/artifacts")]
        signer = next(path for path in candidates if path.is_file())
        signature = subprocess.check_output([signer, "--account", info["CFBundleIdentifier"], "-p", dmg],
                                            text=True).strip()
    verify_signature(dmg, info["SUPublicEDKey"], signature)

    channel.find("title").text = "Hydrogen Updates"
    channel.find("link").text = "https://github.com/changmax9/hydrogen"
    channel.find("description").text = "Stable Hydrogen releases"
    item = ET.Element("item")
    channel.insert(list(channel).index(channel.find("item")) if builds else len(channel), item)
    ET.SubElement(item, "title").text = f"Hydrogen {version}"
    ET.SubElement(item, "pubDate").text = format_datetime(datetime.now(timezone.utc), usegmt=True)
    sections = []
    for label, body in (("简体中文", notes["localizations"]["zh-Hans"]["body"]), ("English", notes["body"])):
        sections.append(f"<h3>{label}</h3>")
        sections.extend(f"<p>{html.escape(paragraph)}</p>" for paragraph in body.split("\n\n"))
    ET.SubElement(item, "description").text = "".join(sections)
    for key, value in (("version", build), ("shortVersionString", version),
                       ("minimumSystemVersion", info["LSMinimumSystemVersion"])):
        ET.SubElement(item, f"{{{SPARKLE}}}{key}").text = value
    ET.SubElement(item, "enclosure", {
        "url": f"https://github.com/changmax9/hydrogen/releases/download/v{version}/{dmg.name}",
        "length": str(dmg.stat().st_size), "type": "application/octet-stream",
        f"{{{SPARKLE}}}edSignature": signature,
    })
    if dmg.parent == ROOT:
        raise SystemExit("The candidate feed belongs in the release directory.")
    output = dmg.with_name("appcast.xml")
    ET.indent(feed, space="    ")
    with tempfile.NamedTemporaryFile(dir=dmg.parent, delete=False) as temp:
        feed.write(temp, encoding="utf-8", xml_declaration=True)
    Path(temp.name).replace(output)
    print(output)


if __name__ == "__main__":
    main()
