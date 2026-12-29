#!/usr/bin/python3
"""Tests scripts/device-queue with real competing processes, a fake `hc` and temporary state.

Run: scripts/test-device-queue.py. It never touches the real queue, Herdr, a simulator or a phone.
"""
import hashlib, importlib.machinery, importlib.util, json, os, re, shutil, signal, sqlite3, subprocess, sys, tempfile, threading, time, unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOL = os.path.join(ROOT, "scripts/device-queue")
SHA = subprocess.check_output(["git", "-C", ROOT, "rev-parse", "HEAD"], text=True).strip()

OLDER = "555da082989ce722a830de0fcb76ed02cafedefb"  # the first version agents used

FAKE_HC = """#!/bin/sh
cd "${0%/*}/herdr" && echo "$2" >> calls
[ -e hang ] && exec sleep 60
[ -e down ] && echo "cannot reach server" && exit 1
[ -e "$2.json" ] && exec cat "$2.json"
echo '{"error":{"kind":"not_found"}}'; exit 3
"""
# Stands in for the program in a terminal, so commands really run underneath it.
SHELL = """
import json, os, subprocess, sys, threading
lock = threading.Lock()
def run(job):
    out = subprocess.run(job["argv"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
                         text=True, env=dict(os.environ, **job["env"]))
    with lock: print(json.dumps([job["id"], out.returncode, out.stdout]), flush=True)
for line in sys.stdin: threading.Thread(target=run, args=(json.loads(line),)).start()
"""


class Terminal:
    def __init__(self, test, address, born):
        self.test, self.address, self.born, self.answers, self.count = test, address, born, {}, 0
        self.process = subprocess.Popen([sys.executable, "-c", SHELL], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                        text=True, cwd=ROOT, env=dict(os.environ, ICHIDO_QUEUE_DIR=test.dir))
        self.news = threading.Condition()
        self.reader = threading.Thread(target=self.read, daemon=True)
        self.reader.start()
        self.record("live")

    def read(self):
        for line in self.process.stdout:
            number, *answer = json.loads(line)
            with self.news:
                self.answers[number] = answer
                self.news.notify_all()

    def record(self, state, **more):
        self.test.herdr(**{self.address: dict({"address": self.address, "created_ms": self.born, "pid": self.process.pid,
                                               "state": state, "status": {"state": "working"}}, **more)})

    def start(self, *argv, tool=TOOL, **env):
        self.count += 1
        job = {"id": self.count, "argv": [tool, *argv], "env": dict({"HC_TERMINAL_ID": self.address}, **env)}
        self.process.stdin.write(json.dumps(job) + "\n")
        self.process.stdin.flush()
        return self.count

    def result(self, number, timeout=20):
        with self.news:
            if not self.news.wait_for(lambda: number in self.answers, timeout):
                raise AssertionError("no answer in %ss" % timeout)
            return self.answers[number]

    def run(self, *argv, **env):
        return self.result(self.start(*argv, **env))

    def token(self, ticket, resource="sim", *more):
        code, out = self.run("request", ticket, resource, *more)
        self.test.assertIn("HELD", out)
        return re.search(r"^token (\S+)$", out, re.M).group(1)

    def commands(self):
        found = subprocess.run(["pgrep", "-P", str(self.process.pid)], stdout=subprocess.PIPE, text=True)
        return [int(pid) for pid in found.stdout.split()]

    def die(self):
        """End the terminal and return its commands that were still running."""
        left = self.commands() if self.process.poll() is None else []
        self.process.kill()
        self.process.wait()
        return left


