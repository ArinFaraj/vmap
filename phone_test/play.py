#!/usr/bin/env python3
"""Plays the tour of the phone test from start to finish with nobody there, and
fetches its result and pictures.

    phone_test/play.py linux [--tour full]
    phone_test/play.py android [--apk app.apk] [--tour full]

`linux` builds the checkout it stands in as a Linux app and draws on a screen of
its own (Xvfb) with the software GPU. `android` plays on the one phone or
emulator that adb sees, or on that of ANDROID_SERIAL, and never starts one.
Without --apk it is built here, with build.sh and the key of --key. A phone has
to be unlocked and to allow installs over USB.

The result is OUT/result.txt, beside it are the pictures and the log.
Ends with 0 when the tour came to its end and the map told of no fault but
downloads that broke off.
"""

import argparse
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
APP = "dev.vmap.phone_test"


def run(*command, limit=120, **more):
    return subprocess.run(
        [str(c) for c in command],
        timeout=limit,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
        **more,
    )


class Linux:
    """The app as a window of the size of a phone's."""

    def __init__(self, args, out):
        self.args, self.out = args, out
        self.app = self.screen = None
        self.files = out / "files"

    def prepare(self):
        work = Path(self.args.work or tempfile.gettempdir()) / "vmap_phone_test_linux"
        shutil.rmtree(work, ignore_errors=True)
        work.mkdir(parents=True)
        for name in ("lib", "assets"):
            shutil.copytree(HERE / name, work / name)
        spec = (HERE / "pubspec.yaml").read_text()
        spec = spec.replace("path: ../vmap_scene", f"path: {HERE.parent}/vmap_scene")
        spec = spec.replace("path: ..\n", f"path: {HERE.parent}\n")
        (work / "pubspec.yaml").write_text(spec)
        steps = [
            ["flutter", "create", "--platforms=linux", "--project-name=phone_test", "."],
            ["flutter", "build", "linux", "--release", f"--dart-define=COMMIT={commit()}"],
        ]
        if self.args.long:
            steps[1].append(f"--dart-define=LONG={self.args.long}")
        for name in ("build", "vmap_scene/build"):
            shutil.rmtree(HERE.parent / name / "shaderbundles", ignore_errors=True)
        for step in steps:
            done = run(*step, limit=1200, cwd=work)
            if done.returncode:
                sys.exit(f"{' '.join(step)} failed:\n{done.stdout}{done.stderr}")
            window = work / "linux/runner/my_application.cc"
            code = window.read_text()
            sized = re.sub(r"(gtk_window_set_default_size\(window), \d+, \d+", r"\1, 420, 900", code)
            if sized == code and "420, 900" not in code:
                sys.exit("The window's size is no longer where it was")
            made = "g_autoptr(FlDartProject) project = fl_dart_project_new();\n"
            gpu = "  fl_dart_project_set_enable_flutter_gpu(project, TRUE);\n"
            if gpu not in sized:
                if made not in sized:
                    sys.exit("Flutter GPU can't be switched on where it was")
                sized = sized.replace(made, made + gpu)
            window.write_text(sized)
        self.binary = next((work / "build/linux").glob("*/release/bundle/phone_test"))
        shutil.rmtree(self.files, ignore_errors=True)
        self.files.mkdir(parents=True)

    def start(self, tour):
        env = {**os.environ, "TOUR": tour, "PHONE_TEST_FOLDER": str(self.files)}
        if self.screen is None and not self.args.display:
            read, write = os.pipe()
            self.screen = subprocess.Popen(
                ["Xvfb", "-displayfd", str(write), "-screen", "0", "420x900x24"],
                pass_fds=[write],
                stderr=subprocess.DEVNULL,
            )
            os.close(write)
            self.display = ":" + os.fdopen(read).readline().strip()
        env["DISPLAY"] = self.args.display or self.display
        self.log = open(self.out / "log.txt", "a")
        self.app = subprocess.Popen(
            [self.binary, "--enable-impeller"],
            env=env,
            stdout=self.log,
            stderr=subprocess.STDOUT,
        )

    def alive(self):
        return self.app.poll() is None

    def now(self):
        try:
            return (self.files / "auto/now.txt").read_text().strip()
        except OSError:
            return ""

    def leave(self):
        """A window can't be left as an app on a phone can."""

    def network(self, on):
        """Taking it away would take it from the whole machine."""

    def keep(self):
        """What is written is on this computer already."""

    def fetch(self):
        if (self.files / "auto").is_dir():
            shutil.copytree(self.files / "auto", self.out, dirs_exist_ok=True)
        if (self.files / "run.json").exists():
            shutil.copy(self.files / "run.json", self.out)

    def close(self):
        for process in (self.app, self.screen):
            if process and process.poll() is None:
                process.terminate()
                try:
                    process.wait(10)
                except subprocess.TimeoutExpired:
                    process.kill()


