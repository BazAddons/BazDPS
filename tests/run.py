"""Compile BazDPS and test it with the shared Baz Addons widget fixture.

Run with python -B tests/run.py from the BazDPS checkout beside BazBags.
"""
from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime(unpack_returned_tuples=True)
compile_check = lua.eval("function(code, name) local f,e = loadstring(code, name); assert(f,e) end")
for path in root.rglob("*.lua"):
    compile_check(path.read_text(encoding="utf8"), str(path))
lua.execute((root.parent / "BazBags/tests/stubs.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/mocks.lua").read_text(encoding="utf8"))
private = lua.table()
for line in (root / "BazDPS.toc").read_text(encoding="utf8").splitlines():
    if line and not line.startswith("#"):
        path = root / line.replace(chr(92), "/")
        lua.compile(path.read_text(encoding="utf8"), name=line)("BazDPS", private)
lua.execute((root / "tests/meter.lua").read_text(encoding="utf8"))
