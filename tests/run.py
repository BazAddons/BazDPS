"""Compile BazDPS and test it with the shared Baz Addons widget fixture.

Run with python -B tests/run.py from the BazDPS checkout.
"""
from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime(unpack_returned_tuples=True)
compile_check = lua.eval("function(code, name) local f,e = loadstring(code, name); assert(f,e) end")
for path in root.rglob("*.lua"):
    compile_check(path.read_text(encoding="utf8"), str(path))
lua.execute((root / "tests/stubs.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/mocks.lua").read_text(encoding="utf8"))
private = lua.table()
for line in (root / "BazDPS.toc").read_text(encoding="utf8").splitlines():
    if line and not line.startswith("#"):
        path = root / line.replace(chr(92), "/")
        lua.compile(path.read_text(encoding="utf8"), name=line)("BazDPS", private)
lua.execute((root / "tests/meter.lua").read_text(encoding="utf8"))

lua = LuaRuntime(unpack_returned_tuples=True)
lua.compile((root / "tests/rotation.lua").read_text(encoding="utf8"))(
    lua.compile((root / "Rotation.lua").read_text(encoding="utf8")))

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute((root / "tests/stubs.lua").read_text(encoding="utf8"))
lua.compile((root / "tests/classes.lua").read_text(encoding="utf8"))(
    lua.compile((root / "tests/rotation_world.lua").read_text(encoding="utf8")),
    lua.compile((root / "Rotation.lua").read_text(encoding="utf8")))

# Re-run the production recommendation path against all offline sample fights.
import json
from simulate import simulate

cases = json.loads((root / "tests/scenarios.json").read_text(encoding="utf8"))
assert len(cases) == 9
for key, case in cases.items():
    dps, casts = simulate(case, 30)
    assert dps > 0 and casts, key
    assert all(str(entry[1]) in case["spells"] for entry in casts), key
    assert (dps, casts) == simulate(case, 30), key
assert [e[1] for e in simulate(cases["mage"], 16)[1]][:2] == [7322, 5144]
assert {e[1] for e in simulate(cases["mage"], 16, "116")[1]} == {7322}
assert simulate(cases["paladin"], 9)[1][0][1] == 21084
print("Offline rotations passed for all nine sample fights and Mage comparison")

# Level 20 Mage reference values and boundary cases.
from calibrate import fit

mage = cases["mage"]
summary = {}
simulate(mage, 2, "5143", summary=summary)
assert summary["damage"] == 78 and summary["mana_spent"] == 140
simulate(mage, 2.5, "116", summary=summary)
assert summary["damage"] == 0
simulate(mage, 5, "133", summary=summary)
assert summary["damage"] == 83.5
simulate(dict(mage, mana=65), 20, summary=summary)
assert summary["mana_left"] == 0 and summary["damage"] == 73.2
simulate(dict(mage, mana=0), 20, summary=summary)
assert summary["damage"] == 0 and summary["exhausted"] == 0
assert [e[1] for e in simulate(mage, 14)[1]][:4] == [7322, 5144, 5144, 7322]


def hit(amount, spell=7322, crit="nil"):
    return ('12/23 08:00:00.000  SPELL_DAMAGE,Player-1,"Test-Realm",0,0,Creature-1,"Target",0,0,'
            f'{spell},"Spell",16,' + "0," * 19 + f'{amount},{amount},-1,16,0,0,0,{crit},nil,nil,ST')


sample = [hit(90)] * 20 + [hit(85, crit=1), hit(91).replace("Test-Realm", "Other")]
sample += [hit(50, 7269)] * 16 + [hit(39, 7269)] * 4
adjusted, _, counts = fit(mage, sample, "Test", "Target")
assert counts == {"clean": 40, "excluded": 1, "adjusted": 1}
assert adjusted["spells"]["7322"]["damage"] == 90
assert adjusted["spells"]["5144"]["tick"] == 39
assert fit(mage, [hit(99)] * 19, "Test")[0] == mage
assert mage["spells"]["7322"]["damage"] == 73.2
print("Mage mana, tick timing, rank aliases, clean hit filtering and validation passed")

for example in cases.values():
    assert simulate(example, 15, focus="sustained")[1]
assert simulate(mage, 30, focus="sustained") == simulate(mage, 30, "116")

from calibrate import check_build
from benchmark import check, report

header = "COMBAT_LOG_VERSION,22,ADVANCED_LOG_ENABLED,1,BUILD_VERSION,1.60.1.71619,PROJECT_ID,1"
earlier = header.replace("71619", "71139")
assert check_build([earlier]) == ["1.60.1.71139"]
assert check_build([header, earlier, header]) == ["1.60.1.71139", "1.60.1.71619"]
assert check_build([header.replace("1.60.1.71619", '"1.60.1"')]) == ["1.60.1"]
for bad in ([], ["COMBAT_LOG_VERSION,22"], [header.replace("71619", "71619beta")],
            [header, header.replace("1.60.1", "1.60.2")], [header.replace("1.60.1", "1.60.10")]):
    try:
        check_build(bad)
    except ValueError:
        continue
    raise AssertionError("accepted unverified build")
profile = dict(mage, mana=65, regen=5, crit=.1, miss=.1, resist=.1,
               autos=[dict(interval=2, damage=5)])
simulate(profile, 4, "116", summary=summary)
assert abs(summary["damage"] - (73.2 + 10) * 1.05 * .9 * .9) < .001
assert abs(summary["idle"] - 1.4) < .001 and abs(summary["mana_left"] - 20) < .001
check(report())

from mage_lab import report as mage_report
expected_mage = (root / "tests/mage-results.csv").read_text(encoding="utf8")
actual_mage = mage_report()
assert len(actual_mage.splitlines()) == 49 and actual_mage == expected_mage, "Review Mage comparisons"
print("48 Mage scenarios passed against fixed single-target and four-target comparisons")

from class_lab import report as class_report
expected_classes = (root / "tests/class-results.csv").read_text(encoding="utf8")
actual_classes = class_report()
assert len(actual_classes.splitlines()) == 305 and actual_classes == expected_classes, "Review class comparison changes"
print("304 scenarios passed across 19 additional class plans")
