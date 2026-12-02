# cbs-python-env

Our work with CBS microdata runs across three environments:

- **[ODISSEI Secure Supercomputer](https://servicedesk.surf.nl/wiki/spaces/WIKI/pages/17826074/ODISSEI+Secure+Supercomputer) (OSSC)** on Snellius — heavy compute and GPU model training.
- **[CBS Remote Access](https://www.cbs.nl/nl-nl/onze-diensten/maatwerk-en-microdata/microdata-zelf-onderzoek-doen/inloggen-op-cbs-microdata-omgeving) (RA)** — data exploration, analysis, and inspecting results.
- **Local machines** — day-to-day development and testing with dummy data.

Because code, serialized objects, and experiment databases move between these three places, they all need the same Python version and matching package versions. This repository defines that shared environment and generates a fully pinned package list (`output/*.txt`) for each target.

## Overview

### The three environments

| Environment | OS | GPU | How Python is set up |
|---|---|---|---|
| **OSSC** | Linux | NVIDIA (CUDA) | Snellius environment modules + extra pip packages *(exact setup TBD with SURF)* |
| **CBS RA** | Windows | None | A `mamba` environment in `C:\mambaforge\envs\<env>\` |
| **Local** | macOS, Linux, or Windows | None[^mps] | A local virtual environment (`uv`) |

[^mps]: On Apple Silicon Macs, PyTorch can still use the built-in GPU via `torch.device("mps")`.

### Key constraints

Three practical rules shape how the lists are built:

1. **Snellius modules set the baseline.** OSSC already provides many core packages (Python, NumPy, SciPy, Matplotlib, JupyterLab, etc.) as [environment modules](https://servicedesk.surf.nl/wiki/spaces/WIKI/pages/30660245/Environment+Modules) (`modules/modules.sh`). Because we can't change the versions inside those modules, every other environment pins those exact same versions.
2. **CUDA on OSSC, CPU everywhere else.** Every package shares the same version across all lists, except `torch` and `pyg_lib` use CUDA 12.8 builds on OSSC and CPU builds on the RA and local machines (at the same version number).
3. **Pre-built wheels only on the RA.** The CBS RA has no C/C++ compiler, so packages installed there must have pre-built wheels. A handful of unused Snellius module helpers have no Python 3.13 wheels; these are listed in `modules/exclude.txt` and omitted from the RA and local lists.

### How packages get installed

We cannot install packages ourselves on OSSC or the CBS RA — instead, we submit an installation request to SURF or CBS using the generated files in `output/`:

| Environment | Requested from | What we send them | Files in this repo |
|---|---|---|---|
| **OSSC** | SURF ([servicedesk.surf.nl](https://servicedesk.surf.nl)) | 1. List of Snellius modules to load<br>2. Extra packages to `pip install` on top | `modules/modules.sh`<br>`output/ossc_linux.txt` |
| **CBS RA** | CBS ([microdata.cbs.nl](https://microdata.cbs.nl)) | 1. Exact Python version<br>2. Full package list to `pip install` | `output/python_version.txt`<br>`output/ra_windows.txt` |
| **Local** | *(installed yourself)* | — | `output/local_{mac,linux,windows}.txt` |

## Adding a package

Follow these steps in order when you need a new package:

1. **Check if we already have it.** Search `modules/modules_pip_freeze.txt` (and `output/ra_windows.txt`). Snellius bundles like `Python-bundle-PyPI` and `SciPy-bundle` already include hundreds of packages. If it's there, you're done.
2. **Check if Snellius offers a module for it.** Prefer a Snellius module over PyPI when one exists for our toolchain; see [modules/README.md](modules/README.md) for how to check and add it.
3. **Otherwise, add it to `requirements/`.** See [requirements/README.md](requirements/README.md) for which file to edit and whether to pin a version.
4. **Run `./build.sh`** to regenerate `output/`. As a safeguard, the build will fail if the new package requires a compiler (i.e. has no pre-built wheel for Windows/macOS). If you run into this, check with CBS before relying on the package.
5. **Review `git diff output/`.** Make sure only the expected packages changed, commit the updated files, and request an updated environment if needed (see [Requesting an environment](#requesting-an-environment)).

## Building the package lists

You need [uv](https://docs.astral.sh/uv/) (tested with `0.11.0`) to run the build script and to set up a local environment. CBS and SURF install the generated lists with standard `pip`, so they don't need `uv`.

```bash
./build.sh
```

How version resolution works when you run `./build.sh`:

- **Module packages** stay fixed at the exact versions in `modules/modules_pip_freeze.txt`. They only change if `modules/modules.sh` is updated.
- **Newly added PyPI packages** get the newest compatible version available.
- **Existing PyPI packages** keep the version already recorded in `output/`, unless a newly added package requires a newer version.

If you intentionally want to upgrade all unpinned PyPI packages to their latest compatible versions, delete the generated lists first and rebuild:

```bash
rm output/*.txt && ./build.sh
```

## Installing locally

Create a virtual environment with the matching Python version and install the list for your OS (`local_mac.txt`, `local_linux.txt`, or `local_windows.txt`):

```bash
uv venv --python "$(cat output/python_version.txt)"
uv pip install --index-strategy unsafe-best-match -r output/local_mac.txt
```

> **Why `--index-strategy unsafe-best-match`?** The local list pulls from both PyPI and the PyTorch CPU wheel index. By default, `uv` only checks the first index that contains a given package name, which can miss the right version on the other index. Standard `pip` searches all indexes automatically, so CBS and SURF don't need any extra flags.

## Requesting an environment

### CBS RA

Send CBS the Python version in `output/python_version.txt` and the package list `output/ra_windows.txt`. CBS wipes and replaces our environment with a fresh `mamba` environment and installs the list with `pip`:

```bash
mamba create -n <env> python=3.13.1
mamba activate <env> && pip install -r ra_windows.txt
```

### OSSC

Submit a request to SURF with `modules/modules.sh` and `output/ossc_linux.txt`. *(The exact request workflow is still being finalized with SURF — when requesting, also ask how to activate the environment they set up, e.g. activating a shared venv vs. loading a custom path.)*

### Verifying the installation (`check_env.py`)

`check_env.py` checks an active Python environment against a package list and reports any package that is missing or installed at a different version. Because it is a single standalone script using only the Python standard library, you don't need this full repository on the RA or OSSC — just copy `check_env.py` into our project folder once (and update it only if the script itself changes).

Whenever you request an environment update, ask CBS or SURF to copy the package list into our project folder as well, for example:

> Please also place `ra_windows.txt` in our project folder so we can verify the installation against it.

Once the installation is complete, run `check_env.py` using the **exact same Python setup** (same binary, active environment, and loaded modules) that your project code will use:

```bash
# On the CBS RA (using the environment's own python.exe):
C:\mambaforge\envs\<env>\python.exe check_env.py ra_windows.txt

# On OSSC (after loading modules/modules.sh and activating the environment):
python check_env.py ossc_linux.txt
```

## Tracking what is installed where

The RA and OSSC are only guaranteed to have identical versions when both were installed from the same commit. Once a new installation passes `check_env.py`, tag the commit it came from with the installation date (`ra-YYYY-MM-DD` or `ossc-YYYY-MM-DD`):

```bash
git tag -a ra-2026-12-02 <commit> -m "CBS request #1234"
git push origin ra-2026-12-02
```

You can then check the state of both environments at any time:

- **What was installed most recently on the RA?**
  `git tag -l 'ra-*' --sort=refname | tail -1`
- **Are the RA and OSSC on the exact same commit?**
  Compare `git rev-list -n 1 <ra-tag>` and `git rev-list -n 1 <ossc-tag>`.
- **If they aren't on the same commit, which shared packages differ?**
  `git diff <ra-tag> <ossc-tag> -- output/ra_windows.txt`

## Repository layout

| Path | Purpose |
|---|---|
| `modules/` | Snellius modules loaded on OSSC and the captured list of packages they provide ([details](modules/README.md)). |
| `requirements/` | Extra PyPI packages requested on top of the modules ([details](requirements/README.md)). |
| `build.sh` | Resolves dependencies and generates everything in `output/`. |
| `check_env.py` | Standalone script to verify an installed environment against a package list. |
| `output/python_version.txt` | Exact Python version extracted from `modules/modules.sh`. |
| `output/ossc_linux.txt` | **For SURF (OSSC):** extra packages to `pip install` on top of the Snellius modules (CUDA builds). |
| `output/ra_windows.txt` | **For CBS (RA):** complete Windows package list (module packages + `requirements.txt`, CPU builds). |
| `output/local_*.txt` | **For local dev:** complete package lists for macOS, Linux, and Windows (all packages, CPU builds). |

Everything in `output/` is generated by `./build.sh` — never edit `output/` by hand; edit `modules/` or `requirements/` instead.
