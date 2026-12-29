import json
import re
import sys


def runtime_version(runtime):
    match = re.search(r"iOS[- ](\d+)(?:[-.](\d+))?", runtime)
    if not match:
        return None
    return (int(match.group(1)), int(match.group(2) or 0))


def available_iphones(devices):
    for runtime, entries in devices.items():
        version = runtime_version(runtime)
        if version is None or not isinstance(entries, list):
            continue
        for device in entries:
            if not isinstance(device, dict):
                continue
            name = device.get("name") or ""
            udid = device.get("udid") or ""
            if not name.startswith("iPhone") or not udid:
                continue
            if device.get("isAvailable") is False:
                continue
            if device.get("availabilityError"):
                continue
            yield version, name, udid


def newest_ios_runtime(payload):
    best = None
    for runtime in payload.get("runtimes") or []:
        if not isinstance(runtime, dict):
            continue
        identifier = runtime.get("identifier") or ""
        name = runtime.get("name") or ""
        platform = runtime.get("platform") or ""
        if platform and platform != "iOS":
            continue
        if "SimRuntime.iOS" not in identifier and not name.startswith("iOS"):
            continue
        if runtime.get("isAvailable") is False:
            continue
        if runtime.get("availabilityError"):
            continue
        version_text = runtime.get("version") or name or identifier
        match = re.search(r"(\d+)(?:[.-](\d+))?", version_text)
        if not match or not identifier:
            continue
        version = (int(match.group(1)), int(match.group(2) or 0))
        if best is None or version > best[0]:
            best = (version, identifier)
    return best


def iphone_device_types(payload):
    ranked = []
    for device_type in payload.get("devicetypes") or []:
        if not isinstance(device_type, dict):
            continue
        identifier = device_type.get("identifier") or ""
        name = device_type.get("name") or ""
        if not name.startswith("iPhone") or not identifier:
            continue
        model = re.search(r"iPhone (\d+)", name)
        generation = int(model.group(1)) if model else 0
        if "Pro Max" in name:
            tier = 3
        elif "Pro" in name:
            tier = 2
        elif "mini" in name or name.endswith("e"):
            tier = 0
        else:
            tier = 1
        ranked.append(((generation, tier, name), identifier, name))
    ranked.sort(reverse=True)
    return [(identifier, name) for _, identifier, name in ranked]


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "best"
    payload = json.load(sys.stdin)
    if mode == "runtime":
        best = newest_ios_runtime(payload)
        if best is None:
            return 1
        print(best[1])
        return 0
    if mode == "devicetypes":
        device_types = iphone_device_types(payload)
        if not device_types:
            return 1
        for identifier, name in device_types:
            print(f"{identifier}\t{name}")
        return 0
    devices = payload.get("devices") or {}
    candidates = list(available_iphones(devices))
    if not candidates:
        return 1
    if mode == "first":
        print(candidates[0][2])
        return 0

    def rank(candidate):
        version, name, udid = candidate
        model = re.search(r"iPhone (\d+)", name)
        generation = int(model.group(1)) if model else 0
        pro = 1 if "Pro" in name else 0
        return (version, generation, pro, name)

    print(max(candidates, key=rank)[2])
    return 0


if __name__ == "__main__":
    sys.exit(main())
