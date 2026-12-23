"""Compare the same Mage spellbook under class priorities and a fixed filler."""
import csv
import json
from io import StringIO
from simulate import HERE, simulate


def mage_case(plan, mode="single"):
    book = json.loads((HERE / "mage-spells.json").read_text())
    spells = book["base"] | book[plan]
    if plan != "frost":
        spells.update(book["hybrid"])
        spells["10181"]["cast"] = 3
    if plan == "fire":
        spells["11095"] = dict(name="Improved Scorch", passive=True)
    return {"class": "MAGE", "mage": plan, "level": 60, "mana": 6000, "intellect": 250,
            "mode": mode, "targets": 4 if mode == "area" else 1,
            "talents": {11095: 1} if plan == "fire" else {}, "encounter": "boss",
            "regen": 20, "crit": .2, "miss": .04, "resist": .03, "spells": spells}


def report():
    result = StringIO()
    writer = csv.writer(result, lineterminator="\n")
    writer.writerow("plan mode focus seconds casts damage dps spent efficiency idle filler filler_dps delta_dps".split())
    for plan in ("fire", "frost", "arcane"):
        for mode in ("single", "area"):
            case = mage_case(plan, mode)
            filler = "Blizzard" if mode == "area" else {"fire":"Fireball","frost":"Frostbolt","arcane":"Arcane Missiles"}[plan]
            for duration in (10, 30, 60, 180):
                baseline, _ = simulate(case, duration, filler)
                for focus in ("burst", "sustained"):
                    stats = {}
                    dps, casts = simulate(case, duration, summary=stats, focus=focus)
                    assert dps > 0 and stats["resource_left"] >= 0 and casts
                    writer.writerow([plan, mode, focus, duration, len(casts), round(stats["damage"], 2),
                                     round(dps, 2), stats["resource_spent"], round(stats["efficiency"], 3),
                                     round(stats["idle"], 2), filler, round(baseline, 2), round(dps-baseline, 2)])
    return result.getvalue()


if __name__ == "__main__":
    print(report(), end="")
