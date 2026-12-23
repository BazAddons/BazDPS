"""Deterministic estimates only. Exercise the addon itself using explicit spellbooks."""
import argparse
import csv
import json
from io import StringIO
from simulate import HERE, simulate

BASE = HERE / "rotation-baseline.csv"


def profiles():
    low = json.loads((HERE / "rank-one.json").read_text())
    high = json.loads((HERE / "scenarios.json").read_text())
    for key, case in low.items():
        yield "rank-one", dict(case, level=10, regen=case.get("regen", 2))
    for key, case in high.items():
        if key == "mage":
            yield "reference", case
            for talent, label in [(11069, "Fireball"), (11070, "Frostbolt")]:
                spells = {k: dict(v) for k, v in case["spells"].items()}
                spells["7322"]["coeff"] = .706
                spells["3140"]["coeff"] = .857
                spells["5144"]["tickCoeff"] = .286
                spells["2137"]["coeff"] = .429
                spells[str(talent)] = dict(name="Improved " + label, passive=True)
                spells["3140" if talent == 11069 else "7322"]["cast"] -= .2
                yield label, dict(case, spells=spells, talents={talent: 2}, regen=4,
                                  crit=.05, miss=.04, resist=.03, spellPower=15)
            continue
        # Synthetic stress tests. These numbers are deliberately independent of live gear.
        resource, regen, costs = {
            "warrior": (1, 6, [0, 10, 30, 15]),
            "rogue": (3, 10, [45, 25, 35]),
            "druid": (3, 10, [35, 40, 30, 35]),
            "paladin": (0, 6, [45, 60, 45]),
            "hunter": (0, 6, [20, 50, 95, 60]),
            "shaman": (0, 6, [80, 90, 65, 90]),
            "priest": (0, 6, [70, 110, 75]),
            "warlock": (0, 6, [70, 60, 85]),
        }[key]
        spells = {k: dict(v, cost=c) for (k, v), c in zip(case["spells"].items(), costs, strict=True)}
        autos = []
        if resource or key in ("hunter", "paladin", "shaman"):
            autos.append(dict(interval=2, damage=40))
        if key in ("hunter", "warlock"):
            autos.append(dict(interval=2, damage=20))
        yield "synthetic", dict(case, level=60, spells=spells, mana=100 if resource else 2500,
                                powerType=resource, regen=regen, autos=autos, crit=.05,
                                miss=.04, resist=.03, encounter="boss")


def matrix():
    for build, case in profiles():
        for seconds in (10, 30, 60, 180):
            for focus in ("burst", "sustained"):
                stats = {}
                dps, log = simulate(case, seconds, summary=stats, focus=focus)
                if not log or not dps:
                    raise AssertionError((build, case["class"], seconds, focus))
                yield [case["class"], case["level"], build, focus, seconds, len(log),
                       round(stats["damage"], 2), round(dps, 3), round(stats["resource_spent"], 1),
                       round(stats["efficiency"], 3), round(stats["idle"], 2)]


def report():
    out = StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow("class level build focus seconds casts damage dps spent damage_per_resource idle_seconds".split())
    writer.writerows(matrix())
    return out.getvalue()


def check(result):
    def index(data):
        rows = list(csv.reader(data.splitlines()))[1:]
        by_key = {tuple(r[:5]): r[5:] for r in rows}
        assert len(rows) == len(by_key) == 160
        return by_key
    expected, actual = index(BASE.read_text()), index(result)
    assert actual.keys() == expected.keys()
    failures = []
    for key, new in actual.items():
        old = expected[key]
        for i, field in [(2, "DPS"), (4, "efficiency"), (5, "idle")]:
            if (float(new[i]) - float(old[i])) * (-1 if i == 5 else 1) < -.001:
                failures.append(f"{key} {field} {old[i]} -> {new[i]}")
    if failures:
        raise AssertionError("\n".join(failures))
    print("160 offline comparisons passed against the simulated baseline")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    result = report()
    if args.check:
        check(result)
    else:
        print(result, end="")
