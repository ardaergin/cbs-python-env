# Requirements

These files list the extra PyPI packages we request on top of the Snellius modules in `modules/modules.sh`. Before adding a package here, check the "Adding a package" steps in the [main README](../README.md#adding-a-package) to see if a Snellius module already provides it.

| File | Installed on | When to add a package here |
|---|---|---|
| `requirements.txt` | **OSSC** and **CBS RA** *(plus local)* | You need the package in both places (data prep, shared models, analysis). |
| `requirements_ossc_extras.txt` | **OSSC only** *(plus local)* | Only OSSC needs it (e.g. GPU training helpers not used on the RA). |

## When to pin a version

**Leave packages unpinned by default.** When you run `./build.sh`, it resolves the newest version compatible with our Snellius modules and existing packages, and locks that exact version into `output/`. Subsequent runs of `./build.sh` preserve that locked version automatically.

**Only pin a version here when we depend on a specific release** (for example, for CUDA compatibility or cross-environment database schemas). Whenever you add a pin, document the reason below so future maintainers know when it is safe to change.

## Why specific packages are pinned

### PyTorch and PyG (`torch==2.11.0`, `torch_geometric==2.8.1`)

- **`torch==2.11.0` (CUDA 12.8 index):** Chosen to match the CUDA 12.8 environment available on Snellius.
- **`torch_geometric==2.8.1`:** Matches `torch 2.11` per the [PyG installation matrix](https://pytorch-geometric.readthedocs.io/en/latest/install/installation.html).
- **Cross-environment serialization:** Graph objects (such as PyG `HeteroData`) saved on the CBS RA must load cleanly on OSSC and vice versa. Both environments therefore need the exact same `torch` and `torch_geometric` versions (with the CUDA build on OSSC and the CPU build on the RA).

### MLflow and Optuna (`mlflow==3.18.0`, `optuna==5.1.0`)

Both tools store results in local databases (MLflow's tracking store and Optuna's study database) that we move between OSSC and the CBS RA — for example, tuning a study on OSSC and inspecting it on the RA, or copying MLflow runs to the RA if SSH port forwarding is unavailable.

Opening one of these databases with a newer package version can trigger an automatic schema migration that older versions cannot read. Because OSSC and the RA are updated via separate support requests and may temporarily sit on different builds, pinning `mlflow` and `optuna` here prevents accidental version drift if someone refreshes `output/`.