class DeviceQueueTests(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="device-queue-test-")
        os.mkdir(self.dir + "/herdr")
        self.terminals = []
        with open(self.dir + "/hc", "w") as file:
            file.write(FAKE_HC)
        os.chmod(self.dir + "/hc", 0o700)
        self.boss = self.terminal("t0")

    def tearDown(self):
        left = [pid for terminal in self.terminals for pid in terminal.die()]
        for terminal in self.terminals:
            terminal.reader.join(2)
            terminal.process.stdin.close()
            terminal.process.stdout.close()
        self.assertExits(left)
        shutil.rmtree(self.dir)

    def herdr(self, **changes):
        """Set a terminal's record, or switch the whole fake server to `down` or `hang`."""
        for name, value in changes.items():
            path = "%s/herdr/%s" % (self.dir, name)
            if isinstance(value, dict):
                with open(path + ".next", "w") as file:
                    json.dump(value, file)
                os.replace(path + ".next", path + ".json")
            elif value:
                open(path, "w").close()
            elif os.path.exists(path):
                os.remove(path)

    def terminal(self, address, born=1000):
        self.terminals.append(Terminal(self, address, born))
        return self.terminals[-1]

    def open(self, *kinds):
        for kind in kinds or ("sim",):
            self.assertEqual(self.boss.run("open", kind)[0], 0)

    def status(self):
        code, out = self.boss.run("status")
        self.assertEqual(code, 0, out)
        return out

    def view(self, kind):
        code, out = self.boss.run("status", "--json")
        self.assertEqual(code, 0, out)
        return next(r for r in json.loads(out)["resources"] if r["kind"] == kind)

    def calls(self):
        with open(self.dir + "/herdr/calls") as file:
            return len(file.readlines())

    def until(self, text, present=True):
        end = time.time() + 15
        while (text in self.status()) != present:
            self.assertLess(time.time(), end, self.status())
            time.sleep(0.05)

    def assertExits(self, commands, within=15):
        """Nothing keeps waiting for a terminal that ended."""
        end = time.time() + within
        for pid in commands:
            while subprocess.run(["ps", "-p", str(pid)], stdout=subprocess.DEVNULL).returncode == 0:
                if time.time() > end:
                    os.kill(pid, signal.SIGKILL)
                    self.fail("command %d outlived its terminal" % pid)
                time.sleep(0.05)

    def assertHeld(self, *numbers):
        self.assertEqual([r[0] for r in self.rows("SELECT id FROM requests WHERE state = 'held' ORDER BY id")], list(numbers))

    def rows(self, query, *values):
        db = sqlite3.connect(self.dir + "/queue.sqlite3", timeout=30)
        try:
            return db.execute(query, values).fetchall()
        finally:
            db.close()

    def test_competitors_get_two_simulators_in_order(self):
        self.open()
        workers = [self.terminal("t%d" % n) for n in range(1, 7)]
        first = [w.token("GOW-%d" % n) for n, w in enumerate(workers[:2], 1)]
        waits = []
        for n, worker in enumerate(workers[2:], 3):
            waits.append(worker.start("request", "GOW-%d" % n, "sim", "--wait"))
            self.until("GOW-%d " % n)
        self.assertIn("SIMULATORS  2/2 in use", self.status())
        tokens = first
        for n, (worker, wait) in enumerate(zip(workers[2:], waits), 3):
            began = time.time()
            self.assertEqual(self.boss.run("release", tokens.pop(0))[0], 0)
            code, out = worker.result(wait, 5)  # far below the 30 s heartbeat: the release woke it
            self.assertLess(time.time() - began, 5)
            self.assertIn("HELD #%d GOW-%d" % (n, n), out)
            tokens.append(re.search(r"token (\S+)", out).group(1))
            self.assertEqual(self.rows("SELECT COUNT(*) FROM requests WHERE state = 'held'"), [(2,)])

    def test_simultaneous_requests_never_exceed_capacity(self):
        self.open()
        workers = [self.terminal("t%d" % n) for n in range(1, 13)]
        jobs = [(w, w.start("request", "GOW-%d" % n, "sim", "--wait")) for n, w in enumerate(workers, 1)]
        done, overlapping = [], []

        def finish(worker, job):
            code, out = worker.result(job, 60)
            overlapping.append(self.rows("SELECT COUNT(*) FROM requests WHERE state = 'held'")[0][0])
            done.append(worker.run("release", re.search(r"token (\S+)", out).group(1))[0])

        threads = [threading.Thread(target=finish, args=job) for job in jobs]
        [t.start() for t in threads]
        [t.join() for t in threads]
        self.assertEqual(done, [0] * 12)
        self.assertLessEqual(max(overlapping), 2)
        grants = [r[0] for r in self.rows("SELECT id FROM requests ORDER BY granted, id")]
        self.assertEqual(grants, sorted(grants))

    def test_queued_is_not_success(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        self.assertEqual(a.run("request", "GOW-1", "iphone", "--rev", SHA)[0], 0)
        code, out = b.run("request", "GOW-2", "iphone", "--rev", SHA)
        self.assertEqual(code, 75)
        self.assertNotIn("token", out)

    def test_same_request_twice_is_one_request(self):
        self.open()
        worker = self.terminal("t1")
        jobs = [worker.start("request", "gow-1", "sim") for _ in range(8)]
        tokens = {re.search(r"token (\S+)", worker.result(j)[1]).group(1) for j in jobs}
        self.assertEqual(len(tokens), 1)
        self.assertEqual(self.rows("SELECT COUNT(*) FROM requests"), [(1,)])

    def test_resources_do_not_block_each_other(self):
        self.open("sim", "iphone", "path")
        worker, other = self.terminal("t1"), self.terminal("t2")
        for ticket in ("GOW-1", "GOW-2"):
            worker.token(ticket)
        self.assertIn("QUEUED", other.run("request", "GOW-3", "sim")[1])
        self.assertIn("not open yet", other.run("request", "GOW-3", "cloud")[1])
        self.boss.run("capacity", "cloud", "1")
        self.open("cloud")
        other.token("GOW-3", "cloud")
        other.token("GOW-3", "iphone", "--rev", SHA)
        other.token("GOW-3", "path:build/ios-derived")

    def test_folders_conflict_by_real_location(self):
        self.open("path")
        a, b = self.terminal("t1"), self.terminal("t2")
        os.makedirs(self.dir + "/Out/one")
        os.symlink(self.dir + "/Out", self.dir + "/link")
        token = a.token("GOW-1", "path:%s/Out/one" % self.dir)
        for spelling in ("/link/one", "/OUT/ONE", "/Out/x/../one", "/Out", "/Out/one/new"):
            self.assertIn("QUEUED", b.run("request", "GOW-2", "path:" + self.dir + spelling)[1], spelling)
            b.run("cancel", "GOW-2", "path:" + self.dir + spelling)
        b.token("GOW-2", "path:%s/Out/one-more" % self.dir)
        a.run("release", token)
        b.token("GOW-2", "path:%s/link/one" % self.dir)

    def test_phone_is_exclusive_and_tracks_its_build(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        self.assertEqual(a.run("request", "GOW-1", "iphone")[0], 1)
        self.assertEqual(a.run("request", "GOW-1", "iphone", "--rev", "no-such-commit")[0], 1)
        token = a.token("GOW-1", "iphone", "--rev", "HEAD")
        self.assertIn("QUEUED", b.run("request", "GOW-2", "iphone", "--rev", SHA)[1])
        self.assertIn("build on phone: unknown", self.status())
        a.run("installed", token, "--rev", "HEAD")
        a.run("release", token)
        self.assertIn("build on phone: %s  (GOW-1" % SHA, self.status())
        b.run("release", b.token("GOW-2", "iphone", "--rev", SHA))  # recorded nothing
        self.assertIn("build on phone: unknown", self.status())

    def test_dead_holder_is_quarantined_until_checked(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        old = a.token("GOW-1", "iphone", "--rev", SHA)
        a.run("installed", old, "--rev", SHA)
        wait = b.start("request", "GOW-2", "iphone", "--rev", SHA, "--wait")
        self.until("#2 ")
        a.record("finished")
        self.assertEqual(self.view("iphone")["holders"][0]["flags"], ["owner_unconfirmed"])  # its program still runs
        a.die()
        self.assertEqual(self.view("iphone")["holders"][0]["flags"], ["quarantined"])
        self.assertIn("QUARANTINED", self.status())
        self.assertEqual(b.run("request", "GOW-2", "iphone", "--rev", SHA)[0], 75)
        self.assertEqual(self.boss.run("revoke", "1", "--reason", "terminal ended")[0], 1)
        self.assertHeld(1)
        self.assertEqual(self.boss.run("revoke", "1", "--reason", "phone checked", "--stopped")[0], 0)
        self.assertIn("HELD #2", b.result(wait, 5)[1])
        self.assertIn("build on phone: unknown", self.status())
        self.assertEqual(b.run("release", old)[0], 4)
        self.assertHeld(2)

    def test_nobody_passes_an_owner_herdr_cannot_confirm(self):
        self.open("iphone")
        a, b, c = (self.terminal("t%d" % n) for n in (1, 2, 3))
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        b.run("request", "GOW-2", "iphone", "--rev", SHA)
        c.run("request", "GOW-3", "iphone", "--rev", SHA)
        b.record("lost")  # Herdr may still recover it
        a.run("release", token)
        self.assertHeld()
        self.assertEqual(self.view("iphone")["queue"][0]["flags"], ["owner_unconfirmed"])
        b.record("live")
        self.assertEqual(c.run("request", "GOW-3", "iphone", "--rev", SHA)[0], 75)  # any command moves the line on
        self.assertHeld(2)

    def test_reused_address_is_a_different_owner(self):
        self.open()
        a = self.terminal("t1")
        a.token("GOW-1")
        a.die()
        again = self.terminal("t1", born=2000)
        self.assertIn("HELD #2", again.run("request", "GOW-1", "sim")[1])
        self.assertHeld(1, 2)
        self.assertEqual([h["flags"] for h in self.view("sim")["holders"]], [["quarantined"], []])

    def test_recovered_terminal_gets_its_slot_back(self):
        self.open()
        a = self.terminal("t1")
        token = a.token("GOW-1")
        a.die()
        a.record("restarting")
        self.assertHeld(1)
        self.assertEqual(self.terminal("t1").token("GOW-1"), token)  # same terminal, new program
        self.assertEqual(self.view("sim")["holders"][0]["flags"], [])

    def test_cleanup_loses_to_a_terminal_recovered_meanwhile(self):
        self.open()
        a = self.terminal("t1")
        self.boss.run("pause", "sim")
        a.run("request", "GOW-1", "sim")
        os.environ["ICHIDO_QUEUE_DIR"] = self.dir
        try:
            loader = importlib.machinery.SourceFileLoader("device_queue", TOOL)
            tool = importlib.util.module_from_spec(importlib.util.spec_from_loader("device_queue", loader))
            sys.dont_write_bytecode = True
            loader.exec_module(tool)
        finally:
            del os.environ["ICHIDO_QUEUE_DIR"]
        db, real = tool.connect(), tool.check

        def seen_gone_then_recovered(row, limit):
            self.assertEqual(real(row, limit)[0], "gone")
            db.execute("UPDATE requests SET pid = ?, pid_start = 'later'", (os.getpid(),))
            return "gone", None, None

        db.execute("UPDATE resources SET open = 1")
        a.record("finished")
        a.die()
        tool.check = seen_gone_then_recovered
        tool.settle(db)
        self.assertEqual(self.rows("SELECT state FROM requests"), [("queued",)])
        db.close()

    def test_waiter_that_disappears_is_skipped(self):
        self.open("iphone")
        a, b, c = (self.terminal("t%d" % n) for n in (1, 2, 3))
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        b.start("request", "GOW-2", "iphone", "--rev", SHA, "--wait")
        self.until("#2 ")
        wait = c.start("request", "GOW-3", "iphone", "--rev", SHA, "--wait")
        self.until("#3 ")
        b.record("finished")
        b.die()
        a.run("release", token)
        self.assertIn("HELD #3", c.result(wait, 10)[1])
        self.assertEqual(self.rows("SELECT state FROM requests WHERE id = 2"), [("gone",)])

    def test_stopped_wait_keeps_its_place(self):
        self.open("iphone")
        a, b, c = (self.terminal("t%d" % n) for n in (1, 2, 3))
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        self.assertEqual(b.run("request", "GOW-2", "iphone", "--rev", SHA, "--wait", "--timeout", "0.5")[0], 124)
        c.run("request", "GOW-3", "iphone", "--rev", SHA)
        a.run("release", token)  # b is busy elsewhere and still comes first
        self.assertIn("HELD #2", b.run("request", "GOW-2", "iphone", "--rev", SHA)[1])

    def test_waiting_uses_no_cpu(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        a.token("GOW-1", "iphone", "--rev", SHA)
        b.start("request", "GOW-2", "iphone", "--rev", SHA, "--wait")
        self.until("#2 ")
        time.sleep(1)
        pid = b.commands()[0]
        cpu = lambda: subprocess.check_output(["ps", "-o", "cputime=", "-p", str(pid)], text=True)
        before = cpu()
        time.sleep(3)
        self.assertEqual(cpu(), before)

    def test_waiters_do_not_poll_herdr_and_keep_their_timeout(self):
        self.open("iphone")
        a, *others = [self.terminal("t%d" % n) for n in range(1, 6)]
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        for n, worker in enumerate(others, 2):
            worker.start("request", "GOW-%d" % n, "iphone", "--rev", SHA, "--wait")
            self.until("#%d " % n)
        calls = self.calls()
        for _ in range(5):  # wakes every waiter without freeing the phone
            a.run("installed", token, "--rev", SHA)
        time.sleep(1)
        self.assertEqual(self.calls(), calls)
        db = sqlite3.connect(self.dir + "/queue.sqlite3")
        db.execute("UPDATE requests SET state = 'released', ended = 1 WHERE id = 1")  # free, but its owner crashed before granting
        db.commit()
        number = db.execute("SELECT id FROM requests WHERE ticket = 'GOW-3'").fetchone()[0]
        db.close()
        began = time.time()
        self.herdr(hang=True)
        self.assertEqual(self.watch(number, 1).wait(), 124)
        self.assertLess(time.time() - began, 4)
        self.herdr(hang=False)

    def watch(self, number, timeout, setup=""):
        code = ("import importlib.machinery as m, importlib.util as u, sys; sys.dont_write_bytecode = True\n"
                "l = m.SourceFileLoader('q', %r); q = u.module_from_spec(u.spec_from_loader('q', l)); l.exec_module(q)\n%s\n"
                "try: code = q.watch(q.connect(), %d, %r)\nexcept q.Stop as stop: code = stop.code\nsys.exit(code)"
                % (TOOL, setup, number, timeout))
        return subprocess.Popen([sys.executable, "-c", code], env=dict(os.environ, ICHIDO_QUEUE_DIR=self.dir),
                                stdout=subprocess.DEVNULL)

    def test_wait_ends_with_its_terminal(self):
        a = self.terminal("t1")
        a.run("request", "GOW-1", "sim")
        a.start("request", "GOW-1", "sim", "--wait")
        time.sleep(0.5)
        missed = self.watch(1, None, "q.select.KQ_NOTE_EXIT = 0; q.HEARTBEAT = 0.5")  # never told about the exit
        time.sleep(0.5)
        self.assertIsNone(missed.poll())
        self.assertExits(a.die())
        self.assertEqual(missed.wait(10), 4)
        self.assertEqual(self.watch(1, None).wait(10), 4)  # gone before it even started

    def test_cancel_ends_the_wait_and_never_drops_a_held_slot(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        wait = b.start("request", "GOW-2", "iphone", "--rev", SHA, "--wait")
        self.until("#2 ")
        self.assertIn("Nothing", a.run("cancel", "GOW-2", "iphone")[1])  # someone else's
        self.assertIn("CANCELLED #2", b.run("cancel", "GOW-2", "iphone")[1])
        self.assertEqual(b.result(wait, 5)[0], 4)
        self.assertIn("Nothing", b.run("cancel", "GOW-2", "iphone")[1])
        self.assertEqual(a.run("cancel", "GOW-1", "iphone")[0], 1)
        a.run("release", token)
        self.assertIn("IPHONE  0/1", self.status())

    def test_cancel_racing_a_grant_leaves_one_outcome(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        for _ in range(10):
            token = a.token("GOW-1", "iphone", "--rev", SHA)
            b.run("request", "GOW-2", "iphone", "--rev", SHA)
            jobs = a.start("release", token), b.start("cancel", "GOW-2", "iphone")
            released, cancelled = a.result(jobs[0]), b.result(jobs[1])
            self.assertEqual(released[0], 0)
            held = self.rows("SELECT token FROM requests WHERE state = 'held'")
            self.assertEqual(len(held), cancelled[0])  # cancelled, or refused because it is already held
            if held:
                b.run("release", held[0][0])

    def test_tokens(self):
        self.open()
        a = self.terminal("t1")
        token = a.token("GOW-1")
        self.assertEqual(a.run("release", "dq-wrong")[0], 1)
        self.assertHeld(1)
        self.assertEqual(a.run("release", token)[0], 0)
        newer = a.token("GOW-1")
        self.assertNotEqual(newer, token)
        self.assertIn("Already released", a.run("release", token)[1])
        self.assertEqual(a.run("installed", token, "--rev", SHA)[0], 1)
        public = self.status() + self.boss.run("log")[1]
        self.assertHeld(2)
        for secret in (token, newer, "dq-"):
            self.assertNotIn(secret, public.replace(self.dir, ""))
        self.assertEqual(self.rows("SELECT token FROM requests WHERE id = 1"), [(None,)])
        self.assertEqual(os.stat(self.dir + "/queue.sqlite3").st_mode & 0o077, 0)

    def test_borrowed_address_is_refused(self):
        self.open()
        a = self.terminal("t1")
        self.assertEqual(self.boss.run("request", "GOW-1", "sim", HC_TERMINAL_ID="t1")[0], 1)
        self.assertEqual(self.boss.run("request", "GOW-1", "sim", HC_TERMINAL_ID="")[0], 1)
        self.herdr(down=True)
        self.assertEqual(a.run("request", "GOW-1", "sim")[0], 3)
        self.assertEqual(self.rows("SELECT COUNT(*) FROM requests"), [(0,)])

    def test_codex_terminals_use_a_private_pass_file(self):
        """Codex commands run from one shared process, outside every terminal, with an old address inherited."""
        self.open("iphone")
        first, second = self.terminal("t6", born=1), self.terminal("t27", born=2)
        env = dict(os.environ, ICHIDO_QUEUE_DIR=self.dir, HC_TERMINAL_ID="t5")

        def codex(*argv, **more):
            out = subprocess.run([TOOL, *argv], env=dict(env, **more), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            return out.returncode, out.stdout

        ask = ("request", "GOW-1", "iphone", "--rev", SHA)
        for address in ("t5", "t6"):  # gone, or real but not proven
            code, out = codex(*ask, HC_TERMINAL_ID=address)
            self.assertEqual(code, 1)
            self.assertIn("ask the coordinator for a pass", out)
        self.assertEqual(codex("pass", "t5")[0], 1)  # only for a live terminal
        passes = [codex("pass", t)[1].strip() for t in ("t6", "t27")]
        secrets = []
        for path in passes:
            with open(path) as file:
                secrets.append(file.read())
            self.assertNotIn(secrets[-1], path)
            self.assertEqual(os.stat(path).st_mode & 0o077, 0)
        code, out = codex(*ask, "--pass-file", passes[0])
        self.assertEqual(code, 0, out)  # granted without anyone approving it
        token = re.search(r"token (\S+)", out).group(1)
        self.assertIn(token, codex(*ask, "--pass-file", passes[0])[1])  # same request again
        self.assertEqual(codex("request", "GOW-2", "iphone", "--rev", SHA, "--pass-file", passes[1])[0], 75)
        view = self.view("iphone")
        self.assertEqual([view["holders"][0]["terminal"], view["queue"][0]["terminal"]], ["t6", "t27"])
        self.assertEqual(codex("cancel", "GOW-2", "iphone", "--pass-file", passes[0])[1].strip(), "Nothing waiting to cancel.")
        self.assertEqual(codex("release", token)[0], 0)
        self.assertIn("HELD #2", codex("request", "GOW-2", "iphone", "--rev", SHA, "--wait", "--pass-file", passes[1])[1])
        self.assertEqual(codex(*ask, "--pass-file", self.dir + "/nothing")[0], 1)
        renewed = codex("pass", "t6")[1].strip()
        self.assertEqual([codex(*ask, "--pass-file", p)[0] for p in (passes[0], renewed)], [1, 75])
        old = self.dir + "/old"
        with open(old, "w") as file:
            file.write(secrets[0])  # replaced by the new one
        os.chmod(old, 0o600)
        self.assertEqual(codex(*ask, "--pass-file", old)[0], 1)
        os.chmod(passes[1], 0o644)
        self.assertIn("Other people can read", codex("request", "GOW-2", "iphone", "--rev", SHA, "--pass-file", passes[1])[1])
        first.die()
        self.terminal("t6", born=3)  # reused address
        self.assertEqual(codex(*ask, "--pass-file", renewed)[0], 1)
        public = self.status() + self.boss.run("status", "--json")[1] + self.boss.run("log")[1]
        for secret in secrets + passes + [renewed, token]:
            self.assertNotIn(secret, public)

    def test_rollout_records_existing_owners_before_granting(self):
        a, b = self.terminal("t1"), self.terminal("t2")
        self.assertIn("not open yet", b.run("request", "GOW-2", "iphone", "--rev", SHA)[1])  # new queue grants nothing
        code, out = self.boss.run("adopt", "GOW-1", "iphone", "--terminal", "t1", "--rev", SHA)
        self.assertEqual(code, 0, out)
        self.assertNotIn("dq-", out)
        self.assertEqual(self.boss.run("adopt", "GOW-9", "iphone", "--terminal", "t9", "--rev", SHA)[0], 1)
        second = self.boss.run("adopt", "GOW-2", "iphone", "--terminal", "t2", "--rev", SHA)
        self.assertEqual(second[0], 1)
        self.assertIn("No room", second[1])
        self.assertEqual(self.boss.run("adopt", "GOW-1", "path:" + self.dir + "/out", "--terminal", "t1")[0], 0)
        self.assertEqual(self.boss.run("adopt", "GOW-2", "path:" + self.dir + "/OUT/inner", "--terminal", "t2")[0], 1)
        self.assertEqual(self.boss.run("adopt", "GOW-2", "cloud", "--terminal", "t2")[0], 1)  # capacity never set
        self.assertEqual(self.boss.run("open", "cloud")[0], 1)
        for ticket, code in (("GOW-1", 0), ("GOW-2", 0), ("GOW-3", 1)):
            self.assertEqual(self.boss.run("adopt", ticket, "sim", "--terminal", "t1")[0], code)
        self.boss.run("capacity", "sim", "1")
        self.assertEqual(self.boss.run("open", "sim")[0], 1)  # two holders, room for one
        self.boss.run("capacity", "sim", "2")
        self.open("sim", "path", "iphone")
        self.assertEqual(self.boss.run("adopt", "GOW-3", "iphone", "--terminal", "t2", "--rev", SHA)[0], 1)
        self.assertEqual(self.view("iphone")["holders"][0]["ticket"], "GOW-1")
        a.run("release", a.token("GOW-1", "iphone", "--rev", SHA))
        self.assertEqual(self.view("iphone")["holders"][0]["ticket"], "GOW-2")

    def human(self, switch=None):
        """Switch as someone who just looked, or only look."""
        view = json.loads(self.boss.run("status", "--json")[1])["human_use"]
        if switch:
            code, out = self.boss.run("human", switch, "--expect", str(view["changes"]), "--json")
            self.assertEqual(code, 0, out)
            view = json.loads(out)
        return view["state"], (view["waiting_for"] or {}).get("ticket")

    def switch(self, switch, expect):
        code, out = self.boss.run("human", switch, "--expect", str(expect), "--json")
        view = json.JSONDecoder().raw_decode(out[out.index("{"):])[0]
        return code, view["state"], view["changes"], view["changed"]

    def older_copy(self):
        """The script as first rolled out, which knows nothing about human use."""
        found = subprocess.run(["git", "-C", ROOT, "show", OLDER + ":scripts/device-queue"], stdout=subprocess.PIPE)
        if found.returncode:
            self.skipTest("commit %s is not in this checkout" % OLDER)
        path = self.dir + "/herdr/older-device-queue"
        with open(path, "wb") as file:
            file.write(found.stdout)
        os.chmod(path, 0o700)
        return path

    def test_person_gets_the_phone_after_the_holder_releases(self):
        self.open("sim", "iphone")
        a, b, c = (self.terminal("t%d" % n) for n in (1, 2, 3))
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        waits = [b.start("request", "GOW-2", "iphone", "--rev", SHA, "--wait")]
        self.until("#2 ")
        waits.append(c.start("request", "GOW-3", "iphone", "--rev", SHA, "--wait"))
        self.until("#3 ")
        self.assertEqual(self.human(), ("off", None))
        self.assertEqual(a.run("check", token)[0], 0)
        self.assertEqual(self.human("on"), ("finishing", "GOW-1"))
        first = self.rows("SELECT * FROM human_use")
        self.assertEqual(self.human("on"), ("finishing", "GOW-1"))  # a second tap
        self.assertEqual(self.rows("SELECT * FROM human_use"), first)
        self.assertHeld(1)  # nothing is forced
        self.assertEqual(self.view("iphone")["holders"][0]["flags"], ["handback_requested"])
        self.assertFalse(self.view("iphone")["holders"][0]["stuck"])
        self.assertEqual(a.run("check", token)[0], 5)
        self.assertIn("A person asked", a.run("request", "GOW-1", "iphone", "--rev", SHA)[1])
        self.assertEqual(a.run("installed", token, "--rev", SHA)[0], 0)  # finishing may still be recorded
        sim = b.token("GOW-2")  # other resources go on
        self.assertEqual(b.run("check", sim)[0], 0)
        self.assertEqual(a.run("release", token)[0], 0)
        self.assertEqual(self.human(), ("ready", None))
        self.assertIn("a person has it", self.status())
        self.assertEqual([a.run("check", token)[0], a.run("check", "dq-wrong")[0]], [4, 1])
        self.assertEqual([t.run("check", "GOW-2", "iphone")[0] for t in (a, b)], [4, 4])  # not theirs, and still queued
        self.assertEqual(a.run("request", "GOW-4", "iphone", "--rev", SHA)[0], 75)
        self.assertEqual([q["ticket"] for q in self.view("iphone")["queue"]], ["GOW-2", "GOW-3", "GOW-4"])
        self.assertEqual(self.human("off"), ("off", None))
        self.assertIn("HELD #2", b.result(waits[0], 5)[1])
        self.assertEqual(self.human("off"), ("off", None))
        self.assertHeld(2, 4)
        code, out = b.run("check", "GOW-2", "iphone")
        self.assertEqual((code, out), (0, "GO #2 GOW-2 iphone %s\nhuman use change 2\n" % SHA))
        self.assertEqual(self.view("iphone")["holders"][0]["ticket"], "GOW-2")
        self.assertNotIn(waits[1], c.answers)

    def test_older_copies_cannot_grant_the_phone_to_anyone(self):
        older = self.older_copy()
        for kind in ("sim", "iphone"):
            self.assertEqual(self.boss.run("open", kind, tool=older)[0], 0)
        a, b, c = (self.terminal("t%d" % n) for n in (1, 2, 3))
        ask = ("iphone", "--rev", SHA)
        token = re.search(r"token (\S+)", a.run("request", "GOW-1", *ask, tool=older)[1]).group(1)
        wait = b.start("request", "GOW-2", *ask, "--wait", tool=older)  # already waiting when the queue is upgraded
        self.until("#2 ")
        kept = "SELECT id, ticket, address, state, asked, granted, token, token_hash FROM requests ORDER BY id"
        before = self.rows(kept)
        self.assertEqual(self.human(), ("off", None))
        self.assertEqual(self.rows("SELECT name FROM sqlite_master WHERE name LIKE 'human%'"), [])  # reading upgrades nothing
        self.assertEqual(self.human("on"), ("finishing", "GOW-1"))
        self.assertEqual(self.rows(kept), before)
        self.assertEqual(self.rows("PRAGMA user_version"), [(1,)])
        self.assertEqual(a.run("release", token, tool=older)[0], 0)
        self.assertEqual(self.human(), ("ready", None))
        for command in (("open", "iphone"), ("pause", "iphone"), ("open", "iphone")):
            self.assertEqual(self.boss.run(*command, tool=older)[0], 0)
        self.assertEqual(c.run("request", "GOW-3", *ask, tool=older)[0], 75)
        self.assertEqual(b.run("request", "GOW-2", *ask, tool=older)[0], 75)
        self.assertHeld()
        sim = c.run("request", "GOW-3", "sim", tool=older)  # an old copy's other work is not disturbed
        self.assertEqual(sim[0], 0, sim[1])
        self.assertEqual(c.run("release", re.search(r"token (\S+)", sim[1]).group(1), tool=older)[0], 0)
        self.assertEqual(self.boss.run("status", "--json", tool=older)[0], 0)
        before = self.rows("SELECT * FROM requests ORDER BY id")
        self.boss.run("pause", "iphone", tool=older)  # adopt needs that
        for ticket, terminal in (("GOW-9", "t1"), ("GOW-2", "t2")):  # someone new, and someone waiting
            code, out = self.boss.run("adopt", ticket, "iphone", "--terminal", terminal, "--rev", SHA, tool=older)
            self.assertEqual(code, 3, out)
            self.assertNotIn("ADOPTED", out)
        self.assertEqual(self.rows("SELECT * FROM requests ORDER BY id"), before)
        self.assertEqual(self.boss.run("open", "iphone", tool=older)[0], 0)
        self.assertNotIn(wait, b.answers)
        self.human("off")
        self.assertIn("HELD #2", b.result(wait, 5)[1])
        self.assertHeld(2)
        token = b.token("GOW-2", *ask)
        self.assertEqual(b.run("release", token, tool=older)[0], 0)  # rollback: the old copy grants normally again
        self.assertHeld(3)
        self.boss.run("pause", "iphone", tool=older)
        c.run("release", c.token("GOW-3", *ask), tool=older)
        self.assertIn("ADOPTED", self.boss.run("adopt", "GOW-9", "iphone", "--terminal", "t1", "--rev", SHA, tool=older)[1])

    def test_old_views_cannot_undo_a_newer_request(self):
        self.open("iphone")
        a = self.terminal("t1")
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        self.assertEqual(self.switch("off", 0), (0, "off", 0, False))  # nothing to do, and nothing is stored
        self.assertEqual(self.rows("SELECT name FROM sqlite_master WHERE name LIKE 'human%'"), [])
        self.assertEqual(self.switch("on", 0), (0, "finishing", 1, True))  # hold A
        self.assertEqual(self.switch("on", 0), (6, "finishing", 1, False))  # its retry: look again, nothing changed
        self.assertEqual(self.switch("on", 1), (0, "finishing", 1, False))  # a second tab that already sees it
        self.assertEqual(self.switch("off", 1), (0, "off", 2, True))
        self.assertEqual(self.switch("off", 1), (6, "off", 2, False))
        self.assertEqual(self.switch("on", 0), (6, "off", 2, False))  # a late "on" from A doesn't bring it back
        self.assertEqual(self.switch("on", 2), (0, "finishing", 3, True))  # hold B
        for expect in (0, 1):
            self.assertEqual(self.switch("off", expect), (6, "finishing", 3, False))  # A's old tab can't return B
        self.assertEqual(self.switch("on", 0), (6, "finishing", 3, False))
        self.assertEqual(self.switch("off", 9), (6, "finishing", 3, False))
        self.assertEqual(self.boss.run("human", "off")[0], 2)  # the number is required
        self.assertEqual(self.switch("off", 3), (0, "off", 4, True))
        self.assertIn("change 4", self.status())  # a quick on and off still shows
        self.assertIn("human use change 4", a.run("check", token)[1])
        view = json.loads(self.boss.run("status", "--json")[1])["human_use"]
        self.assertEqual((view["state"], view["requested_at"], view["changes"]), ("off", None, 4))
        self.assertRegex(view["changed_at"], "Z$")

    def test_many_taps_at_once_are_one_change(self):
        self.open("iphone")
        for expect, switch in enumerate(("on", "off", "on")):
            jobs = [self.boss.start("human", switch, "--expect", str(expect), "--json") for _ in range(6)]
            results = [self.boss.result(job) for job in jobs]
            self.assertEqual(sorted(code for code, _ in results), [0] + [6] * 5)
            self.assertEqual(sum('"changed": true' in out for _, out in results), 1)
        self.assertEqual(self.rows("SELECT wanted, changes FROM human_use"), [(1, 3)])

    def test_person_racing_releases_and_grants(self):
        older = self.older_copy()
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        for n in range(8):
            token = a.token("GOW-1", "iphone", "--rev", SHA)
            b.run("request", "GOW-2", "iphone", "--rev", SHA)
            jobs = [(a, a.start("release", token, tool=(TOOL, older)[n % 2])), (self.boss, self.boss.start("human", "on", "--expect", str(2 * n))),
                    (b, b.start("request", "GOW-2", "iphone", "--rev", SHA, tool=(older, TOOL)[n % 2]))]
            for terminal, job in jobs:
                self.assertIn(terminal.result(job)[0], (0, 75))
            state, ticket = self.human()
            held = self.rows("SELECT ticket FROM requests WHERE state = 'held'")
            self.assertEqual((state, held), ("finishing", [("GOW-2",)]) if ticket else ("ready", []))
            self.human("off")
            b.run("release", b.token("GOW-2", "iphone", "--rev", SHA))

    def test_person_and_pause_are_independent(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        a.token("GOW-1", "iphone", "--rev", SHA)
        b.run("request", "GOW-2", "iphone", "--rev", SHA)
        self.boss.run("pause", "iphone", "cable")
        self.human("on")
        a.die()
        a.record("finished")
        self.assertEqual(self.human(), ("finishing", "GOW-1"))  # its work may still be running
        self.assertEqual(self.boss.run("revoke", "1", "--reason", "stuck")[0], 1)
        self.assertEqual(self.boss.run("revoke", "1", "--reason", "checked", "--stopped")[0], 0)
        self.assertEqual(self.human(), ("ready", None))
        self.assertEqual(self.boss.run("adopt", "GOW-3", "iphone", "--terminal", "t2", "--rev", SHA)[0], 1)
        self.human("off")
        self.assertHeld()  # still paused
        self.assertIn("PAUSED: cable", self.status())
        self.human("on")
        self.open("iphone")
        self.assertHeld()  # opening doesn't end human use
        self.human("off")
        self.assertHeld(2)

    def test_killed_human_commands_leave_one_answer(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        for n in range(10):
            seen = json.loads(self.boss.run("status", "--json")[1])["human_use"]["changes"]
            self.boss.start("human", "on" if n % 2 else "off", "--expect", str(seen))
            time.sleep(0.02 * (n % 7))
            subprocess.run(["pkill", "-KILL", "-P", str(self.boss.process.pid)])
        self.human("on")
        self.assertEqual(self.rows("PRAGMA integrity_check"), [("ok",)])
        self.assertEqual(a.run("request", "GOW-1", "iphone", "--rev", SHA)[0], 75)
        db = sqlite3.connect(self.dir + "/queue.sqlite3")  # killed after storing "off", before granting
        db.execute("UPDATE human_use SET wanted = 0")
        db.commit()
        db.close()
        b.run("request", "GOW-2", "iphone", "--rev", SHA)
        self.assertHeld(1)

    def test_check_only_reads(self):
        self.assertEqual(self.boss.run("check", "dq-none")[0], 1)
        self.assertFalse(os.path.exists(self.dir + "/queue.sqlite3"))
        self.open("iphone")
        token = self.terminal("t1").token("GOW-1", "iphone", "--rev", SHA)
        self.human("on")
        with open(self.dir + "/queue.sqlite3", "rb") as file:
            before = file.read()
        os.chmod(self.dir, 0o500)
        try:
            self.assertEqual(self.boss.run("check", token)[0], 5)
            self.assertEqual(self.terminals[-1].run("check", "GOW-1", "iphone")[0], 5)
        finally:
            os.chmod(self.dir, 0o700)
        with open(self.dir + "/queue.sqlite3", "rb") as file:
            self.assertEqual(file.read(), before)

    def test_pause_and_revoke(self):
        self.open()
        a, b = self.terminal("t1"), self.terminal("t2")
        token = a.token("GOW-1")
        self.boss.run("pause", "sim", "Mac is busy")
        self.assertIn("PAUSED: Mac is busy", self.status())
        self.assertIn("QUEUED", b.run("request", "GOW-2", "sim")[1])
        self.assertEqual(self.boss.run("revoke", "1", "--reason", "stuck")[0], 1)  # still live
        self.assertEqual(self.boss.run("revoke", "1", "--reason", "stuck", "--stopped")[0], 0)
        self.assertEqual(a.run("release", token)[0], 4)
        self.open()
        self.assertHeld(2)

    def test_status_and_log_show_ages_without_evicting(self):
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        b.run("request", "GOW-2", "iphone", "--rev", SHA)
        db = sqlite3.connect(self.dir + "/queue.sqlite3")
        db.execute("UPDATE requests SET asked = asked - 7500, granted = granted - 7200")
        db.commit()
        db.close()
        a.record("live", status={"state": "idle"}, status_ms=(time.time() - 600) * 1000)
        out = self.status()
        self.assertRegex(out, r"iphone-1 +#1 +GOW-1 +t1 +running 2h00m, waited 5m .*\[OLD")
        self.assertIn("agent idle 10m", out)
        self.assertRegex(out, r"queue 1 +#2 +GOW-2 +t2 +waiting 2h05m .*\[OLD\]")
        holder, queued = self.view("iphone")["holders"][0], self.view("iphone")["queue"][0]
        self.assertEqual((holder["wait_seconds"] // 60, holder["run_seconds"] // 60, holder["old"]), (5, 120, True))
        self.assertEqual((queued["wait_seconds"] // 60, queued["run_seconds"], queued["old"]), (125, None, True))
        a.run("release", token)
        self.assertRegex(self.boss.run("log")[1], r"GOW-1 +t1 +iphone +5m +2h00m +released")

    def test_snapshot_contract(self):
        self.open("sim", "iphone", "path")
        a, b = self.terminal("t1"), self.terminal("t2")
        tokens = [a.token("GOW-1"), a.token("GOW-2"), a.token("GOW-1", "iphone", "--rev", SHA)]
        a.run("installed", tokens[2], "--rev", SHA)
        b.run("request", "GOW-3", "sim")
        a.record("live", argv=["claude", "PRIVATE"], title="PRIVATE", status={"state": "working", "msg": "PRIVATE"})
        out = self.boss.run("status", "--json")[1]
        for private in tokens + ["dq-", "PRIVATE", "token\"", "hash", "pid"]:
            self.assertNotIn(private, out)
        view = json.loads(out)
        self.assertEqual(list(view), ["schema_version", "generated_at", "queue", "message", "thresholds", "resources", "phone", "human_use"])
        self.assertEqual((view["schema_version"], view["queue"]), (1, "ready"))
        self.assertEqual([r["kind"] for r in view["resources"]], ["sim", "iphone", "cloud", "path"])
        self.assertEqual([r["capacity"] for r in view["resources"]], [2, 1, None, 1])
        self.assertEqual((view["phone"]["revision"], view["phone"]["ticket"]), (SHA, "GOW-1"))
        sim = view["resources"][0]
        self.assertEqual([h["slot"] for h in sim["holders"]], ["sim-1", "sim-2"])
        self.assertEqual([(q["ticket"], q["terminal"], q["place"], q["slot"]) for q in sim["queue"]], [("GOW-3", "t2", 1, None)])
        self.assertEqual(set(sim["holders"][0]), {
            "id", "slot", "ticket", "terminal", "state", "place", "revision", "path", "asked_at", "granted_at", "wait_seconds",
            "run_seconds", "old", "stuck", "flags", "owner", "activity", "activity_seconds", "adopted"})
        a.run("release", tokens[0])
        self.assertEqual([(h["slot"], h["ticket"]) for h in self.view("sim")["holders"]], [("sim-1", "GOW-3"), ("sim-2", "GOW-2")])

    def test_reading_status_changes_nothing(self):
        def files():
            found = {}
            for name in sorted(os.listdir(self.dir)):
                if name != "herdr":
                    with open(os.path.join(self.dir, name), "rb") as file:
                        info = os.stat(os.path.join(self.dir, name))
                        found[name] = hashlib.sha256(file.read()).hexdigest(), info.st_mtime_ns, info.st_ino
            return found

        before = files()
        view = json.loads(self.boss.run("status", "--json")[1])
        self.assertEqual((view["queue"], [(r["kind"], r["in_use"], r["open"]) for r in view["resources"]]),
                         ("not_created", [(kind, 0, False) for kind in ("sim", "iphone", "cloud", "path")]))
        self.assertEqual(files(), before)  # no state appears
        self.open("iphone")
        a, b = self.terminal("t1"), self.terminal("t2")
        token = a.token("GOW-1", "iphone", "--rev", SHA)
        b.run("request", "GOW-2", "iphone", "--rev", SHA)
        db = sqlite3.connect(self.dir + "/queue.sqlite3")  # a free slot with someone waiting: tempting to grant
        db.execute("UPDATE requests SET state = 'released', ended = 1 WHERE id = 1")
        db.commit()
        db.close()
        before = files()
        os.chmod(self.dir, 0o500)
        try:
            for _ in range(3):
                self.assertEqual([self.boss.run("status")[0], self.boss.run("status", "--json")[0]], [0, 0])
        finally:
            os.chmod(self.dir, 0o700)
        self.assertEqual(files(), before)
        self.assertHeld()
        self.assertEqual(self.human(), ("off", None))

    def test_killed_commands_leave_a_usable_queue(self):
        self.open()
        a = self.terminal("t1")
        for n in range(1, 25):
            a.start("request", "GOW-%d" % n, "sim")
            time.sleep(0.01 * (n % 9))
            subprocess.run(["pkill", "-KILL", "-P", str(a.process.pid)])
        self.status()
        self.assertEqual(self.rows("PRAGMA integrity_check"), [("ok",)])
        self.assertLessEqual(self.rows("SELECT COUNT(*) FROM requests WHERE state = 'held'")[0][0], 2)

    def test_unreadable_or_newer_state_is_left_alone(self):
        self.open()
        db = sqlite3.connect(self.dir + "/queue.sqlite3")
        db.execute("PRAGMA user_version = 99")
        db.close()
        self.assertEqual(self.boss.run("status")[0], 3)
        self.assertEqual(self.boss.run("log")[0], 3)
        view = json.loads(self.boss.run("status", "--json")[1])
        self.assertEqual((view["queue"], [r["in_use"] for r in view["resources"]]), ("unavailable", [None] * 4))
        with open(self.dir + "/queue.sqlite3", "wb") as file:
            file.write(b"not a database" * 100)
        self.assertEqual([self.boss.run("status")[0], self.boss.run("log")[0]], [3, 3])
        with open(self.dir + "/queue.sqlite3", "rb") as file:
            self.assertEqual(file.read(), b"not a database" * 100)


if __name__ == "__main__":
    unittest.main()
