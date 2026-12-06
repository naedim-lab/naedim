#!/usr/bin/env python3

import json
import re
import sys

FLASH = re.compile(
    r"\bjust\s+(-\S+\s+)*flash-(nano|camera)\b|arduino-cli\s+(\S+\s+)*upload\b|\bpio\b.*(-t|--target)\s*upload|\besptool(\.py)?\b.*write_flash"
)

command = json.load(sys.stdin).get("tool_input", {}).get("command", "")
if FLASH.search(command):
    print("Flashing a board is for a person at the bench. Build with `just boards` instead.", file=sys.stderr)
    sys.exit(2)
