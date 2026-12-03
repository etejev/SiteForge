"""OD-031: schedule exact XCTest selectors and reconcile hosted receipts."""

import argparse
from collections import Counter
import json
from pathlib import Path
import re
import subprocess
import sys


SHARDS = 8
CORE = "SiteForgeTests"
UI = "SiteForgeUITests"
UI_PREFIX = f"{UI}/SiteForgeLaunchTests/"
TIMINGS = Path(__file__).with_name("ci-ui-timings.txt")
SMOKE = Path(__file__).with_name("ci-ui-smoke.txt")
PROFILES = ("smoke", "full")
UI_JOBS = ("ui-smoke", *(f"ui-{i}" for i in range(1, SHARDS + 1)))
SELECTOR = re.compile(r"(SiteForgeTests|SiteForgeUITests)/[A-Za-z_][\w]*/test[A-Za-z_0-9]+", re.ASCII)
SKIPS = {
    UI_PREFIX + "testOwnerDarkFlowNativeThemeAndFlow": "Requires the owner-open independent Dark Flow project",
    UI_PREFIX + "testOwnerDarkFlowVisibleGradientControls": "Requires the owner-open independent Dark Flow project",
    UI_PREFIX + "testOwnerDarkFlowTransferSavedProjectToCurrentBuild": "Requires explicit owner-session project and isolation storage",
}
OUTCOMES = {"Passed", "Failed", "Skipped"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def selector(value):
    require(isinstance(value, str), "Test identifier is not a string")
    value = value.removesuffix("()")
    require(SELECTOR.fullmatch(value), f"Unsupported test identifier: {value!r}")
    return value


def partition(path=TIMINGS):
    durations = {}
    for line in path.read_text().splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        name, seconds = line.split()
        key = selector(UI_PREFIX + name)
        require(key not in durations and int(seconds) > 0, f"Duplicate or invalid timing: {key}")
        durations[key] = int(seconds)
    require(set(SKIPS) <= durations.keys(), "Owner-only skip policy is missing a selector")
    loads = [0] * SHARDS
    groups = [[] for _ in loads]
    for key in sorted(durations, key=lambda item: (-durations[item], item)):
        i = min(range(SHARDS), key=loads.__getitem__)
        groups[i].append(key)
        loads[i] += durations[key]
    require(all(groups), "Empty UI shard")
    return [sorted(group) for group in groups], loads


def exact(actual, expected, label):
    seen = set()
    duplicates = set()
    for item in actual:
        if item in seen:
            duplicates.add(item)
        seen.add(item)
    missing, unknown = set(expected) - seen, seen - set(expected)
    if missing or unknown or duplicates:
        raise ValueError(f"{label}: missing={sorted(missing)} unknown={sorted(unknown)} duplicates={sorted(duplicates)}")


def discovery(payload, groups):
    require(not payload["errors"], "Xcode test enumeration reported errors")
    require(len(payload["values"]) == 1, "Expected one destination and test plan")
    plan = payload["values"][0]
    require(not plan["disabledTests"], "The full scheme has disabled selectors")
    enabled = [selector(entry["identifier"]) for entry in plan["enabledTests"]]
    ui = [key for key in enabled if key.startswith(UI + "/")]
    exact(ui, [key for group in groups for key in group], "UI discovery vs timing manifest")
    core = [key for key in enabled if key.startswith(CORE + "/")]
    require(core, "Empty non-UI discovery")
    exact(core, core, "Non-UI discovery")
    return sorted(core)


def smoke_selectors(groups, path=SMOKE):
    keys = [selector(UI_PREFIX + line.strip()) for line in path.read_text().splitlines()
            if line.strip() and not line.lstrip().startswith("#")]
    require(keys, "Empty native smoke catalog")
    exact(keys, keys, "Smoke catalog")
    full = {key for group in groups for key in group}
    require(set(keys) <= full - SKIPS.keys(),
            f"Smoke selectors must be in the full manifest without owner skips: {sorted(set(keys) - (full - SKIPS.keys()))}")
    return keys


def ui_schedule(groups, profile):
    smoke = smoke_selectors(groups)
    if profile == "smoke":
        return {"ui-smoke": smoke}
    require(profile == "full", f"Unknown verification profile: {profile}")
    return dict(zip(UI_JOBS[1:], groups))


def event_profile(event, ref_type, ref_name):
    if event == "workflow_dispatch":
        return "full"
    if event == "push" and ref_type == "tag" and ref_name.startswith("v"):
        return "full"
    if event == "pull_request" or (event, ref_type, ref_name) == ("push", "branch", "main"):
        return "smoke"
    raise ValueError(f"Unsupported CI trigger: {event} {ref_type} {ref_name}")


def records(payload):
    def visit(nodes, target=None):
        for node in nodes:
            kind = node["nodeType"]
            if kind in ("Unit test bundle", "UI test bundle"):
                target = node["name"]
            if kind == "Test Case":
                key = selector(f"{target}/{node['nodeIdentifier']}")
                outcome = node["result"]
                require(outcome in OUTCOMES, f"{key}: nonterminal or unknown result {outcome!r}")
                reasons = [child["name"] for child in node.get("children", [])
                           if child["nodeType"] == "Skip Message"]
                yield {"selector": key, "outcome": outcome, "reasons": reasons}
            else:
                yield from visit(node.get("children", []), target)
    return list(visit(payload["testNodes"]))


def restore_skip_reasons(entries, transcript):
    # Xcode 26's tree omitted the skip message from the hosted receipt.
    # Use only the exact XCTest diagnostic for this already-skipped case.
    for entry in entries:
        if entry["outcome"] != "Skipped" or entry["reasons"]:
            continue
        target, suite, method = entry["selector"].split("/")
        marker = r"-\[" + "(?:" + re.escape(target + ".") + ")?" + re.escape(f"{suite} {method}] : Test skipped - ")
        entry["reasons"] = re.findall(r"(?m)^/[^\n]+:\d+: " + marker + r"([^\r\n]+)$", transcript)


def approved_skip(record):
    reason = SKIPS.get(record["selector"])
    return (record["outcome"] == "Skipped" and reason is not None
            and record["reasons"] in ([reason], ["Test skipped - " + reason]))


def reconcile(receipts, groups, sha, profile="full"):
    schedule = ui_schedule(groups, profile)
    labels = ["core", *schedule]
    errors = []
    try:
        exact([item["job"] for item in receipts], labels, "Job receipts")
    except ValueError as error:
        errors.append(str(error))
    frequencies = Counter(item["job"] for item in receipts)
    by_job = {item["job"]: item for item in receipts if frequencies[item["job"]] == 1}
    core = []
    try:
        core = discovery(by_job["core"]["enumeration"], groups)
    except (ValueError, KeyError, TypeError) as error:
        errors.append(f"Core discovery unavailable: {error}")
    for label, expected in zip(labels, [core, *schedule.values()]):
        receipt = by_job.get(label)
        if receipt is None:
            print(f"{label}: no receipt; not recorded={len(expected) if expected else 'unknown'}")
            continue
        require(receipt["sha"] == sha, f"{label}: receipt SHA mismatch")
        require(receipt["profile"] == profile, f"{label}: receipt profile mismatch")
        entries = receipt["records"]
        keys = [selector(record["selector"]) for record in entries]
        counts = {result: sum(entry["outcome"] == result for entry in entries)
                  for result in sorted(OUTCOMES)}
        print(f"{label}: {counts}; not recorded={len(set(expected) - set(keys))}; execution={receipt['execution']}")
        if receipt["execution"] != "success" or receipt["error"]:
            errors.append(f"{label}: {receipt['execution']}: {receipt['error']}")
        try:
            exact(keys, expected, label)
        except ValueError as error:
            errors.append(str(error))
        for key, record in zip(keys, entries):
            outcome = record["outcome"]
            if approved_skip(record):
                print(f"  {key}: {SKIPS[key]}")
                continue
            if outcome != "Passed":
                errors.append(f"{key}: {outcome} {record['reasons']}")
    require(not errors, "\n".join(errors))


def load(path):
    return json.loads(path.read_text())


def create_receipt(args):
    result = dict(sha=args.sha, job=args.job, profile=args.profile,
                  execution=args.execution, records=[], error="")
    try:
        if args.job == "core":
            result["enumeration"] = load(args.directory / "enumeration.json")
        bundles = list((args.directory / "TestResults").glob("*.xcresult"))
        require(len(bundles) == 1, "Expected exactly one finalized XCTest result bundle")
        bundle = bundles[0]
        require(bundle.with_suffix(".log").is_file(), "Missing XCTest transcript")
        raw = subprocess.check_output(
            ["xcrun", "xcresulttool", "get", "test-results", "tests", "--path", str(bundle)],
            text=True, timeout=60)
        result["records"] = records(json.loads(raw))
        require(result["records"], "Empty XCTest result")
        if any(entry["outcome"] == "Skipped" and not entry["reasons"] for entry in result["records"]):
            restore_skip_reasons(result["records"], bundle.with_suffix(".log").read_text(errors="replace"))
    except (ValueError, KeyError, OSError, TypeError, subprocess.SubprocessError) as error:
        result["error"] = str(error)
    (args.directory / "receipt.json").write_text(json.dumps(result, indent=2) + "\n")
    print(f"{args.job}: {len(result['records'])} XCTest outcomes; {result['execution']}; {result['error']}")
    return 1 if result["error"] else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("plan")
    selected = commands.add_parser("selectors")
    selected.add_argument("shard", type=int, choices=range(1, SHARDS + 1))
    job_selectors = commands.add_parser("job-selectors")
    job_selectors.add_argument("profile", choices=PROFILES)
    job_selectors.add_argument("job", choices=UI_JOBS)
    jobs = commands.add_parser("jobs")
    jobs.add_argument("profile", choices=PROFILES)
    event = commands.add_parser("event-profile")
    event.add_argument("event")
    event.add_argument("ref_type")
    event.add_argument("ref_name")
    discover = commands.add_parser("discover")
    discover.add_argument("enumeration", type=Path)
    receipt = commands.add_parser("receipt")
    receipt.add_argument("directory", type=Path)
    receipt.add_argument("job", choices=["core", *UI_JOBS])
    receipt.add_argument("sha")
    receipt.add_argument("execution", choices=["success", "failure", "cancelled", "skipped"])
    receipt.add_argument("--profile", choices=PROFILES, default="full")
    verify = commands.add_parser("verify")
    verify.add_argument("directory", type=Path)
    verify.add_argument("sha")
    verify.add_argument("--profile", choices=PROFILES, default="full")
    args = parser.parse_args()
    try:
        if args.command == "event-profile":
            print(event_profile(args.event, args.ref_type, args.ref_name))
            return 0
        groups, loads = partition()
        if args.command == "plan":
            for i, (group, load_seconds) in enumerate(zip(groups, loads), 1):
                print(f"UI shard {i}: {len(group)} selectors; {load_seconds}s historical")
        elif args.command == "selectors":
            print("\n".join(groups[args.shard - 1]))
        elif args.command == "job-selectors":
            print("\n".join(ui_schedule(groups, args.profile)[args.job]))
        elif args.command == "jobs":
            print(json.dumps(list(ui_schedule(groups, args.profile))))
        elif args.command == "discover":
            smoke_selectors(groups)
            core = discovery(load(args.enumeration), groups)
            print(f"Discovered {len(core)} non-UI and {sum(map(len, groups))} UI selectors.")
        elif args.command == "receipt":
            return create_receipt(args)
        else:
            reconcile([load(path) for path in sorted(args.directory.glob("*/receipt.json"))],
                      groups, args.sha, args.profile)
    except (ValueError, KeyError, OSError, TypeError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
