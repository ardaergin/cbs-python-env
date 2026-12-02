#!/bin/bash
# Build fully pinned package lists in output/:
#   ra_windows.txt   the RA request: module packages + requirements.txt
#   ossc_linux.txt   the OSSC request: requirements.txt + OSSC extras, on top
#                    of the modules (module packages left out)
#   local_mac.txt, local_linux.txt, local_windows.txt
#                    everything (module packages + requirements.txt + OSSC
#                    extras), CPU builds, for testing on a local machine
# Every package gets the same version in every list (only the torch and
# pyg_lib build differ: CUDA on OSSC, CPU elsewhere), and module packages stay
# at their version in modules_pip_freeze.txt.
#
#     ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

REQ=requirements/requirements.txt
OSSC_EXTRAS=requirements/requirements_ossc_extras.txt
FREEZE=modules/modules_pip_freeze.txt
EXCLUDE=modules/exclude.txt

PYTHON=$(sed -nE 's#^module load Python/([0-9]+\.[0-9]+\.[0-9]+)-.*#\1#p' modules/modules.sh)
[ -n "$PYTHON" ] || { echo "build.sh: no Python/X.Y.Z module in modules/modules.sh" >&2; exit 1; }

# Lines of $2, minus any package named in $1 (normalized per PEP 503).
without_packages() {
    awk 'function name(s) { sub(/#.*/, "", s); gsub(/^[[:space:]]+|[[:space:]]+$/, "", s)
                            s = tolower(s); sub(/[ =<>!~;].*/, "", s); gsub(/[-_.]+/, "-", s); return s }
         NR == FNR { n = name($0); if (n != "" && n !~ /^-/) drop[n] = 1; next }
         /^-/ || !(name($0) in drop)' "$1" "$2"
}

# Inputs, as files the compile calls below can take.
module_packages()   { without_packages "$EXCLUDE" "$FREEZE"; }
requirements_pypi() { grep -vE '^[[:space:]]*(--extra-index-url|-f)[[:space:]]' "$REQ"; }
without_module_packages() { without_packages "$FREEZE" "$1"; }

# The pins of earlier lists, as constraints: same version, any build
# (2.11.0 also allows 2.11.0+cu128 and 2.11.0+cpu).
pins_of() { grep -hE '^[A-Za-z0-9].*==' "$@" | sed -E 's/\+[^ ]*$//'; }

compile() {
    uv pip compile "$@" --python-version "$PYTHON" --no-header --no-annotate --quiet
}

mkdir -p output

# The Python version, for the requests (a package list can't say it).
echo "$PYTHON" > output/python_version.txt

# --- RA (Windows) -------------------------------------------------------------
# Resolved first, as the strictest: PyPI only (torch for Windows is the CPU
# build there) and wheels only (no compiler on the RA). The others follow its
# versions.
compile <(module_packages) <(requirements_pypi) \
    --python-platform x86_64-pc-windows-msvc \
    --only-binary :all: \
    -o output/ra_windows.txt

# --- OSSC (Linux) -------------------------------------------------------------
# The index lines are kept: pip needs them to find the CUDA builds of torch and
# pyg_lib. Packages the modules provide are left out.
compile "$REQ" "$OSSC_EXTRAS" \
    --constraints "$FREEZE" \
    --constraints <(without_module_packages output/ra_windows.txt) \
    --python-platform x86_64-manylinux_2_34 \
    --index-strategy unsafe-best-match \
    --emit-index-url --emit-find-links \
    -o output/ossc_linux.txt
ossc=$(without_module_packages output/ossc_linux.txt)
printf '%s\n' "$ossc" > output/ossc_linux.txt

# --- Local (CPU builds of torch and pyg_lib) ----------------------------------
# Macs from macOS 14 on: some wheels (pyproj) exist only for those.
export MACOSX_DEPLOYMENT_TARGET=14.0
for target in mac:aarch64-apple-darwin linux:x86_64-manylinux_2_28 windows:x86_64-pc-windows-msvc; do
    compile <(module_packages) <(requirements_pypi) "$OSSC_EXTRAS" \
        --constraints <(pins_of output/ra_windows.txt output/ossc_linux.txt) \
        --extra-index-url https://download.pytorch.org/whl/cpu \
        --find-links "https://data.pyg.org/whl/torch-$(pins_of output/ra_windows.txt | sed -nE 's/^torch==//p')+cpu.html" \
        --python-platform "${target#*:}" \
        --index-strategy unsafe-best-match \
        --only-binary :all: \
        --emit-index-url --emit-find-links \
        -o "output/local_${target%%:*}.txt"
done

echo "output/python_version.txt: Python $PYTHON"
for f in output/*.txt; do
    [ "$f" = output/python_version.txt ] || echo "$f: $(grep -c '==' "$f") packages"
done
