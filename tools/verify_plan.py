#!/usr/bin/env python3
"""Mechanically verify that a plan directory can be executed task by task.

Usage (from repo root):
    python3 -I tools/verify_plan.py docs/plans/<milestone> [--base main] [--keep]

What it does, for each task file T<NN>-*.md in numeric order:
  1. Extract every code block introduced by the exact line
         文件 `<path>`（完整内容，原样写入）：
     (each block is the COMPLETE content of that file).
  2. RED:   write the task's test files (paths under tests/unit/) first and run
            scripts/test.sh -> it must FAIL (skipped when the task has no test files
            or scripts/test.sh does not exist yet).
  3. GREEN: write all remaining files and run scripts/test.sh -> it must PASS and
            print exactly the `RESULT passed=N failed=0` that the task file promises.
At the end, if scripts/smoke.sh exists, it must print SMOKE PASSED.

Everything runs in a throw-away copy of `git archive <base>`; the repo is not touched.
Exit code 0 only if every check passed.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile

BLOCK = re.compile(r"文件 `([^`]+)`（完整内容，原样写入）：\n\n```[A-Za-z0-9_+-]*\n(.*?)\n```\n", re.S)
RESULT = re.compile(r"RESULT passed=(\d+) failed=0")
TASK_FILE = re.compile(r"^T(\d+)-.*\.md$")


def run(cmd, cwd):
    r = subprocess.run(cmd, cwd=cwd, shell=True, capture_output=True, text=True)
    return r.returncode, r.stdout + r.stderr


def write(root, path, body):
    if path.startswith("/") or ".." in path.split("/"):
        raise SystemExit(f"refusing unsafe path in plan: {path}")
    full = os.path.join(root, path)
    os.makedirs(os.path.dirname(full) or root, exist_ok=True)
    with open(full, "w", encoding="utf-8") as f:
        f.write(body + "\n")


def first_problem(out):
    for line in out.splitlines():
        if "SCRIPT ERROR" in line or line.startswith("FAIL") or line.startswith("ERROR"):
            return line[:160]
    return out.strip().splitlines()[-1][:160] if out.strip() else ""


def main():
    ap = argparse.ArgumentParser(description="Verify a plan directory task by task.")
    ap.add_argument("plan_dir")
    ap.add_argument("--base", default="main", help="git ref to start from (default: main)")
    ap.add_argument("--keep", action="store_true", help="keep the temporary work directory")
    opts = ap.parse_args()
    plan_dir, base, keep = opts.plan_dir, opts.base, opts.keep

    tasks = sorted(
        (int(TASK_FILE.match(n).group(1)), n) for n in os.listdir(plan_dir) if TASK_FILE.match(n)
    )
    if not tasks:
        raise SystemExit(f"no T<NN>-*.md task files in {plan_dir}")

    work = tempfile.mkdtemp(prefix="civg-verify-")
    code, out = run(f"git archive {base} | tar -x -C '{work}'", os.getcwd())
    if code != 0:
        raise SystemExit(f"git archive {base} failed:\n{out}")
    print(f"workdir: {work} (base={base})")

    ok = True
    for _, name in tasks:
        text = open(os.path.join(plan_dir, name), encoding="utf-8").read()
        blocks = BLOCK.findall(text)
        if not blocks:
            print(f"{name}: no code blocks (manual/automation task) - skipped")
            continue
        promised = RESULT.findall(text)
        if not promised:
            print(f"{name}: !! no 'RESULT passed=N failed=0' promised in task file")
            ok = False
            break
        expected = promised[-1]
        tests = [(p, b) for p, b in blocks if p.startswith("tests/unit/")]
        others = [(p, b) for p, b in blocks if not p.startswith("tests/unit/")]
        if tests and os.path.exists(os.path.join(work, "scripts/test.sh")):
            for p, b in tests:
                write(work, p, b)
            code, out = run("bash scripts/test.sh", work)
            red_ok = code != 0
            print(f"{name}: RED   {'ok ' if red_ok else '!! tests passed before implementation'} | {first_problem(out)}")
            ok &= red_ok
        for p, b in others + tests:
            write(work, p, b)
        code, out = run("bash scripts/test.sh", work)
        got = RESULT.findall(out)
        green_ok = code == 0 and got and got[-1] == expected
        print(f"{name}: GREEN {'ok ' if green_ok else '!!'} | expected passed={expected}, got {got[-1:] or 'none'}, exit={code}")
        if not green_ok:
            print(out[-2500:])
            ok = False
            break

    if ok and os.path.exists(os.path.join(work, "scripts/smoke.sh")):
        code, out = run("bash scripts/smoke.sh", work)
        smoke_ok = code == 0 and "SMOKE PASSED" in out
        print(f"SMOKE {'ok' if smoke_ok else '!! FAILED'} | {[l for l in out.splitlines() if 'started' in l or 'SMOKE' in l]}")
        ok &= smoke_ok

    if keep:
        print(f"kept workdir: {work}")
    else:
        shutil.rmtree(work, ignore_errors=True)
    print("PLAN VERIFIED" if ok else "PLAN VERIFICATION FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
