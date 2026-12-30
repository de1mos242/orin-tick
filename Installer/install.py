#!/usr/bin/env python3
"""Install the unsigned Orin Tick release using local Xcode development signing."""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parent
URL = "https://github.com/de1mos242/orin-tick/releases/latest/download/OrinTick-unsigned.ipa"
WIDGET = Path("PlugIns/OrinTickIsland.appex")


def run(*args, capture=False, cwd=None):
    return subprocess.run(args, check=True, cwd=cwd,
                          stdout=subprocess.PIPE if capture else None).stdout


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def unpack(ipa, folder):
    with zipfile.ZipFile(ipa) as archive:
        require(sum(f.file_size for f in archive.infolist()) < 128 * 1024**2, "Unexpected IPA size.")
        for f in archive.infolist():
            path = Path(f.filename)
            require(path.parts[:1] == ("Payload",) and ".." not in path.parts
                    and not stat.S_ISLNK(f.external_attr >> 16), "Unexpected archive entry.")
        archive.extractall(folder)
    app = folder / "Payload/OrinTick.app"
    require(list(app.glob("PlugIns/*")) == [app / WIDGET], "Expected exactly one Orin Tick widget.")
    for bundle, suffix in [(app, ""), (app / WIDGET, ".Island")]:
        info = plistlib.loads((bundle / "Info.plist").read_bytes())
        require(info["CFBundleIdentifier"] == "com.de1mos242.OrinTick" + suffix
                and info["CFBundleExecutable"] == bundle.stem, "Wrong application or extension.")
        (bundle / bundle.stem).chmod(0o755)
    return app


def choose_device():
    devices = json.loads(run("xcrun", "xcdevice", "list", capture=True))
    phones = [d for d in devices if not d.get("simulator") and d.get("available")
              and d.get("modelCode", "").startswith("iPhone")]
    require(phones, "Connect and unlock your iPhone, trust this Mac and enable Developer Mode.")
    if len(phones) == 1:
        print(f"Using {phones[0]['name']}")
        return phones[0]["identifier"]
    for i, d in enumerate(phones, 1):
        print(f"{i}. {d['name']} ({d['identifier']})")
    choice = input("iPhone number [1]: ").strip() or "1"
    require(choice.isdigit() and 1 <= int(choice) <= len(phones), "Invalid selection.")
    return phones[int(choice)-1]["identifier"]


def provision(tmp, team, device, check):
    work = tmp / "Signing"
    work.mkdir()
    for name in ("App.swift", "Widget.swift", "Shared.swift", "Widget.plist"):
        shutil.copyfile(ROOT / name, work / name)
    project = work / "Signing.xcodeproj"
    project.mkdir()
    shutil.copyfile(ROOT / project.name / "project.pbxproj", project / "project.pbxproj")
    scheme = Path("xcshareddata/xcschemes/OrinTick.xcscheme")
    (project / scheme).parent.mkdir(parents=True)
    shutil.copyfile(ROOT / project.name / scheme, project / scheme)
    flags = ["CODE_SIGNING_ALLOWED=NO"] if check else [
        "-allowProvisioningUpdates", "-allowProvisioningDeviceRegistration"]
    run("xcodebuild", "-quiet", "-project", project, "-scheme", "OrinTick",
        "-configuration", "Release", "-derivedDataPath", tmp / "Derived",
        "-destination", "generic/platform=iOS" if check else "platform=iOS,id=" + device,
        "DEVELOPMENT_TEAM=" + team, "CODE_SIGN_STYLE=Automatic", *flags, "build")
    host = tmp / "Derived/Build/Products/Release-iphoneos/OrinTick.app"
    require((host / WIDGET / "Info.plist").is_file(), "Signing helper did not produce both targets.")
    return host


def read_entitlements(helper):
    return plistlib.loads(run("codesign", "-d", "--entitlements", "-", "--xml", helper, capture=True))


def sign(bundle, helper, team, device, tmp):
    info_path = bundle / "Info.plist"
    info = plistlib.loads(info_path.read_bytes())
    identifier = plistlib.loads((helper / "Info.plist").read_bytes())["CFBundleIdentifier"]
    profile = helper / "embedded.mobileprovision"
    details = plistlib.loads(run("security", "cms", "-D", "-i", profile, capture=True))
    require(team in details["TeamIdentifier"] and device in details.get("ProvisionedDevices", []),
            "Profile does not match your team and device.")
    entitlements = read_entitlements(helper)
    require(entitlements["application-identifier"].endswith("." + identifier)
            and entitlements["com.apple.developer.team-identifier"] == team, "Unexpected signing identity.")
    identities = run("security", "find-identity", "-v", "-p", "codesigning", capture=True).decode()
    fingerprints = [hashlib.sha1(cert).hexdigest().upper() for cert in details["DeveloperCertificates"]]
    identity = next((f for f in fingerprints if f in identities), None)
    require(identity, "No matching Apple Development identity in your keychain.")
    info["CFBundleIdentifier"] = identifier
    info_path.write_bytes(plistlib.dumps(info, fmt=plistlib.FMT_BINARY))
    shutil.copyfile(profile, bundle / "embedded.mobileprovision")
    rights = tmp / (bundle.name + ".plist")
    rights.write_bytes(plistlib.dumps(entitlements))
    for framework in (bundle / "Frameworks").glob("*"):
        if framework.suffix in (".framework", ".dylib"):
            run("codesign", "--force", "--sign", identity, framework)
    run("codesign", "--force", "--sign", identity, "--entitlements", rights,
        "--generate-entitlement-der", bundle)
    print(bundle.name, "profile expires", details["ExpirationDate"], "UTC")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", nargs="?", type=Path, help="Local unsigned IPA (default: latest release)")
    parser.add_argument("--team", help="Personal Team ID, ten letters or digits")
    parser.add_argument("--check", action="store_true", help="Validate the IPA and helper without signing or installing")
    args = parser.parse_args()
    require(sys.platform == "darwin", "Run on macOS with Xcode 26 or newer.")
    with tempfile.TemporaryDirectory(prefix="orin-") as directory:
        tmp = Path(directory)
        ipa = args.ipa or tmp / "release.ipa"
        if not args.ipa:
            run("curl", "--proto", "=https", "--proto-redir", "=https", "-fLsS", "-o", ipa, URL)
        app = unpack(ipa, tmp)
        if args.check:
            host = provision(tmp, "AAAAAAAAAA", "", True)
            # Exercise the entitlement reader on an ad hoc signature without a personal account.
            fixture = tmp / "fixture.plist"
            rights = {"get-task-allow": True}
            fixture.write_bytes(plistlib.dumps(rights))
            binary = host / "OrinTick"
            run("codesign", "--force", "--sign", "-", "--entitlements", fixture, binary)
            require(read_entitlements(binary) == rights, "Could not read back the test entitlements.")
            print("IPA and unsigned helper build verified.")
            return
        device = choose_device()
        team = (args.team or input("Personal Team ID (not your employer's team): ")).strip().upper()
        require(re.fullmatch("[A-Z0-9]{10}", team), "Expected a ten-character Apple Team ID.")
        host = provision(tmp, team, device, False)
        sign(app / WIDGET, host / WIDGET, team, device, tmp)
        sign(app, host, team, device, tmp)
        run("codesign", "--verify", "--deep", "--strict", app)
        run("xcrun", "devicectl", "device", "install", "app", "--device", device, app)


if __name__ == "__main__":
    try:
        main()
    except (subprocess.CalledProcessError, OSError, ValueError, KeyError, zipfile.BadZipFile) as error:
        sys.exit(f"Installation stopped: {error}")
