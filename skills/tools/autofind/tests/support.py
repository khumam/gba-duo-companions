"""Shared helpers for the autofind tests: the harness binary and the fixture game."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent))
TOOLS = HERE.parents[1]  # skills/tools
HARNESS_SRC = TOOLS / "gba-harness.c"
BUILD_SH = TOOLS / "harness" / "build.sh"


def harness_binary() -> str:
    """$AUTOFIND_HARNESS if set, else a binary built from gba-harness.c (cached by source hash)."""
    env = os.environ.get("AUTOFIND_HARNESS")
    if env:
        return env
    tag = hashlib.sha1(HARNESS_SRC.read_bytes()).hexdigest()[:10]
    out = Path(tempfile.gettempdir()) / "autofind-harness" / f"gba-harness-{tag}"
    if out.exists():
        return str(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    res = subprocess.run(["bash", str(BUILD_SH), str(out)], capture_output=True, text=True)
    if res.returncode != 0:
        raise unittest.SkipTest("cannot build gba-harness: " + (res.stderr or res.stdout)[-300:])
    return str(out)