class Android:
    """The app on a phone over USB or on an emulator that runs already."""

    folder = f"/sdcard/Android/data/{APP}/files"

    def __init__(self, args, out):
        self.args, self.out = args, out
        self.flight = False

    def adb(self, *command, limit=60):
        try:
            return run("adb", *command, limit=limit)
        except subprocess.TimeoutExpired:
            return subprocess.CompletedProcess(command, 1, "", "adb does not answer")

    def shell(self, command, limit=60):
        return self.adb("shell", command, limit=limit).stdout.strip()

    def prepare(self):
        listed = run("adb", "devices").stdout.splitlines()[1:]
        states = dict(line.split("\t")[:2] for line in listed if "\t" in line)
        chosen = os.environ.get("ANDROID_SERIAL")
        ready = [name for name, state in states.items() if state == "device"]
        if chosen and chosen not in ready or not chosen and len(ready) != 1:
            sys.exit(
                f"One phone is needed, adb sees: {states or 'none'}. Allow USB debugging "
                "on its screen, or name one of several in ANDROID_SERIAL."
            )
        apk = self.args.apk
        if not apk:
            abi = self.shell("getprop ro.product.cpu.abi")
            env = {
                **os.environ,
                "ABI": {"arm64-v8a": "android-arm64", "x86_64": "android-x64"}[abi],
            }
            if self.args.long:
                env["LONG"] = str(self.args.long)
            done = subprocess.run(
                ["bash", HERE / "build.sh", self.out / "apk", *([self.args.key] if self.args.key else [])],
                env=env,
            )
            if done.returncode:
                sys.exit("The app was not built")
            apk = max((self.out / "apk").glob("*.apk"), key=lambda f: f.stat().st_mtime)
        done = self.adb("install", "-r", apk, limit=300)
        said = done.stdout + done.stderr
        if "UPDATE_INCOMPATIBLE" in said or "VERSION_DOWNGRADE" in said:
            print("Another build of the app is there. It goes, with its last run.")
            self.adb("uninstall", APP)
            done = self.adb("install", apk, limit=300)
            said = done.stdout + done.stderr
        if done.returncode:
            sys.exit(f"The app can't be installed: {said.strip()}")

    def start(self, tour):
        self.shell("input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard")
        self.shell(f"am force-stop {APP}")
        if tour != "resume":
            self.shell(f"rm -rf {self.folder}/auto")
            self.adb("logcat", "-c")
        said = self.shell(f"am start -W -n {APP}/.MainActivity --es tour {tour}")
        if "Error" in said:
            sys.exit(f"The app can't be started: {said}")
        time.sleep(3)
        if "mDreamingLockscreen=true" in self.shell("dumpsys window"):
            sys.exit("The phone is locked. Unlock it and start again.")

    def alive(self):
        for _ in range(4):
            done = self.adb("shell", f"pidof {APP} || echo none")
            if done.returncode == 0:
                return done.stdout.strip() != "none"
            time.sleep(5)
        sys.exit("The phone does not answer any more")

    def now(self):
        return self.shell(f"cat {self.folder}/auto/now.txt 2>/dev/null")

    def leave(self):
        for _ in range(5):
            self.shell("input keyevent KEYCODE_HOME")
            time.sleep(5)
            top = self.shell("dumpsys activity activities | grep -i resumedActivity")
            if APP not in top:
                break
        time.sleep(15)
        self.shell(f"am start -W -n {APP}/.MainActivity")

    def network(self, on):
        if self.args.flight:
            self.flight = not on
            self.shell(f"cmd connectivity airplane-mode {'disable' if on else 'enable'}")

    def keep(self):
        """Fetches the result so far, for when the phone is lost on the way."""
        text = self.shell(f"cat {self.folder}/auto/result.txt 2>/dev/null")
        if text:
            (self.out / "result.txt").write_text(text + "\n", encoding="utf-8")

    def fetch(self):
        done = self.adb("pull", f"{self.folder}/auto/.", self.out, limit=300)
        if done.returncode:
            print(f"Its files can't be fetched: {done.stderr.strip()}")
        (self.out / "log.txt").write_text(
            self.adb("logcat", "-d").stdout, encoding="utf-8"
        )

    def close(self):
        if self.flight:
            self.network(True)
        self.shell(f"am force-stop {APP}")


