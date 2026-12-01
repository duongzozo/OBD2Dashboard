"""Prints the UDID of an available simulator whose name starts with the given
prefix (for example "iPad" or "iPhone"), on the newest installed iOS runtime
that the selected Xcode can run, meaning one no newer than its simulator SDK."""
import json
import re
import subprocess
import sys

prefix = sys.argv[1]
devices = json.loads(subprocess.check_output(
    ["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]


def runtime_version(key):
    match = re.search(r"iOS-(\d+)-(\d+)", key)
    return tuple(int(part) for part in match.groups()) if match else None


sdk = subprocess.check_output(
    ["xcrun", "--sdk", "iphonesimulator", "--show-sdk-version"], text=True).strip()
sdk_version = tuple(int(part) for part in (sdk.split(".") + ["0"])[:2])

runtimes = sorted((key for key in devices
                   if runtime_version(key) and runtime_version(key) <= sdk_version),
                  key=runtime_version, reverse=True)
for runtime in runtimes:
    for device in devices[runtime]:
        if device["name"].startswith(prefix):
            print(f"{device['name']} on {runtime}", file=sys.stderr)
            print(device["udid"])
            sys.exit(0)
sys.exit(f"No available {prefix} simulator")
