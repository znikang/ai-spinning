#!/usr/bin/env python3
"""Run real ENet server/client processes; fail on engine errors, not only exit codes."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

engine = os.environ.get('GODOT_BIN', 'godot')
project = str(Path(__file__).resolve().parents[1])
script = sys.argv[1] if len(sys.argv) > 1 else 'tests/lan_test.gd'
command = [engine, '--headless', '--path', project, '--script', script]
with tempfile.TemporaryFile(mode='w+') as output:
    host = subprocess.Popen(command, stdout=output, stderr=subprocess.STDOUT)
    try:
        time.sleep(0.6)
        guest = subprocess.run(command + ['--', 'guest'], capture_output=True, text=True, timeout=20)
        host_code = host.wait(timeout=20)
        output.seek(0)
        host_text = output.read()
        print(host_text, guest.stdout, guest.stderr)
        passed = host_code == 0 and guest.returncode == 0 and 'LAN host:' in host_text and 'LAN guest:' in guest.stdout
        passed = passed and 'ERROR:' not in host_text + guest.stdout + guest.stderr
        sys.exit(0 if passed else 1)
    finally:
        if host.poll() is None:
            host.terminate()
            host.wait(timeout=5)