def commit():
    return run("git", "-C", HERE, "rev-parse", "--short", "HEAD").stdout.strip()


def play(device, args):
    """Whether the tour came to its end."""
    device.start(args.tour)
    seen, ends, since = "", 0, time.monotonic()
    while True:
        time.sleep(1)
        now = device.now()
        if now != seen:
            if seen == "no network":
                device.network(True)
            print(f"{time.strftime('%H:%M:%S')} {now}", flush=True)
            seen, since = now, time.monotonic()
            device.keep()
            if now == "leave":
                device.leave()
            elif now == "no network":
                device.network(False)
        if now == "done":
            return True
        if not device.alive():
            ends += 1
            print("The app ended", flush=True)
            if ends > 5:
                return False
            device.start("resume")
            seen, since = "", time.monotonic()
        if time.monotonic() - since > args.patience:
            print(f"Nothing new for {args.patience} s")
            return False


def main():
    ask = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ask.add_argument("where", choices=["linux", "android"])
    ask.add_argument("--tour", default="short", help="short, full, or steps of the full one such as 7,14")
    ask.add_argument("--out", help="folder for the result")
    ask.add_argument("--apk", help="android: this app, not one built here")
    ask.add_argument("--key", help="android: key to sign the app with")
    ask.add_argument("--long", type=int, help="seconds for each part of the long run, 60 if not said; not with --apk")
    ask.add_argument("--flight", action="store_true", help="android: switch flight mode on for the step without a network, then off")
    ask.add_argument("--display", help="linux: draw on this X display")
    ask.add_argument("--work", help="linux: folder to build in")
    ask.add_argument("--patience", type=int, default=900, help="seconds a step may take")
    args = ask.parse_args()
    if not re.fullmatch(r"short|full|\d+(,\d+)*", args.tour):
        ask.error("--tour is short, full or numbers of steps")
    if args.apk and args.long:
        ask.error("--long is built into the app")
    named = f"{args.where}-{args.tour}-{commit()}-{time.strftime('%m%d-%H%M%S')}"
    out = Path(args.out or Path(tempfile.gettempdir()) / "vmap_phone_test" / named).resolve()
    out.mkdir(parents=True, exist_ok=True)
    device = (Linux if args.where == "linux" else Android)(args, out)
    device.prepare()
    # So that nothing is left running, or the phone in flight mode.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit("Stopped"))
    try:
        ended = play(device, args)
    finally:
        device.fetch()
        device.close()
    result = out / "result.txt"
    if not result.exists():
        print(f"No result was left, see {out}")
        return 1
    text = result.read_text(encoding="utf-8", errors="replace")
    print(text)
    print(f"All of it is in {out}")
    faults = [
        line
        for line in text.splitlines()
        if re.search(r"VmapError\((?!tiles)|x Step \d+: (Flutter|Dart|Offline|Picture|App ended)", line)
    ]
    if not ended:
        print("The tour did not come to its end")
    if "GAVE UP" in text:
        faults.append("the canvas renderer drew a step")
    for fault in faults:
        print(f"FAULT: {fault}")
    return 0 if ended and not faults else 1


if __name__ == "__main__":
    sys.exit(main())
