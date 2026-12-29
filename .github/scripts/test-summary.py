#!/usr/bin/env python3
import json
import os
import subprocess
import sys


def load_summary(bundle):
    if bundle == "-":
        return json.load(sys.stdin)
    if not os.path.isdir(bundle):
        return None
    result = subprocess.run(
        ["xcrun", "xcresulttool", "get", "test-results", "summary",
         "--path", bundle, "--format", "json"],
        capture_output=True, text=True, timeout=120,
    )
    if result.returncode != 0 or not result.stdout.strip():
        return None
    return json.loads(result.stdout)


def main():
    bundle = sys.argv[1] if len(sys.argv) > 1 else "build/Voya.xcresult"
    try:
        summary = load_summary(bundle)
    except Exception:
        summary = None
    lines = []
    if not summary:
        lines.append("Test summary unavailable: no readable result bundle.")
    else:
        total = summary.get("totalTestCount", 0)
        passed = summary.get("passedTests", 0)
        failed = summary.get("failedTests", 0)
        skipped = summary.get("skippedTests", 0)
        lines.append(
            f"Test summary: {total} tests, {passed} passed, "
            f"{failed} failed, {skipped} skipped."
        )
        failures = summary.get("testFailures") or []
        for failure in failures[:50]:
            target = failure.get("targetName", "")
            name = failure.get("testName", "unknown test")
            text = " ".join(str(failure.get("failureText", "")).split())[:500]
            prefix = f"FAILED {target} {name}".strip()
            lines.append(f"{prefix}: {text}" if text else prefix)
        if failed and not failures:
            lines.append("Failures present but not detailed in the summary.")
        if len(failures) > 50:
            lines.append(f"Showing first 50 of {len(failures)} failures.")
    output = "\n".join(lines)
    print(output)
    step_summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if step_summary:
        try:
            with open(step_summary, "a", encoding="utf-8") as handle:
                handle.write("## Test summary\n\n```\n" + output + "\n```\n")
        except OSError:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
