#!/usr/bin/env python3
"""Stdlib unittest contract smoke suite for an agent-up skill package root."""

import hashlib
import json
import os
import runpy
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path


def resolve_skill_dir():
    env_dir = os.environ.get("AGENT_UP_SKILL_DIR")
    if env_dir and env_dir.strip():
        return Path(env_dir).resolve()
    base = Path(__file__).resolve().parents[2]
    for candidate in (base / "agent-up", base):
        if (candidate / "bin" / "agent-up").is_file():
            return candidate.resolve()
    cwd = Path.cwd()
    for candidate in (cwd / "agent-up", cwd):
        if (candidate / "bin" / "agent-up").is_file():
            return candidate.resolve()
    raise RuntimeError("cannot locate skill package root (set AGENT_UP_SKILL_DIR)")


SKILL_DIR = resolve_skill_dir()
SKILL_CLI = SKILL_DIR / "bin" / "agent-up"


def canonical_json(obj):
    return json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


class AgentUpSmoke(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="agent-up-smoke-")).resolve()
        self.addCleanup(shutil.rmtree, self.tmp, True)

    def run_proc(self, args, cwd=None, env=None, timeout=120):
        merged_env = dict(os.environ)
        if env:
            merged_env.update(env)
        return subprocess.run(
            [str(a) for a in args],
            cwd=str(cwd if cwd is not None else self.tmp),
            env=merged_env,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )

    def check_proc(self, proc, label=""):
        if proc.returncode != 0:
            self.fail(
                "%s failed rc=%d\nstdout:\n%s\nstderr:\n%s"
                % (label, proc.returncode, proc.stdout, proc.stderr)
            )
        return proc

    def git(self, repo, *args):
        proc = self.run_proc(["git", "-C", repo, *args], cwd=repo)
        return self.check_proc(proc, "git %s" % (args,))

    def skill_cli(self, repo, *args, env=None):
        proc = self.run_proc(
            [sys.executable, str(SKILL_CLI), *args], cwd=repo, env=env
        )
        return proc

    def cli(self, repo, *args, env=None):
        return self.run_proc(
            [sys.executable, str(Path(repo) / ".agent-up" / "agent-up"), *args],
            cwd=repo,
            env=env,
        )

    def ok_cli(self, repo, *args, env=None, installed=True):
        proc = self.cli(repo, *args, env=env) if installed else self.skill_cli(repo, *args, env=env)
        return self.check_proc(proc, "agent-up %s" % (args,))

    def open_id(self, repo, slug, *extra):
        proc = self.ok_cli(repo, "open", slug, *extra)
        lines = proc.stdout.splitlines()
        first = lines[0].strip() if lines else ""
        self.assertTrue(first.startswith("opened "), proc.stdout)
        return first.split()[1]

    def new_repo(self, name="repo", branch="main"):
        repo = self.tmp / name
        repo.mkdir(parents=True, exist_ok=True)
        self.check_proc(
            self.run_proc(["git", "init", "-q", "-b", branch, str(repo)], cwd=repo),
            "git init",
        )
        self.git(repo, "config", "user.name", "Smoke Tester")
        self.git(repo, "config", "user.email", "smoke@example.com")
        self.git(repo, "config", "commit.gpgsign", "false")
        (repo / "base.txt").write_text("base\n", encoding="utf-8")
        self.git(repo, "add", "base.txt")
        self.git(repo, "commit", "-q", "-m", "initial")
        return repo

    def init_repo(self, name="repo", branch="main"):
        repo = self.new_repo(name, branch)
        self.check_proc(
            self.skill_cli(repo, "init", "--target", str(repo)), "skill init"
        )
        self.git(repo, "add", "AGENTS.md", "rules.md", "project.md", ".agent-up")
        self.git(repo, "commit", "-q", "-m", "chore(agent-up): init")
        return repo

    def ticket(self, repo, tid):
        return json.loads(
            (Path(repo) / "facts" / "tickets" / (tid + ".json")).read_text(encoding="utf-8")
        )

    def events(self, repo):
        text = (Path(repo) / "facts" / "events.jsonl").read_text(encoding="utf-8")
        return [json.loads(line) for line in text.splitlines() if line.strip()]

    def finish_simple_done(self, repo, tid, keep_worktree=False):
        self.ok_cli(repo, "verify", tid, "--by", "impl")
        self.ok_cli(repo, "review", tid, "--by", "rev", "--verdict", "pass")
        args = ["commit", tid, "--message", "chore: done %s" % tid]
        if keep_worktree:
            args.append("--keep-worktree")
        self.ok_cli(repo, *args)

    def test_init_and_installed_copy_contract(self):
        repo = self.new_repo("initcase")
        proc = self.ok_cli(repo, "init", "--target", str(repo), installed=False)
        for dst_name, tmpl in (
            ("AGENTS.md", "AGENTS.md.tmpl"),
            ("rules.md", "rules.md.tmpl"),
            ("project.md", "project.md.tmpl"),
        ):
            self.assertEqual(
                (repo / dst_name).read_bytes(),
                (SKILL_DIR / "templates" / tmpl).read_bytes(),
            )
        installed = repo / ".agent-up" / "agent-up"
        self.assertEqual(installed.read_bytes(), SKILL_CLI.read_bytes())
        self.assertTrue(os.access(str(installed), os.X_OK))
        self.assertEqual((repo / ".agent-up" / ".gitignore").read_text(), "state.lock\n")
        self.assertFalse((repo / ".agent-up" / "templates").exists())
        self.assertIn("git commit", proc.stdout)

        custom = "# my custom agents\n"
        (repo / "AGENTS.md").write_text(custom, encoding="utf-8")
        self.ok_cli(repo, "init", "--target", str(repo), installed=False)
        self.assertEqual((repo / "AGENTS.md").read_text(encoding="utf-8"), custom)

        self.git(repo, "add", "AGENTS.md", "rules.md", "project.md", ".agent-up")
        self.git(repo, "commit", "-q", "-m", "seed")
        for subcmd in (["init"], ["upgrade", "--migrate-v2"]):
            r = self.run_proc(
                [sys.executable, str(installed), *subcmd], cwd=repo
            )
            self.assertNotEqual(r.returncode, 0, subcmd)
            self.assertIn("skill", r.stderr.lower())
            self.assertNotIn("Traceback", r.stderr)

    def test_upgrade_keep_docs_diff_docs_and_v1_retire(self):
        repo = self.new_repo("upcase")
        (repo / "rules").mkdir()
        (repo / "rules" / "core.md").write_text("old v1 core\n", encoding="utf-8")
        (repo / "AGENTS.md").write_text("# local agents custom\n", encoding="utf-8")
        (repo / "project.md").write_text("# local project custom\n", encoding="utf-8")

        refused = self.skill_cli(repo, "init", "--target", str(repo))
        self.assertNotEqual(refused.returncode, 0)

        def snap_tree():
            snap = {}
            for p in sorted(Path(repo).rglob("*")):
                rel = p.relative_to(repo)
                if ".git" in rel.parts:
                    continue
                if p.is_file():
                    snap[str(rel)] = hashlib.sha256(p.read_bytes()).hexdigest()
                elif p.is_dir():
                    snap[str(rel) + "/"] = "dir"
            return snap

        before = snap_tree()
        dry = self.skill_cli(
            repo, "upgrade", "--migrate-v2", "--target", str(repo), "--diff-docs"
        )
        self.check_proc(dry, "upgrade dry-run --diff-docs")
        self.assertEqual(snap_tree(), before, "dry-run must write nothing")
        self.assertIn("keep-existing", dry.stdout)
        self.assertIn("docs-diff AGENTS.md +", dry.stdout)
        self.assertIn("--- local/AGENTS.md", dry.stdout)
        self.assertIn("+++ template/AGENTS.md", dry.stdout)
        self.assertIn("--- local/project.md", dry.stdout)

        dry_no_flag = self.skill_cli(repo, "upgrade", "--migrate-v2", "--target", str(repo))
        self.check_proc(dry_no_flag, "upgrade default dry-run")
        self.assertIn("docs-diff", dry_no_flag.stdout)
        self.assertNotIn("--- local/AGENTS.md", dry_no_flag.stdout)

        conf = self.skill_cli(
            repo, "upgrade", "--migrate-v2", "--target", str(repo), "--confirm"
        )
        self.check_proc(conf, "upgrade confirm")
        self.assertNotIn("--- local/AGENTS.md", conf.stdout)
        self.assertFalse((repo / "rules" / "core.md").exists())
        self.assertEqual(
            (repo / "retired" / "v1" / "rules" / "core.md").read_text(encoding="utf-8"),
            "old v1 core\n",
        )
        self.assertTrue((repo / "retired" / "v1" / "README.md").is_file())
        self.assertEqual(
            (repo / "AGENTS.md").read_text(encoding="utf-8"), "# local agents custom\n"
        )
        self.assertEqual(
            (repo / "project.md").read_text(encoding="utf-8"), "# local project custom\n"
        )
        self.assertEqual((repo / ".agent-up" / "agent-up").read_bytes(), SKILL_CLI.read_bytes())
        self.check_proc(self.cli(repo, "doctor"), "doctor after upgrade")

    def test_main_chain_worktree_and_gates(self):
        nc_repo = self.init_repo("numcontract")
        base = ("--goal", "g", "--why", "w", "--accept", "a", "--verify", "true")
        r1 = self.ok_cli(nc_repo, "open", "demo", *base)
        self.assertIn("opened 01-demo (status=proposed)", r1.stdout)
        self.assertIn("authorize 01-demo ", r1.stdout)
        self.assertEqual(r1.stderr, "")
        t2 = self.open_id(nc_repo, "2026-12-25-x", *base)
        self.assertEqual(t2, "02-2026-12-25-x")
        t3 = self.open_id(nc_repo, "x", *base)
        self.assertEqual(t3, "03-x")
        for bad_slug in ("", "   ", "Bad_ID", "has space", "a/b", "dot.name"):
            bad = self.cli(nc_repo, "open", bad_slug, *base)
            self.assertEqual(bad.returncode, 1, bad.stderr)
            self.assertNotIn("Traceback", bad.stderr)
        no_pos = self.cli(nc_repo, "open", *base)
        self.assertNotEqual(no_pos.returncode, 0)
        slug_flag = self.cli(nc_repo, "open", "--slug", "x", *base)
        self.assertNotEqual(slug_flag.returncode, 0)
        tdir = nc_repo / "facts" / "tickets"
        self.assertEqual(len(list(tdir.glob("*.json"))), 3)
        shutil.copyfile(tdir / "03-x.json", tdir / "03-dup.json")
        legacy = self.ok_cli(nc_repo, "open", "legacy", *base)
        self.assertIn("opened 04-legacy", legacy.stdout)
        self.assertEqual(legacy.stderr, "")
        (tdir / "03-dup.json").unlink()
        self.ok_cli(nc_repo, "note", t3, "--text", "refresh progress")
        self.ok_cli(nc_repo, "doctor")

        repo = self.init_repo("mainchain")
        tid = self.open_id(
            repo,
            "flow-1",
            "--goal", "smoke main chain",
            "--why", "contract",
            "--scope", "src",
            "--accept", "src/ok.txt says ok",
            "--verify", "test -f src/ok.txt && grep -q '^ok$' src/ok.txt",
            "--authorize", "approved by smoke",
        )
        self.assertEqual(self.ticket(repo, tid)["status"], "authorized")
        self.ok_cli(repo, "start", tid, "--by", "impl")
        t = self.ticket(repo, tid)
        self.assertEqual(t["status"], "in_progress")
        self.assertEqual(t["worktree"]["branch"], "ticket/%s" % tid)
        self.assertEqual(t["worktree"]["target_branch"], "main")
        wt = Path(repo) / ".worktrees" / tid
        self.assertTrue(wt.is_dir())
        (wt / "src").mkdir(parents=True, exist_ok=True)
        (wt / "src" / "ok.txt").write_text("ok\n", encoding="utf-8")
        self.ok_cli(repo, "verify", tid, "--by", "impl")
        log_rel = self.ticket(repo, tid)["records"]["verifications"][-1]["log_path"]
        self.assertEqual(
            stat.S_IMODE((Path(repo) / log_rel).stat().st_mode), 0o644
        )
        same_rev = self.cli(repo, "review", tid, "--by", "impl", "--verdict", "pass")
        self.assertNotEqual(same_rev.returncode, 0)
        self.ok_cli(repo, "review", tid, "--by", "rev", "--verdict", "pass")
        self.assertEqual(self.ticket(repo, tid)["status"], "review_pass")
        self.ok_cli(repo, "commit", tid, "--message", "feat: flow-1 product")
        t = self.ticket(repo, tid)
        self.assertEqual(t["status"], "done")
        sha = t["records"]["commit"]["sha"]
        self.assertEqual(
            self.git(repo, "rev-parse", "HEAD~1").stdout.strip(), sha
        )
        self.git(repo, "merge-base", "--is-ancestor", sha, "HEAD")
        self.assertEqual(
            self.git(repo, "log", "-1", "--format=%s", sha).stdout.strip(),
            "feat: flow-1 product",
        )
        self.assertFalse(wt.exists())
        self.assertEqual(self.git(repo, "branch", "--list", "ticket/%s" % tid).stdout.strip(), "")
        doc = self.ok_cli(repo, "doctor")
        self.assertIn("doctor: ok", doc.stdout)
        self.assertEqual(self.cli(repo, "next", tid).stdout.strip(), "none")

    def test_empty_commit_and_clean_keep_worktree(self):
        repo = self.init_repo("emptyc")
        tid = self.open_id(
            repo, "emp-1",
            "--goal", "no product change", "--why", "empty commit",
            "--scope", "src", "--accept", "empty recorded",
            "--verify", "true", "--authorize", "go",
        )
        self.ok_cli(repo, "start", tid, "--by", "impl")
        self.finish_simple_done(repo, tid)
        t = self.ticket(repo, tid)
        self.assertEqual(t["records"]["commit"]["paths"], [])
        sha = t["records"]["commit"]["sha"]
        self.assertEqual(
            self.git(repo, "rev-parse", "%s^{tree}" % sha).stdout.strip(),
            self.git(repo, "rev-parse", "%s~1^{tree}" % sha).stdout.strip(),
        )
        self.assertFalse((repo / ".worktrees" / tid).exists())

    def test_clean_keep_worktree_metadata(self):
        repo = self.init_repo("cleanc")
        tid = self.open_id(
            repo, "keep-1",
            "--goal", "keep worktree then clean", "--why", "clean contract",
            "--scope", "src", "--accept", "done", "--verify", "true", "--authorize", "go",
        )
        self.ok_cli(repo, "start", tid, "--by", "impl")
        self.finish_simple_done(repo, tid, keep_worktree=True)
        self.assertTrue((repo / ".worktrees" / tid).exists())
        self.ok_cli(repo, "clean", tid)
        self.assertFalse((repo / ".worktrees" / tid).exists())
        self.assertEqual(self.git(repo, "branch", "--list", "ticket/%s" % tid).stdout.strip(), "")
        self.assertEqual(self.ticket(repo, tid)["worktree"]["path"], ".worktrees/%s" % tid)

    def test_strict_scope_and_relaxed_warning(self):
        repo = self.init_repo("scope")
        t1 = self.open_id(
            repo, "ss-1",
            "--goal", "strict", "--why", "strict", "--scope", "src", "--strict-scope",
            "--accept", "a", "--verify", "true", "--authorize", "go",
        )
        self.ok_cli(repo, "start", t1, "--by", "impl", "--no-worktree")
        (Path(repo) / "outside.txt").write_text("outside\n", encoding="utf-8")
        self.ok_cli(repo, "verify", t1, "--by", "impl")
        bad_rev = self.cli(repo, "review", t1, "--by", "rev", "--verdict", "pass")
        self.assertNotEqual(bad_rev.returncode, 0)
        self.assertIn("outside", bad_rev.stderr)
        self.ok_cli(repo, "scope", t1, "--add", "outside.txt", "--why", "expand")
        self.ok_cli(repo, "review", t1, "--by", "rev", "--verdict", "pass")
        narrow = self.cli(repo, "scope", t1, "--remove", "src", "--why", "still has outside")
        self.check_proc(narrow, "scope remove non-empty ok")
        bad_empty = self.cli(repo, "scope", t1, "--remove", "outside.txt", "--why", "empty")
        self.assertNotEqual(bad_empty.returncode, 0)

        t2 = self.open_id(
            repo, "rel-1",
            "--goal", "relaxed", "--why", "relaxed", "--scope", "src",
            "--accept", "a", "--verify", "true", "--authorize", "go",
        )
        self.ok_cli(repo, "start", t2, "--by", "impl", "--no-worktree")
        (Path(repo) / "extra.txt").write_text("extra\n", encoding="utf-8")
        self.ok_cli(repo, "verify", t2, "--by", "impl")
        rev = self.ok_cli(repo, "review", t2, "--by", "rev", "--verdict", "pass")
        self.assertIn("outside ticket scope", rev.stderr)
        self.assertIn("extra.txt", self.ticket(repo, t2)["records"]["review"]["out_of_scope"])

    def test_verify_timeout(self):
        repo = self.init_repo("timeout")
        tid = self.open_id(
            repo, "to-1",
            "--goal", "timeout", "--why", "timeout", "--scope", "src",
            "--accept", "a", "--verify", "sleep 5", "--authorize", "go",
        )
        self.ok_cli(repo, "start", tid, "--by", "impl", "--no-worktree")
        started = time.monotonic()
        proc = self.cli(repo, "verify", tid, "--by", "impl", env={"AGENT_UP_VERIFY_TIMEOUT": "0.5"})
        elapsed = time.monotonic() - started
        self.assertEqual(proc.returncode, 1, proc.stderr)
        self.assertLess(elapsed, 4.0, "timeout should kill process promptly")
        v = self.ticket(repo, tid)["records"]["verifications"][-1]
        self.assertTrue(v["timed_out"])
        self.assertFalse(v["ok"])
        self.assertEqual(v["exit_code"], 124)
        self.assertEqual(self.ticket(repo, tid)["status"], "in_progress")
        self.ok_cli(repo, "note", tid, "--text", "lock released", env={"AGENT_UP_LOCK_TIMEOUT": "2"})
        self.ok_cli(repo, "doctor")

    def test_ledger_chain_and_tamper_audit(self):
        repo = self.init_repo("ledger")
        tid = self.open_id(
            repo, "lg-1", "--goal", "g", "--why", "w", "--scope", "src",
            "--accept", "a", "--verify", "true",
        )
        for i in range(3):
            self.ok_cli(repo, "note", tid, "--text", "note %d" % i)
        ep = Path(repo) / "facts" / "events.jsonl"
        raw_lines = [l for l in ep.read_text(encoding="utf-8").splitlines() if l.strip()]
        self.assertEqual(len(raw_lines), 4)
        prev = "0" * 64
        for i, line in enumerate(raw_lines, 1):
            obj = json.loads(line)
            self.assertEqual(obj["seq"], i)
            self.assertEqual(obj["prev"], prev)
            body = dict(obj)
            h = body.pop("hash")
            self.assertEqual(h, hashlib.sha256(canonical_json(body).encode("utf-8")).hexdigest())
            prev = hashlib.sha256(canonical_json(obj).encode("utf-8")).hexdigest()
        self.ok_cli(repo, "doctor")

        tpath = Path(repo) / "facts" / "tickets" / ("%s.json" % tid)
        orig_ep_bytes = ep.read_bytes()
        orig_t_bytes = tpath.read_bytes()
        tampered = list(raw_lines)
        obj2 = json.loads(tampered[1])
        obj2["text"] = "tampered-body-value"
        tampered[1] = json.dumps(obj2, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
        self.assertNotEqual(tampered[1], raw_lines[1])
        ep.write_text("\n".join(tampered) + "\n", encoding="utf-8")
        bad_doc = self.cli(repo, "doctor")
        self.assertNotEqual(bad_doc.returncode, 0)
        self.assertIn("line 2", bad_doc.stderr)
        self.assertIn("hash mismatch", bad_doc.stderr)
        self.ok_cli(repo, "note", tid, "--text", "after middle tamper")
        bad_doc2 = self.cli(repo, "doctor")
        self.assertNotEqual(bad_doc2.returncode, 0, "middle tamper must not be whitewashed")
        self.assertIn("line 2", bad_doc2.stderr)
        ep.write_bytes(orig_ep_bytes)
        tpath.write_bytes(orig_t_bytes)
        self.ok_cli(repo, "doctor")

    def test_dependencies_and_cancel_clean_doctor_warnings(self):
        repo = self.init_repo("depsclean")
        t1 = self.open_id(
            repo, "dep-a", "--goal", "dep", "--why", "w", "--scope", "src",
            "--accept", "a", "--verify", "true",
        )
        t2 = self.open_id(
            repo, "dep-b", "--goal", "child", "--why", "w", "--scope", "src",
            "--accept", "a", "--verify", "true", "--after", t1, "--authorize", "go",
        )
        self.assertEqual(self.ticket(repo, t2)["depends_on"], [t1])
        bad_start = self.cli(repo, "start", t2, "--by", "impl")
        self.assertNotEqual(bad_start.returncode, 0)
        self.assertIn("%s (proposed)" % t1, bad_start.stderr)
        self.assertFalse((repo / ".worktrees" / t2).exists())
        cyc = self.cli(repo, "edit", t1, "--after", t2)
        self.assertNotEqual(cyc.returncode, 0)
        self.assertIn("cycle", cyc.stderr)

        self.ok_cli(repo, "authorize", t1, "--note", "go")
        self.ok_cli(repo, "start", t1, "--by", "impl", "--no-worktree")
        self.ok_cli(repo, "verify", t1, "--by", "impl")
        self.ok_cli(repo, "review", t1, "--by", "rev", "--verdict", "pass")
        self.ok_cli(repo, "commit", t1, "--message", "chore: dep-a done")
        self.ok_cli(repo, "start", t2, "--by", "impl")
        # cancel with leftover worktree -> clean hint + doctor stderr warning (exit 0, doctor: ok)
        canc = self.ok_cli(repo, "cancel", t2, "--reason", "cancel for clean")
        self.assertIn("clean", canc.stdout)
        doc = self.ok_cli(repo, "doctor")
        self.assertIn("doctor: ok", doc.stdout)
        self.assertIn(t2, doc.stderr)
        self.ok_cli(repo, "clean", t2)
        doc2 = self.ok_cli(repo, "doctor")
        self.assertNotIn(t2, doc2.stderr)
        self.assertEqual(
            self.cli(repo, "clean").returncode, 0
        )

    def test_ledger_append_missing_trailing_newline(self):
        repo = self.init_repo("tailnl")
        tid = self.open_id(
            repo, "nl-1", "--goal", "g", "--why", "w", "--scope", "src",
            "--accept", "a", "--verify", "true",
        )
        ep = Path(repo) / "facts" / "events.jsonl"
        raw = ep.read_bytes()
        self.assertTrue(raw.endswith(b"\n"))
        ep.write_bytes(raw[:-1])
        self.ok_cli(repo, "note", tid, "--text", "after stripped newline")
        lines = [l for l in ep.read_text(encoding="utf-8").splitlines() if l.strip()]
        self.assertEqual(len(lines), 2)
        prev_obj = json.loads(lines[0])
        last_obj = json.loads(lines[1])
        self.assertEqual(last_obj["seq"], prev_obj["seq"] + 1)
        self.assertEqual(
            last_obj["prev"],
            hashlib.sha256(canonical_json(prev_obj).encode("utf-8")).hexdigest(),
        )
        self.ok_cli(repo, "doctor")

        lines[-1] = lines[-1].replace('"text"', '"text-x"', 1)
        ep.write_text("\n".join(lines) + "\n", encoding="utf-8")
        before_bytes = ep.read_bytes()
        bad = self.cli(repo, "note", tid, "--text", "must not append")
        self.assertNotEqual(bad.returncode, 0)
        self.assertIn("events ledger is invalid", bad.stderr)
        self.assertEqual(ep.read_bytes(), before_bytes)

    def test_upgrade_diff_stats_exact_dash_lines(self):
        repo = self.init_repo("diffdash")
        mod_ns = runpy.run_path(str(SKILL_CLI))
        (repo / "project.md").write_bytes(b"---\n--x\ncommon\n")
        plan = {
            "entries": [
                {
                    "relpath": "project.md",
                    "action": "keep-existing",
                    "data": b"+++y\n++z\ncommon\n",
                }
            ]
        }
        items = mod_ns["collect_keep_existing_docs_diff"](repo, plan)
        self.assertEqual(len(items), 1)
        self.assertEqual((items[0]["added"], items[0]["removed"]), (2, 2))

        tmpl_lines = (SKILL_DIR / "templates" / "project.md.tmpl").read_text(encoding="utf-8").splitlines()
        self.assertNotIn("---", tmpl_lines)
        self.assertNotIn("--x", tmpl_lines)
        (repo / "project.md").write_text("---\n--x\n", encoding="utf-8")
        r = self.skill_cli(repo, "upgrade", "--migrate-v2", "--target", str(repo))
        self.check_proc(r, "upgrade dry-run stats")
        self.assertRegex(r.stdout, r"docs-diff project\.md \+\d+/-2\b")

    def test_git_init_master_branch_compat(self):
        repo = self.init_repo("masterrepo", branch="master")
        self.assertEqual(self.git(repo, "branch", "--show-current").stdout.strip(), "master")
        tid = self.open_id(
            repo, "m-1", "--goal", "master branch", "--why", "compat",
            "--scope", "src", "--accept", "file", "--verify", "test -f src/m.txt",
            "--authorize", "go",
        )
        self.ok_cli(repo, "start", tid, "--by", "impl")
        self.assertEqual(self.ticket(repo, tid)["worktree"]["target_branch"], "master")
        wt = Path(repo) / ".worktrees" / tid
        (wt / "src").mkdir(parents=True, exist_ok=True)
        (wt / "src" / "m.txt").write_text("on master\n", encoding="utf-8")
        self.finish_simple_done(repo, tid)
        self.assertEqual(self.git(repo, "branch", "--show-current").stdout.strip(), "master")
        self.assertEqual(
            self.git(repo, "show", "master:src/m.txt").stdout, "on master\n"
        )
        self.assertEqual(self.git(repo, "branch", "--list", "main").stdout.strip(), "")
        self.ok_cli(repo, "doctor")


if __name__ == "__main__":
    unittest.main(verbosity=1)
