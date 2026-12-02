"""Check that a Python environment matches one or more package lists.

    python check_env.py ra_windows.txt

Checks the packages that the Python running it can import, so run it the way
you run your code (modules loaded, environment active). Reports every listed
package that is missing or installed at another version, and exits with 1 if
there are any. Packages installed but not listed are not reported.

A single file that needs only the standard library, so it can be copied into
the RA or OSSC on its own, without the rest of the repo.
"""
import re
import sys
from importlib import metadata

try:
    from packaging.version import Version

    def same_version(a, b):
        return Version(a) == Version(b)
except ImportError:
    def same_version(a, b):
        return a == b


def normalize(name):
    return re.sub(r"[-_.]+", "-", name).lower()


def read_pins(path):
    pins = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.split("#", 1)[0].strip()
            if "==" not in line or line.startswith("-"):
                continue
            name, version = line.split("==", 1)
            pins[normalize(name)] = version.split(";", 1)[0].strip()
    return pins


def main(paths):
    if not paths:
        sys.exit(__doc__)
    pins = {}
    for path in paths:
        pins.update(read_pins(path))

    installed = {}
    for dist in metadata.distributions():
        name = dist.metadata["Name"]
        if name:
            installed.setdefault(normalize(name), dist.version)

    missing = sorted(n for n in pins if n not in installed)
    wrong = sorted(n for n in pins if n in installed and not same_version(installed[n], pins[n]))

    for n in missing:
        print(f"missing  {n}=={pins[n]}")
    for n in wrong:
        print(f"version  {n}: listed {pins[n]}, installed {installed[n]}")
    py_version = f"{sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}"
    print(f"Python {py_version}: {len(pins)} listed, {len(missing)} missing, {len(wrong)} at another version")
    sys.exit(1 if missing or wrong else 0)


if __name__ == "__main__":
    main(sys.argv[1:])
