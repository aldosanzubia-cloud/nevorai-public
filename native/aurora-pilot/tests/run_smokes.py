#!/usr/bin/env python3
"""Run Godot smoke tests in ephemeral data directories, never user saves."""
from pathlib import Path
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

PROJECT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT", "godot")


def run(script, home, args=()):
    home.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    for k, name in (("HOME", "home"), ("XDG_CACHE_HOME", "cache"),
                    ("XDG_CONFIG_HOME", "config"), ("XDG_DATA_HOME", "data")):
        p = home / name
        p.mkdir(exist_ok=True)
        env[k] = str(p)
    cmd = [GODOT, "--headless", "--path", str(PROJECT), "--fixed-fps", "60",
           "--script", str(script)]
    if args:
        cmd += ["--", *map(str, args)]
    proc = subprocess.run(cmd, env=env, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=360)
    # Godot may print assertion failures even if the exit status is zero.
    failed = proc.returncode != 0 or any(x in proc.stdout for x in (
        "SCRIPT ERROR", "Assertion failed", "Parse Error", "\nERROR:"))
    print(script.stem, "FAIL" if failed else "PASS", flush=True)
    if failed:
        print(proc.stdout, file=sys.stderr)
        return False
    return True


def main():
    scripts = sorted(PROJECT.glob("tests/*.gd"))
    tests = [p for p in scripts if p.stem not in
             {"inspect_hero", "generate_synthetic_legacy_fixtures"}]
    with tempfile.TemporaryDirectory(prefix="nevorai-check-") as tmp:
        work = Path(tmp)
        fixture = work / "fixtures"
        fixture.mkdir()
        if not run(PROJECT / "tests/generate_synthetic_legacy_fixtures.gd",
                   work / "generator", (fixture,)):
            return 1
        old_saves = tuple(fixture / f"schema{i}.save" for i in range(1, 6))
        def smoke(test):
            return run(test, work / test.stem,
                       old_saves if test.stem in
                       {"civic_legacy_smoke", "meteorite_ledger_smoke"} else ())
        with ThreadPoolExecutor(max_workers=4) as pool:
            passed = sum(pool.map(smoke, tests))
        print(f"{passed}/{len(tests)} smoke suites passed.")
        return 0 if passed == len(tests) else 1


if __name__ == "__main__":
    raise SystemExit(main())
