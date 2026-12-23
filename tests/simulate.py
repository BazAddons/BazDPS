"""Run the actual BazDPS Lua helper offline. Compare spell priorities under controlled assumptions."""
import argparse
import csv
import json
from pathlib import Path
from lupa.lua51 import LuaRuntime

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def simulate(example, seconds, priority=None, *, summary=None, focus="burst"):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute((HERE / "stubs.lua").read_text(encoding="utf8"))
    world = lua.compile((HERE / "rotation_world.lua").read_text(encoding="utf8"))
    rotation = lua.compile((ROOT / "Rotation.lua").read_text(encoding="utf8"))
    spells = {int(k): v for k, v in example["spells"].items()}
    labels = {k: v["name"] for k, v in spells.items()}
    class_id = example["class"]
    families = {s["family"]: s["name"] for s in spells.values() if "family" in s}
    state = world(rotation, class_id, lua.table_from(labels), lua.table_from(families))
    mana = example.get("mana")
    state.spells = lua.table_from(spells, recursive=True)
    state.talents = lua.table_from({int(k): v for k, v in example.get("talents", {}).items()})
    state.profile.rotationEncounter = example.get("encounter", "solo")
    cap = example.get("cap", mana)
    regen = example.get("regen", 0)
    idle = 0
    spent = 0
    accuracy = (1 - example.get("miss", 0)) * (1 - example.get("resist", 0))
    critical = 1 + example.get("crit", 0) * (example.get("critMultiplier", 1.5) - 1)
    power = example.get("spellPower", 0)
    swings = [(a["interval"], a) for a in example.get("autos", [])]
    if any(t <= 0 for t, _ in swings) or regen < 0:
        raise ValueError("Invalid swing interval or regeneration")

    def amount(spell, periodic=False):
        base = spell.get("tick" if periodic else "damage", 0)
        coeff = spell.get("tickCoeff" if periodic else "coeff", 0)
        bonus = 0 if periodic else spell.get("perPoint", 0) * state.points
        crit = critical if not periodic or spell.get("channel") else 1
        extra, factor = effects.damage(spell, periodic) if effects else (0, 1)
        targets = example.get("targets", 1) if spell.get("area") else 1
        return (base + coeff * (power + extra) + bonus) * accuracy * crit * factor * min(targets, spell.get("limit", targets))

    exhausted = None
    if seconds <= 0 or (mana is not None and mana < 0):
        raise ValueError("Duration must be positive and mana cannot be negative")
    for spell in spells.values():
        if spell.get("cast", 0) < 0 or spell.get("cost", 0) < 0:
            raise ValueError("Invalid cast time or mana cost")
        if "tick" in spell and spell.get("interval", 0) <= 0:
            raise ValueError("Tick interval must be positive")
    state.profile.rotationFocus = focus
    state.profile.rotationMagePlan = example.get("plan", "auto")
    state.profile.rotationMode = example.get("mode", "single")
    state.powerType = example.get("powerType", 0)
    if priority:
        for key in priority.split(","):
            if key.strip().lower() not in {str(k) for k in (labels | families)} | {n.lower() for n in labels.values()}:
                raise ValueError(f"{key} is missing from the simulated spellbook")
        state.profile["rotation_" + class_id + "_" + state.profile.rotationMode] = priority
    expires, ticks, log = {}, {}, []
    effects = None
    if "mage" in example:
        from mage_effects import MageEffects
        effects = MageEffects(lua, state, example, expires)
    class_effects = example.get("classEffects")
    if class_effects:
        from class_effects import ClassEffects
        effects = ClassEffects(lua, state, example, expires, ticks)
    now = damage = 0
    state.amount = mana

    def advance(end):
        nonlocal damage, now, mana
        previous = now
        now = min(seconds, round(end, 6))
        if mana is not None:
            mana = min(cap, mana + (now - previous) * regen)
            state.amount = mana
        for i, (due, auto) in enumerate(swings):
            while due <= now:
                buff = auto.get("buff")
                bonus = auto.get("bonus", 0) if buff and due <= expires.get(buff, -1) else 0
                damage += (auto["damage"] + bonus) * accuracy * critical * (effects.swing(due) if class_effects else 1)
                due = round(due + auto["interval"], 6)
            swings[i] = due, auto
        for label, (due, interval, amount) in list(ticks.items()):
            while due <= min(now, expires[label]):
                damage += amount
                due = round(due + interval, 6)
            ticks[label] = due, interval, amount
        for label in list(expires):
            if expires[label] <= now:
                state.auras[label] = None
                del expires[label]
                ticks.pop(label, None)
        state.time = now

    while now < seconds:
        if effects:
            effects.prepare(spells)
        if mana is not None:
            for key, data in spells.items():
                state.blocked[key] = (state.spells[key].cost or 0) > mana
            if not regen and all(state.blocked[key] for key in spells):
                idle += seconds - now
                exhausted = now
                advance(seconds)
                break
        spell_id = state.nextSpell()
        if spell_id is None:
            idle += min(seconds - now, 0.25)
            advance(now + 0.25)
            continue
        spell = spells[spell_id]
        if effects:
            live = state.spells[spell_id]
            spell = dict(spell, cost=live.cost, cast=live.cast or 0, interval=live.interval)
        label = spell["name"]
        start = now
        cast = spell.get("cast", 0)
        channel = spell.get("channel", False)
        end = round(start + cast, 6)
        if not channel and end > seconds:
            advance(seconds)
            break
        cost = spell.get("cost", 0)
        spent += cost
        if mana is not None:
            mana -= cost
            state.amount = mana
        if channel:
            state.channel = label
            state.combat = True
            expires[label] = end
            ticks[label] = round(start + spell["interval"], 6), spell["interval"], amount(spell, True)
        # Let the real helper observe expiring auras during a cast or channel.
        while now + 0.15 < min(end, seconds):
            advance(now + 0.15)
            state.nextSpell()
        advance(end)
        state.channel = None
        if end > seconds:
            log.append((start, spell_id, label + " (partial)", damage))
            break
        damage += amount(spell)
        state.readyAt[spell_id] = now + spell.get("cooldown", 0)
        state.combat = True
        if "duration" in spell:
            expires[label] = round(now + spell["duration"], 6)
            stacks = min(5, effects.stacks(label)+1) if class_effects and label=="Lacerate" else 1
            state.auras[label] = lua.table(expirationTime=expires[label], applications=stacks)
            if "tick" in spell:
                interval = spell["interval"]
                ticks[label] = round(now + interval, 6), interval, amount(spell, True)
        if effects:
            effects.complete(label)
        if spell.get("restore"):
            mana = min(cap, mana + spell["restore"])
            state.amount = mana
        if class_effects:
            for group in (("Arcane Shot","Summon Hawk"),("Aimed Shot","Multi-Shot","Strider Kick"),("Flame Shock","Earth Shock")):
                if label in group:
                    for other, other_label in labels.items():
                        if other_label in group:
                            state.readyAt[other] = state.readyAt[spell_id]
        if spell.get("spender"):
            state.points = 0
        elif spell.get("builder"):
            state.points = min(5, state.points + int(spell["builder"]))
        if spell_id in (8042, 8050):
            for shock in (8042, 8050):
                state.readyAt[shock] = state.readyAt[spell_id]
        state.frame.scripts.OnEvent(state.frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "sim", spell_id)
        state.nextSpell()  # observe the new aura before the next decision
        log.append((start, spell_id, label, damage))
        advance(start + max(1.5, cast))
    if summary is not None:
        if class_effects:
            summary["plan"] = state.plan()
        summary.update(resource_spent=spent, resource_left=mana, idle=idle,
                       efficiency=damage / spent if spent else None, damage=damage, mana_spent=spent, mana_left=mana, exhausted=exhausted)
    return damage / seconds, log


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", nargs="?", default="mage")
    parser.add_argument("--seconds", type=int, default=30, choices=range(1, 3601), metavar="1-3600")
    parser.add_argument("--focus", choices=("burst", "sustained"), default="burst")
    parser.add_argument("--compare", help="alternative single-target priority, comma-separated names or IDs")
    parser.add_argument("--input", type=Path, default=HERE / "scenarios.json")
    parser.add_argument("--csv", type=Path)
    args = parser.parse_args()
    cases = json.loads(args.input.read_text(encoding="utf8"))
    if args.case != "all" and args.case not in cases:
        parser.error("Choose all or " + ", ".join(cases))
    if args.case == "all" and args.compare:
        parser.error("Compare priorities for one class at a time")
    print("Simulated stationary target, 1.5s global cooldown. See profile for assumptions.")
    rows = []
    for key in cases if args.case == "all" else [args.case]:
        print(cases[key].get("basis", "Synthetic sample, unlimited resources"))
        for priority in ([None, args.compare] if args.compare else [None]):
            try:
                stats = {}
                dps, log = simulate(cases[key], args.seconds, priority, summary=stats, focus=args.focus)
            except ValueError as error:
                parser.error(str(error))
            print(f"{key} | {priority or args.focus} | {len(log)} casts | {dps:.2f} simulated DPS")
            print(f"  {stats['idle']:.2f}s idle | damage per resource {stats['efficiency'] or 0:.2f}")
            if stats["mana_left"] is not None:
                print(f"  {stats['damage']:.1f} damage | {stats['mana_spent']} resource spent | {stats['mana_left']} left")
                if stats["exhausted"] is not None:
                    print(f"  No affordable spells after {stats['exhausted']:.2f}s")
            for entry in log:
                rows.append((key, priority or args.focus, *entry))
                if args.case != "all":
                    print(f"  {entry[0]:5.2f}s  {entry[2]:24} {entry[3]:7.1f} cumulative damage")
    if args.csv:
        with args.csv.open("w", newline="", encoding="utf8") as out:
            writer = csv.writer(out)
            writer.writerow(["case", "priority", "start_seconds", "id", "spell", "damage_at_completion"])
            writer.writerows(rows)


if __name__ == "__main__":
    main()
