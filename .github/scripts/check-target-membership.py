#!/usr/bin/env python3
import collections
import pathlib
import re
import sys

SHARED = {
    "Voya/Core/Design/Palette.swift": {"Voya", "VoyaWidgets"},
    "Voya/Core/Design/Typography.swift": {"Voya", "VoyaWidgets"},
    "Voya/Core/Localization/L10n.swift": {"Voya", "VoyaWidgets"},
    "Voya/Core/Localization/L10n+Support.swift": {"Voya", "VoyaWidgets"},
    "Voya/Domain/TripActivityAttributes.swift": {"Voya", "VoyaWidgets"},
    "VoyaWidgets/LiveActivityCarImage.swift": {"VoyaWidgets", "VoyaTests"},
    "VoyaWidgets/TripProgressTrack.swift": {"VoyaWidgets", "VoyaTests"},
}

ROOTS = {
    "Voya": "Voya",
    "VoyaWidgets": "VoyaWidgets",
    "VoyaTests": "VoyaTests",
    "VoyaUITests": "VoyaUITests",
}


def expected_targets(relative_path):
    if relative_path in SHARED:
        return SHARED[relative_path]
    root = relative_path.split("/", 1)[0]
    return {ROOTS[root]}


def parse_sources(pbxproj):
    build_files = {}
    for match in re.finditer(
        r"([0-9A-F]{24}) /\* ([^*]+?) in (\w+) \*/ = \{isa = PBXBuildFile",
        pbxproj,
    ):
        build_files[match.group(1)] = (match.group(2), match.group(3))
    phases = {}
    for match in re.finditer(
        r"([0-9A-F]{24}) /\* \w+ \*/ = \{\s+isa = PBX(\w+)BuildPhase;.*?files = \((.*?)\);",
        pbxproj,
        re.S,
    ):
        phases[match.group(1)] = (
            match.group(2),
            re.findall(r"([0-9A-F]{24}) /\*", match.group(3)),
        )
    membership = collections.defaultdict(set)
    problems = []
    for match in re.finditer(
        r"isa = PBXNativeTarget;.*?buildPhases = \((.*?)\);.*?name = (\w+);",
        pbxproj,
        re.S,
    ):
        target = match.group(2)
        for phase_id in re.findall(r"([0-9A-F]{24}) /\*", match.group(1)):
            if phase_id not in phases:
                continue
            kind, file_ids = phases[phase_id]
            if kind != "Sources":
                continue
            names = []
            for file_id in file_ids:
                if file_id not in build_files:
                    problems.append(f"{target}: unknown build file {file_id}")
                    continue
                name, phase_name = build_files[file_id]
                if phase_name != "Sources":
                    problems.append(f"{target}: {name} is in {phase_name}, not Sources")
                names.append(name)
                membership[name].add(target)
            for name, count in collections.Counter(names).items():
                if count > 1:
                    problems.append(f"{target}: {name} appears {count} times in Sources")
    return membership, problems


def main():
    root = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(".")
    pbxproj_path = root / "Voya.xcodeproj" / "project.pbxproj"
    membership, problems = parse_sources(pbxproj_path.read_text(encoding="utf-8"))
    disk = {}
    for folder in ROOTS:
        for path in sorted((root / folder).rglob("*.swift")):
            relative = path.relative_to(root).as_posix()
            if path.name in disk:
                problems.append(
                    f"duplicate Swift file name hides membership: {disk[path.name]} and {relative}"
                )
            disk[path.name] = relative
            expected = expected_targets(relative)
            actual = membership.get(path.name, set())
            if actual != expected:
                problems.append(
                    f"{relative}: expected targets {sorted(expected)}, found {sorted(actual)}"
                )
    for name in sorted(membership):
        if name not in disk:
            problems.append(f"pbxproj Sources entry has no file on disk: {name}")
    if problems:
        for problem in problems:
            print(f"::error::{problem}")
        return 1
    print(f"Target membership OK: {len(disk)} Swift files.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
