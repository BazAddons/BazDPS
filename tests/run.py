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


def load_addon(lua):
    lua.execute((root / "tests/stubs.lua").read_text(encoding="utf8"))
    lua.execute((root / "tests/mocks.lua").read_text(encoding="utf8"))
    private = lua.table()
    for line in (root / "BazDPS.toc").read_text(encoding="utf8").splitlines():
        if line and not line.startswith("#"):
            path = root / line.replace(chr(92), "/")
            lua.compile(path.read_text(encoding="utf8"), name=line)("BazDPS", private)


load_addon(lua)
lua.execute((root / "tests/meter.lua").read_text(encoding="utf8"))

# Start a fresh client with a gap left by removing window 2.
lua = LuaRuntime(unpack_returned_tuples=True)
load_addon(lua)
lua.execute("""
BazDPSDB = { fade=true, extraWindows = { [3] = {
    window={width=410,x=30,y=90}, metric="hps", session="overall",
    visibleBars=4, locked=true, compact=false,
} } }
TestFire("ADDON_LOADED", "BazDPS")
TestFire("PLAYER_LOGIN")
assert(not BazDPSWindow2 and BazDPSWindow3:IsShown())
assert(BazDPSWindow3:GetWidth()==410 and BazDPSWindow3.selectedTab=="overall")
assert(BazDPS.Windows[3].config.locked and TestMetric==Enum.DamageMeterType.Hps)
BazDPS:Set("fade",false)
assert(BazDPS.Windows[3].config.fade==true)
BazDPS:Command("add threat")
assert(BazDPSWindow2:IsShown() and BazDPS.Windows[3].config.metric=="hps")
print("Saved window restoration passed")
""")
