"""Fit direct and periodic hit values from a local WoW combat log. Never upload logs."""
import argparse
import csv
import json
import re
from collections import Counter, defaultdict
from copy import deepcopy
from pathlib import Path
from statistics import fmean

HERE = Path(__file__).resolve().parent
EVENT = re.compile(r"(?:^|\s)(SPELL_(?:PERIODIC_)?DAMAGE),")


PATCH = "1.60.1"


def check_build(lines, expected=PATCH):
    builds = set()
    version = re.compile(re.escape(expected) + r"(?:\.[0-9]+)?")
    for line in lines:
        if "COMBAT_LOG_VERSION" not in line:
            continue
        fields = next(csv.reader([line], skipinitialspace=True))
        if "BUILD_VERSION" not in fields:
            raise ValueError("Missing BUILD_VERSION in combat log header")
        index = fields.index("BUILD_VERSION") + 1
        if index >= len(fields) or not version.fullmatch(fields[index]):
            raise ValueError(f"Unknown or mismatched combat log version, expected {expected}")
        builds.add(fields[index])
    if not builds:
        raise ValueError("Missing combat log build header")
    return sorted(builds)


def normal_hit(row):
    # The advanced actor block varies by client. Validate the damage suffix
    # using the duplicate school bitmask rather than a fixed actor length.
    if row[-1] in ("ST", "AOE"):
        row = row[:-1]
    if len(row) < 21:
        raise ValueError("short record")
    school = int(row[11], 0)
    # 12 standard fields, optionally followed by the 19-field advanced block.
    # A legacy 9-field suffix omits rawAmount. Do not guess unknown layouts.
    if len(row) not in (21, 22, 40, 41):
        raise ValueError("unrecognized record length")
    fields = row[31:] if len(row) >= 40 else row[12:]
    if school <= 0 or int(fields[-7], 0) != school:
        raise ValueError("school mismatch")
    amount = int(fields[0])
    overkill = int(fields[-8])
    if amount <= 0 or overkill >= 0 or any(x not in ("nil", "0") for x in fields[-6:]):
        return None
    return amount


def fit(case, lines, player, target=None, minimum=20):
    if minimum < 5:
        raise ValueError("Use at least five samples per spell component")
    result = deepcopy(case)
    components = {}
    for key, spell in result["spells"].items():
        if "damage" in spell:
            components[int(key), False] = key, "damage"
        if "tick" in spell:
            components[spell.get("tickId", int(key)), True] = key, "tick"
            if spell.get("channel"):
                components[spell["tickId"], False] = key, "tick"
    hits = defaultdict(list)
    counts = Counter()
    sources = set()
    for line in lines:
        match = EVENT.search(line)
        if not match:
            continue
        try:
            row = next(csv.reader([line[match.start(1):]], strict=True))
            if not row[1].startswith("Player-") or not row[5].startswith("Creature-"):
                continue
            if player.casefold() not in (row[2].casefold(), row[2].split("-")[0].casefold()):
                continue
            if target and target.casefold() != row[6].casefold():
                continue
            component = components.get((int(row[9]), row[0] == "SPELL_PERIODIC_DAMAGE"))
            if not component:
                continue
            amount = normal_hit(row)
        except (ValueError, IndexError, csv.Error):
            counts["unsupported"] += 1
            continue
        if amount is None:
            counts["excluded"] += 1
            continue
        sources.add(row[1])
        hits[component].append(amount)
        counts["clean"] += 1
    if len(sources) > 1:
        raise ValueError("Multiple characters matched. Specify Name-Realm or use a shorter log.")
    report = []
    for key, field in sorted(set(components.values())):
        values = hits[key, field]
        spell = result["spells"][key]
        label = spell["name"] + " " + field
        if len(values) < minimum:
            report.append(f"{label} | {len(values)}/{minimum} clean hits, unchanged")
            continue
        split = len(values) * 4 // 5
        estimate = fmean(values[:split])
        check = values[split:]
        before = fmean(abs(x - spell[field]) for x in check)
        after = fmean(abs(x - estimate) for x in check)
        accepted = after < before
        report.append(f"{label} | {split} fit, {len(check)} validation | mean absolute error "
                      f"{before:.2f} to {after:.2f} | {'accepted' if accepted else 'unchanged'}")
        if accepted:
            spell[field] = estimate
            counts["adjusted"] += 1
    if counts["adjusted"]:
        result["basis"] = "Mixed baseline and locally fitted ordinary hit values (see calibration report)"
    return result, report, counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--player", required=True)
    parser.add_argument("--target", help="Limit the sample to one creature name")
    parser.add_argument("--case", default="mage")
    parser.add_argument("--input", type=Path, default=HERE / "scenarios.json")
    parser.add_argument("--output", type=Path, help="Write a new scenario file only if validation improves")
    args = parser.parse_args()
    cases = json.loads(args.input.read_text(encoding="utf8"))
    if args.case not in cases:
        parser.error("Unknown case")
    with args.log.open(encoding="utf-8-sig", errors="replace") as lines:
        try:
            builds = check_build(lines)
            print("Forever log versions", ", ".join(builds))
        except ValueError as exc:
            parser.error(str(exc))
        lines.seek(0)
        cases[args.case], report, counts = fit(cases[args.case], lines, args.player, args.target)
    print(*report, sep="\n")
    print(dict(counts))
    if not counts["clean"]:
        parser.error("No usable ordinary hits. Check the character, ranks, target and log layout.")
    if args.output and counts["adjusted"]:
        case = cases[args.case]
        case.pop("log_build", None)
        case["log_builds"] = builds
        if len(builds) == 1:
            case["log_build"] = builds[0]
        with args.output.open("x", encoding="utf8") as out:
            json.dump(cases, out, indent=2)
            out.write("\n")


if __name__ == "__main__":
    main()
