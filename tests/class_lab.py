"""Compare selected Forever spellbooks via the actual addon in the Lua fixture."""
import csv
from io import StringIO
from simulate import HERE, simulate

# Fixed equipment and resource inputs are recorded in CLASSES.md.
def spell(id, family, name, cost, damage=0, cast=0, cd=0, dot=None, **extras):
    data = dict(family=family, name=name, cost=cost, damage=damage, cast=cast, cooldown=cd, **extras)
    if dot:
        data["duration"], data["interval"], data["tick"] = dot
    return str(id), data


def cases():
    def case(cls, plan, primary, area, *entries, resource=0, swing=0, pet=0):
        cap = 100 if resource else 6000
        autos = [dict(interval=2, damage=x) for x in (swing, pet) if x]
        return dict(level=60, **{"class": cls}, expected=plan, fillers=(primary, area),
                    powerType=resource, mana=cap, regen={0:20, 1:7, 3:10}[resource],
                    encounter="boss", spells=dict(entries), autos=autos, crit=.10, miss=.04,
                    classEffects=True)

    rend = spell(11574,772,"Rend",10,dot=(21,3,21))
    clap = spell(11581,6343,"Thunder Clap",20,103,cd=6,area=True)
    whirl = spell(1680,1680,"Whirlwind",25,160,cd=10,area=True)
    yield case("WARRIOR","Arms","Mortal Strike","Thunder Clap",
               rend,clap,spell(21553,12294,"Mortal Strike",30,400,cd=6),resource=1,swing=160)
    yield case("WARRIOR","Fury","Bloodthirst","Whirlwind",
               whirl,spell(23894,23881,"Bloodthirst",30,360,cd=6),resource=1,swing=160)
    for plan in ("Combat","Assassination"):
        builder = (spell(11294,1752,"Sinister Strike",45,168,builder=1) if plan=="Combat" else
                   spell(1241584,1241584,"Mutilate",60,326,builder=2))
        yield case("ROGUE",plan,builder[1]["name"],None,builder,
                   spell(11300,2098,"Eviscerate",35,107,perPoint=168,spender=True),
                   spell(1329549,1329549,"Shank",5,25,cd=10,restore=25),
                   spell(13877,13877,"Blade Flurry",25,cd=120,duration=15),
                   spell(5171,5171,"Slice and Dice",25,duration=12,spender=True),resource=3,swing=150)
    yield case("ROGUE","Subtlety","Hemorrhage",None,
               spell(16511,16511,"Hemorrhage",35,145,builder=1),
               spell(11275,1943,"Rupture",25,dot=(16,2,68.9),spender=True),
               spell(1329549,1329549,"Shank",5,25,cd=10,restore=25),
               spell(13877,13877,"Blade Flurry",25,cd=120,duration=15),resource=3,swing=150)
    yield case("HUNTER","Survival","Strider Kick","Multi-Shot",
               spell(14263,2973,"Raptor Strike",55,35,cd=6),
               spell(1317257,1317257,"Strider Kick",87,160,cd=8),
               spell(14305,13795,"Immolation Trap",245,cd=30,dot=(15,3,138)),
               spell(14289,2643,"Multi-Shot",175,240,cd=10,area=True,limit=3),swing=160,pet=50)
    for plan in ("Marksmanship","Beast Mastery"):
        special = (spell(1310785,1310785,"Sniper Shot",365,610,4,15) if plan=="Marksmanship"
                   else spell(1293527,1293527,"Summon Hawk",165,113,cd=6))
        yield case("HUNTER",plan,"Aimed Shot","Multi-Shot",special,
                   spell(13555,1978,"Serpent Sting",230,dot=(15,3,100)),
                   spell(14287,3044,"Arcane Shot",165,196,cd=6),
                   spell(20904,19434,"Aimed Shot",310,510,2,6),
                   spell(14289,2643,"Multi-Shot",175,240,cd=10,area=True,limit=3),swing=160,pet=50)
    yield case("PALADIN","Retribution","Holy Strike","Consecration",
               spell(10333,10333,"Holy Strike",20,189,cd=10),
               spell(20375,20375,"Seal of Command",65,duration=30),
               spell(20271,20271,"Judgement",90,71,cd=10),
               spell(20924,26573,"Consecration",565,cd=8,dot=(8,1,39),area=True),swing=160)
    nova = spell(27801,15237,"Holy Nova",750,194.5,area=True)
    yield case("PRIEST","Shadow","Mind Flay","Holy Nova",nova,
               spell(10894,589,"Shadow Word: Pain",470,dot=(18,3,127)),
               spell(19280,2944,"Devouring Plague",985,cd=24,dot=(24,3,106)),
               spell(10947,8092,"Mind Blast",350,498,1.5,8),
               spell(1309636,1309636,"Shadow Word: Death",340,460.5,cd=18),
               spell(18807,15407,"Mind Flay",205,cast=3,channel=True,interval=1,tick=130))
    yield case("PRIEST","Holy","Smite","Holy Nova",nova,
               spell(15266,14914,"Holy Fire",200,149.5,3.5,dot=(10,2,10)),
               spell(10934,585,"Smite",280,176.5,2.5))
    for plan in ("Enhancement","Elemental"):
        extra = [spell(17364,17364,"Stormstrike",120,160,cd=8)] if plan=="Enhancement" else []
        yield case("SHAMAN",plan,"Stormstrike" if extra else "Lightning Bolt","Chain Lightning",*extra,
                   spell(10414,8042,"Earth Shock",450,548,cd=6),
                   spell(10448,8050,"Flame Shock",345,254,cd=6,dot=(12,3,64)),
                   spell(15208,403,"Lightning Bolt",220,363.5,2.5),
                   spell(10605,421,"Chain Lightning",495,526.5,2.5,6,area=True,limit=2.19),
                   spell(408345,408345,"Fire Nova",375,245.5,cd=10,area=True),swing=160 if extra else 0)
    for plan in ("Affliction","Destruction"):
        exclusive = ([spell(1316697,1316697,"Wrack",200,cast=6,channel=True,interval=1,tick=60)]
                     if plan=="Affliction" else [
                       spell(11668,348,"Immolate",370,157.5,2,dot=(15,3,52)),
                       spell(18932,17962,"Conflagrate",255,290,cd=10),
                       spell(412758,412758,"Incinerate",205,107,2.5)])
        yield case("WARLOCK",plan,"Shadow Bolt","Rain of Fire",*exclusive,
                   spell(11661,686,"Shadow Bolt",370,260,3),
                   spell(11672,172,"Corruption",290,cast=2,dot=(18,3,57)),
                   spell(11713,980,"Bane of Agony",215,dot=(24,2,46)),
                   spell(11678,5740,"Rain of Fire",1185,cast=8,channel=True,interval=2,tick=223,area=True),pet=50)
    demo = case("WARLOCK","Demonology","Shadow Bolt","Rain of Fire",
                spell(17922,5676,"Searing Pain",141,91,1.5),
                spell(11661,686,"Shadow Bolt",370,260,3),
                spell(11668,348,"Immolate",370,157.5,2,dot=(15,3,52)),
                spell(11672,172,"Corruption",290,cast=2,dot=(18,3,57)),
                spell(11678,5740,"Rain of Fire",1185,cast=8,channel=True,interval=2,tick=223,area=True),
                spell(1293697,1293697,"Demonic Brand",0,passive=True),pet=50)
    demo["talents"] = {1293697:1}
    yield demo
    yield case("DRUID","Balance","Starfire","Hurricane",
               spell(24977,5570,"Insect Swarm",160,dot=(12,2,31)),
               spell(9835,8921,"Moonfire",375,146.5,dot=(12,3,60)),
               spell(9912,5176,"Wrath",120,97,2),
               spell(9876,2912,"Starfire",315,490,3.5),
               spell(17402,16914,"Hurricane",1495,cast=10,interval=1,tick=134,channel=True,area=True))
    yield case("DRUID","Cat","Claw",None,
               spell(9904,1822,"Rake",40,76,dot=(9,3,42),builder=1),
               spell(9849,1082,"Claw",45,228,builder=1),
               spell(9896,1079,"Rip",30,dot=(12,2,178.5),spender=True),
               spell(22829,22568,"Ferocious Bite",35,87,perPoint=160,spender=True),resource=3,swing=100)
    yield case("DRUID","Bear","Primal Bite","Swipe",
               spell(1238070,1238070,"Primal Bite",20,237,cd=6),
               spell(1235827,1235827,"Lacerate",15,dot=(15,3,15)),
               spell(9881,6807,"Maul",15,128,cd=2),
               spell(9908,779,"Swipe",20,83,area=True,limit=3),resource=1,swing=160)


def report():
    out = StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow("class plan mode focus seconds casts damage dps spent efficiency idle filler filler_dps delta".split())
    for case in cases():
        for mode, filler in zip(("single", "area"), case["fillers"]):
            entry = dict(case, mode=mode, targets=4 if mode=="area" else 1)
            for duration in (10,30,60,180):
                reference = simulate(entry, duration, filler)[0] if filler else None
                for focus in ("burst","sustained"):
                    stats = {}
                    dps, casts = simulate(entry, duration, summary=stats, focus=focus)
                    assert casts and dps > 0 and stats["resource_left"] >= 0, (case["expected"],mode,duration)
                    assert stats["plan"] == case["expected"], (stats["plan"],case["expected"])
                    writer.writerow([case["class"],case["expected"],mode,focus,duration,len(casts),
                                     round(stats["damage"],2),round(dps,2),stats["resource_spent"],
                                     round(stats["efficiency"],3),round(stats["idle"],2),
                                     filler or "no repeatable AoE",round(reference,2) if filler else "",
                                     round(dps-reference,2) if filler else ""])
    return out.getvalue()


if __name__ == "__main__":
    print(report(), end="")
