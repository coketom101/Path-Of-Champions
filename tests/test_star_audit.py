"""Every champion's stars stay unique (tools/star_audit.py) and match tools/star_uniqueness_pass.py."""
import os
import subprocess
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def _run(*args):
    return subprocess.run([sys.executable, *args], cwd=ROOT, capture_output=True, text=True)


def test_star_audit_has_no_errors():
    r = _run("tools/star_audit.py")
    assert r.returncode == 0, r.stdout + r.stderr


def test_star_uniqueness_pass_is_applied():
    r = _run("tools/star_uniqueness_pass.py", "--check")
    assert r.returncode == 0, r.stdout + r.stderr
