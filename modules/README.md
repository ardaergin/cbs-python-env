# Modules

This folder defines the [Snellius environment modules](https://servicedesk.surf.nl/wiki/spaces/WIKI/pages/30660245/Environment+Modules) we load on OSSC. Because the package versions inside those modules are fixed by SURF, every generated list in `output/` locks to these same versions.

| File | Purpose |
|---|---|
| `modules.sh` | The `module load` commands used on OSSC. |
| `modules_pip_freeze.txt` | Exact Python packages and versions provided by those modules (captured on Snellius). |
| `exclude.txt` | Module packages omitted from the RA and local lists (OSSC still gets them via the modules). |

## Checking if Snellius has a module for a package

When adding a package, we prefer using a Snellius module over installing from PyPI, since SURF compiles and maintains modules specifically for Snellius.

To check whether a module exists:

1. Log in to Snellius (connect to eduVPN first if you are off-campus):
   ```bash
   ssh <username>@snellius.surf.nl
   ```
2. Load the 2025 software stack and search for the package:
   ```bash
   module load 2025
   module spider <package-name>
   ```
3. Check the module's toolchain suffix: to work alongside our `Python/3.13.1-GCCcore-14.2.0` module, it must be built for `GCCcore-14.2.0` or `gfbf-2025a`.

*(If you don't have Snellius access, ask a teammate who does to check for you.)*

## Updating `modules.sh`

Whenever you add, remove, or change a module in `modules.sh`, you need to recapture `modules_pip_freeze.txt` on Snellius and rebuild `output/`:

1. Edit `modules.sh` locally.
2. Log in to Snellius (`ssh <username>@snellius.surf.nl`).
3. Run the `module purge` and `module load` commands from `modules.sh` in your Snellius terminal.
4. Capture the installed Python packages:
   ```bash
   pip list --format=freeze
   ```
   > **Note:** Always use `pip list --format=freeze` rather than `pip freeze`. On Snellius, `pip freeze` sometimes outputs local `@ file://...` paths instead of `package==version` lines.
5. Paste that output into `modules_pip_freeze.txt`, replacing its previous contents.
6. Run `./build.sh` locally.
7. **Handle packages without wheels if needed:** If `./build.sh` fails because a newly introduced module helper has no pre-built wheel for Windows or macOS — and none of our own code uses that helper — add its name to `exclude.txt` and run `./build.sh` again.

## How `exclude.txt` works

Snellius modules bundle many internal build tools and legacy helpers that do not publish pre-built wheels for Python 3.13 on Windows or macOS. Because the CBS RA has no compiler, trying to include them directly would cause `build.sh` to fail.

Adding a package to `exclude.txt` simply tells `build.sh` not to copy that pin from `modules_pip_freeze.txt` into the RA and local lists:

- **On OSSC**, the package is still present automatically through the loaded Snellius modules.
- **On the RA and local machines**, the package is left out — *unless* another package in the list actually depends on it.
  - If another package depends on it (for example, `matplotlib` requires `kiwisolver`), `build.sh` automatically resolves a version from PyPI that *does* have a pre-built wheel (`kiwisolver==1.5.1`).
  - If a required dependency has no compatible wheel at all, `build.sh` stops with an error so you never end up with an incomplete or broken list.
