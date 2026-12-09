# Tests

Run `scripts/check.sh` from the repository root for the full suite. It needs `lua5.1`, `luajit`, `luacheck`, `python3`, `bash`, `git`, and `awk` on `PATH`. Install Pillow (`python3-pil` on Debian and Ubuntu) and PyYAML (`python3-yaml`) for that Python interpreter. To run just the warning-model and invariant checks, use `scripts/check.sh --proofs` with Lua 5.1.

The Lua suites cover settings, messaging, food and drink breaks, roster checks, Thank Buffers, Fortitude icons, and the version popup on both Lua 5.1 and LuaJIT. `tests/proofs/` checks the warning model and the addon invariants. Python tests cover package preflight, the CurseForge project-ID and API-key guards, changelog section extraction, and banner copy. `docs/art/check_assets.py` checks the committed textures against their PNG sources.

Luacheck runs on the addon and test Lua files.

WoW Forever API and biscuit-spell notes are in [docs/forever.md](../docs/forever.md).
