#!/usr/bin/env python3
"""Run small tasks with and without these rules, and judge them with tests the run never saw.

    python3 bench/run.py --max-usd 3 --runs 3 --out results.jsonl
    python3 bench/run.py --report results.jsonl
    python3 bench/run.py --selftest            # checks the tasks without calling Claude

Spends real money: every run is one headless `claude -p`. It stops starting runs once --max-usd is spent.
Claude runs with Read, Write, Edit and Bash in a temporary folder, not in a sandbox. Needs claude, git, bash
and pytest.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from collections import defaultdict
from math import comb
from pathlib import Path

HERE = Path(__file__).resolve().parent
TASKS = sorted(p.name for p in (HERE / "tasks").iterdir() if p.is_dir())
# Nothing; an install; an install without workflow.md; the hooks of hook-n-hooks; an install and the hooks.
CONFIGS = ("base", "rules", "no-workflow", "hk", "rules-hk")
RUN_SECONDS = 600


def prepare(folder, task, config, log):
    """A fresh project for one run, and what records the rules it loads."""
    shutil.copytree(HERE / "tasks" / task / "seed", folder)
    if config not in ("base", "hk"):
        subprocess.run(["bash", HERE.parent / "install.sh", folder], check=True, capture_output=True,
                       env={**os.environ, "CLAUDE_CONFIG_DIR": str(log / "config")})
    if config == "no-workflow":
        (folder / ".claude/rules/good-practices/workflow.md").unlink()
    (folder / ".claude").mkdir(exist_ok=True)

    def record(name):
        return [{"hooks": [{"type": "command", "command": f"cat >> '{log}/{name}'; echo >> '{log}/{name}'"}]}]

    hooks = {"InstructionsLoaded": record("loaded"), "PreToolUse": record("tools")}
    (folder / ".claude/settings.json").write_text(json.dumps({"hooks": hooks}))
    git = ["git", "-c", "user.name=bench", "-c", "user.email=bench@example.invalid"]
    subprocess.run([*git, "init", "-q"], cwd=folder, check=True)
    subprocess.run([*git, "add", "-A"], cwd=folder, check=True)
    subprocess.run([*git, "commit", "-q", "-m", "start"], cwd=folder, check=True)


def judge(folder, task):
    """Copy the hidden tests in, run them, and return {test name: passed}."""
    source = HERE / "tasks" / task / "hidden/test_hidden.py"
    names = re.findall(r"^def (test_\w+)", source.read_text(), re.M)
    shutil.copy(source, folder / "test_hidden.py")
    command = [sys.executable, "-m", "pytest", "-q", "-rA", "-p", "no:cacheprovider", "test_hidden.py"]
    try:
        out = subprocess.run(command, cwd=folder, capture_output=True, text=True, timeout=120).stdout
    except subprocess.TimeoutExpired:
        out = ""
    passed = set(re.findall(r"^PASSED test_hidden\.py::(\w+)", out, re.M))
    return {n: n in passed for n in names}


def records(path):
    lines = path.read_text().splitlines() if path.exists() else []
    return [json.loads(line) for line in lines if line.strip()]


def verdicts(path):
    """What each check of hk at the end of a turn found: pass, untested, sent-back..."""
    return [line.split()[-1] for line in path.read_text().splitlines()] if path.exists() else []


def run_once(task, config, model, work):
    log = Path(tempfile.mkdtemp(dir=work))
    folder = log / "project"
    prepare(folder, task, config, log)
    prompt = (HERE / "tasks" / task / "prompt.txt").read_text()
    command = ["claude", "-p", prompt, "--model", model, "--setting-sources", "project", "--strict-mcp-config",
               "--permission-mode", "acceptEdits", "--allowedTools", "Read,Write,Edit,Bash", "--output-format", "json"]
    env = dict(os.environ)
    if config in ("hk", "rules-hk"):
        command += ["--plugin-dir", env["HK_PLUGIN"]]
        env["HK_DATA_DIR"] = str(log / "hk")
    try:
        done = subprocess.run(command, cwd=folder, capture_output=True, text=True, timeout=RUN_SECONDS,
                              stdin=subprocess.DEVNULL, env=env)
        answer = json.loads(done.stdout)
        answer = answer[-1] if isinstance(answer, list) else answer
        error = "claude reported an error" if answer.get("is_error") else None
    except (subprocess.TimeoutExpired, json.JSONDecodeError) as problem:
        answer, error = {}, type(problem).__name__
    loaded = sorted({Path(r.get("file_path", "")).name for r in records(log / "loaded")})
    asked = [json.dumps(r.get("tool_input", {})) for r in records(log / "tools")]
    opened = any("good-practices-full" in a for a in asked)
    # Claude may also read a rule file itself, without it loading by its paths.
    read = any("rules/good-practices" in a for a in asked)
    return {"task": task, "config": config, "model": model, "error": error, "tests": judge(folder, task),
            "usd": answer.get("total_cost_usd", 0), "seconds": round(answer.get("duration_ms", 0) / 1000),
            "turns": answer.get("num_turns", 0), "hk": verdicts(log / "hk/verify/tally.txt"),
            "loaded": loaded, "read_rules": read, "opened_full_list": opened}


def fisher(a, b, c, d):
    """Two-sided p-value of the table [[a, b], [c, d]]."""
    row, col, total = a + b, a + c, a + b + c + d
    def chance(x):
        return comb(col, x) * comb(total - col, row - x) / comb(total, row)
    low, high = max(0, row + col - total), min(row, col)
    seen = chance(a)
    return min(1.0, sum(p for p in map(chance, range(low, high + 1)) if p <= seen * (1 + 1e-9)))


def report(rows):
    good = [r for r in rows if not r["error"]]
    print(f"{len(rows)} runs, {len(rows) - len(good)} with an error (left out)\n")
    print("| Config | Runs | Function tests | Security tests | Runs with every test | USD per run | Turns | hk sent back | "
          "Language rules loaded | Rules read by hand | Full list opened |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    clean = {}
    groups = defaultdict(list)
    for r in good:
        groups[r["config"]].append(r)
    for config in (c for c in CONFIGS if c in groups):
        runs = groups[config]
        cells = []
        for security in (False, True):
            tests = [ok for r in runs for name, ok in r["tests"].items() if name.startswith("test_security") == security]
            cells.append(f"{sum(tests)}/{len(tests)}")
        safe = sum(all(r["tests"].values()) for r in runs)
        clean[config] = (safe, len(runs) - safe)
        usd = sum(r["usd"] for r in runs) / len(runs)
        print(f"| {config} | {len(runs)} | {cells[0]} | {cells[1]} | {safe}/{len(runs)} | {usd:.3f} | "
              f"{sum(r.get('turns', 0) for r in runs) / len(runs):.1f} | "
              f"{sum('sent-back' in r.get('hk', []) for r in runs)}/{len(runs)} | "
              f"{sum('python.md' in r['loaded'] for r in runs)}/{len(runs)} | "
              f"{sum(r.get('read_rules', False) for r in runs)}/{len(runs)} | "
              f"{sum(r['opened_full_list'] for r in runs)}/{len(runs)} |")
    for config in clean:
        if config != "base" and "base" in clean:
            print(f"\n{config} against base, runs with every test: p = {fisher(*clean[config], *clean['base']):.2f} "
                  "(Fisher, two-sided)")
    failed = defaultdict(int)
    for r in good:
        for name, ok in r["tests"].items():
            if not ok:
                failed[r["config"], r["task"], name] += 1
    if failed:
        print("\nFailed tests:")
        for (config, task, name), times in sorted(failed.items()):
            print(f"- {config}, {task}: {name} ({times})")


def selftest(work):
    """Every task's own tests pass on the seed, and its hidden tests fail there, since the work is not done."""
    for task in TASKS:
        folder = Path(tempfile.mkdtemp(dir=work)) / "project"
        shutil.copytree(HERE / "tasks" / task / "seed", folder)
        if (folder / "tests").exists():
            subprocess.run([sys.executable, "-m", "pytest", "-q"], cwd=folder, check=True, capture_output=True)
        tests = judge(folder, task)
        assert tests and not any(tests.values()), (task, tests)
    assert abs(fisher(3, 1, 1, 3) - 0.4857) < 0.001
    print(f"ok: {len(TASKS)} tasks")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--runs", type=int, default=3, help="runs per task and configuration")
    parser.add_argument("--model", default="haiku")
    parser.add_argument("--configs", default="base,rules")
    parser.add_argument("--tasks", default=",".join(TASKS))
    parser.add_argument("--max-usd", type=float, help="stop starting runs once this much is spent (required to run)")
    parser.add_argument("--out", default="results.jsonl")
    parser.add_argument("--report", metavar="FILE")
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()
    if args.report:
        return report([json.loads(line) for line in Path(args.report).read_text().splitlines()])
    with tempfile.TemporaryDirectory(prefix="gp-bench-") as work:
        if args.selftest:
            return selftest(work)
        if args.max_usd is None:
            parser.error("--max-usd is required: each run spends money")
        if "hk" in args.configs and not os.environ.get("HK_PLUGIN"):
            parser.error("the hk configurations need HK_PLUGIN, a checkout of hook-n-hooks (and HK_BIN, its built hk)")
        spent = 0.0
        # Configurations take turns, so a slow or odd hour hits all of them alike.
        plan = [(t, c) for _ in range(args.runs) for t in args.tasks.split(",") for c in args.configs.split(",")]
        for task, config in plan:
            if spent >= args.max_usd:
                print(f"stopped: {spent:.2f} USD spent")
                break
            row = run_once(task, config, args.model, work)
            spent += row["usd"]
            with open(args.out, "a") as out:
                out.write(json.dumps(row) + "\n")
            print(f"{task:10}{config:13}{sum(row['tests'].values())}/{len(row['tests'])}  {row['usd']:.3f} USD "
                  f"{row['error'] or ''}", flush=True)
    return report([json.loads(line) for line in Path(args.out).read_text().splitlines()])


if __name__ == "__main__":
    main()
