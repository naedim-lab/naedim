#!/usr/bin/env python3

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LIB = ROOT / "apps/companion/lib"
IMPORT = re.compile(r"^\s*(?:import|export)\s+'([^']+)'", re.MULTILINE)

CORE_PACKAGES = {"package:flutter/foundation.dart"}
CORE_MAY_REACH = (LIB / "core", LIB / "l10n")

# Component test suites. Only tests/system may reach into another component;
# everything else meets other components through contracts/.
COMPONENTS = {
    "apps/companion/test": "apps/companion",
    "firmware/test": "firmware",
    "tools/perception/tests": "tools/perception",
}
OTHER_COMPONENTS = ("apps/companion", "firmware/", "tools/perception", "tests/system")


def core_layering():
    errors = []
    for path in sorted((LIB / "core").rglob("*.dart")):
        for target in IMPORT.findall(path.read_text()):
            if target.startswith("dart:") or target in CORE_PACKAGES:
                continue
            if target.startswith("package:naedim/"):
                resolved = LIB / target.removeprefix("package:naedim/")
            elif target.startswith("package:"):
                resolved = None
            else:
                resolved = (path.parent / target).resolve()
            if resolved is None or not any(resolved.is_relative_to(d) for d in CORE_MAY_REACH):
                errors.append(
                    f"{path.relative_to(ROOT)} imports {target}. lib/core takes plugins, platform code "
                    "and UI as injected interfaces: put the code in lib/platform (or lib/ui) and pass it in."
                )
    return errors


def component_isolation():
    errors = []
    for suite, owner in COMPONENTS.items():
        for path in sorted((ROOT / suite).rglob("*")):
            if path.suffix not in {".dart", ".py", ".cpp", ".h"} or "build" in path.parts:
                continue
            text = path.read_text(errors="replace")
            for other in OTHER_COMPONENTS:
                if other.startswith(owner) or owner.startswith(other.rstrip("/")):
                    continue
                if other in text:
                    errors.append(
                        f"{path.relative_to(ROOT)} refers to {other}. Component tests meet other components "
                        "only through contracts/; move a cross-component check to tests/system."
                    )
    return errors


def main():
    errors = core_layering() + component_isolation()
    for error in errors:
        print(error, file=sys.stderr)
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main())
