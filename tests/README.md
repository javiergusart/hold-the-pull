# Tests

Run `scripts/check.sh` from the repository root for the full suite, or `scripts/check.sh --proofs` for the Lua proofs only. The full check needs `lua5.1`, `luajit`, `luacheck`, `python3`, `bash`, `git`, and `awk` on `PATH`. Install Pillow (`python3-pil` on Debian and Ubuntu) and PyYAML (`python3-yaml`) for that Python interpreter. The proofs-only run needs only `lua5.1`.

The Lua suites in this directory (`run.lua`, `drink-alert.lua`, `roster-security.lua`, and `thank-buffers-security.lua`) cover settings, messaging, food and drink breaks, and group-security cases on both Lua 5.1 and LuaJIT. `tests/proofs/` checks the warning model and the addon invariants. Python tests cover package preflight, the CurseForge project-ID and API-key guards, changelog section extraction, and banner copy. `docs/art/check_assets.py` checks the committed textures against their PNG sources.

Luacheck runs on the addon and test Lua files.

WoW Forever API and biscuit-spell notes are in [docs/forever.md](../docs/forever.md).
