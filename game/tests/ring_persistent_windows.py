"""Windows, Python 3: py tests/ring_persistent_windows.py caminho-do-godot-console.exe"""
import copy
import ctypes
from ctypes import wintypes
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

game = Path(__file__).resolve().parents[1]
root = Path(tempfile.mkdtemp(prefix="minimundos-69-"))
env = dict(os.environ, APPDATA=str(root), RING_TEST_ROOT=root.as_posix())
godot = [str(Path(sys.argv[1]).resolve()), "--headless", "--fixed-fps", "60", "--path", str(game)]


def run(*args, script="ring_persistent", background=False):
    command = [*godot, "--script", f"res://tests/{script}.gd", "--", *args]
    if background:
        return subprocess.Popen(command, env=env)
    result = subprocess.run(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    output = result.stdout.decode("utf-8", errors="replace")
    print(output, flush=True)
    assert result.returncode == 0 and "PASS" in output and "SCRIPT ERROR" not in output and "ERROR:" not in output


subprocess.run([*godot, "--import"], env=env, check=True, timeout=180)
run("writer")
main, = root.rglob("environmental_memory.json")
assert main.parent.name == "minilife_ring_persistent_v1"
os.utime(main, (1000000000, 1000000000))
run("reader")
good = main.read_bytes()
generation = json.loads(good)["environmental_memory"]["generation"]
holder = run("holder", background=True)
try:
    for _ in range(200):
        if (root / "ready").exists():
            break
        assert holder.poll() is None
        time.sleep(0.05)
    assert (root / "ready").exists()
    run("probe", "principal", "no", str(generation))
    assert main.read_bytes() == good
finally:
    (root / "release").touch()
    assert holder.wait(timeout=20) == 0

pending = main.with_suffix(".json.pending")
backup = main.with_suffix(".json.bak")
for suffix in (pending, backup):
    backup.unlink(missing_ok=True)
    main.write_bytes(b"bad")
    suffix.write_bytes(good)
    run("probe", "recuperado", "yes", str(generation))
    assert any(p.read_bytes() == b"bad" for p in main.parent.glob("*.rejected*"))
    assert json.loads(main.read_bytes())["environmental_memory"]["generation"] == generation + 1

backup.unlink(missing_ok=True)
for invalid in (b"bad", b"x" * 65537, b'{"environmental_memory":{"version":2}}'):
    main.write_bytes(invalid)
    run("probe", "protegido", "no", "0")
    assert main.read_bytes() == invalid
# An interrupted promotion leaves no main, with both candidates intact.
main.unlink()
backup.write_bytes(good)
newer = json.loads(good)
newer["environmental_memory"]["generation"] += 1
pending.write_text(json.dumps(newer), encoding="utf-8")
run("probe", "recuperado .pending", "yes", str(generation + 1))
backup.unlink()
for key, value in (("weight", True), ("wait_s", 31), ("extra", 0)):
    malformed = copy.deepcopy(newer)
    malformed["environmental_memory"]["ring"]["pet"][key] = value
    raw = json.dumps(malformed).encode()
    main.write_bytes(raw)
    run("probe", "protegido", "no", "0")
    assert main.read_bytes() == raw
main.write_bytes(good)
# Exclusive Windows handle reproduces a sharing violation on a secondary copy.
backup.write_bytes(b"exclusive")
kernel = ctypes.WinDLL("kernel32", use_last_error=True)
create = kernel.CreateFileW
create.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, wintypes.LPVOID,
                   wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
create.restype = wintypes.HANDLE
handle = create(str(backup), 0x80000000, 0, None, 3, 0, None)
assert handle != ctypes.c_void_p(-1).value
try:
    run("probe", "protegido", "no", "0")
finally:
    assert kernel.CloseHandle(wintypes.HANDLE(handle))
assert main.read_bytes() == good and backup.read_bytes() == b"exclusive"
backup.unlink()
lock = main.parent / "environmental_writer.lock"
lock.mkdir()
run("probe", "principal", "no", str(generation))
assert lock.is_dir() and main.read_bytes() == good
run(script="memory_learning")
run(script="ring_learning_smoke")
run("--reopen", script="ring_learning_smoke")
print("Issue 69 PASS")
