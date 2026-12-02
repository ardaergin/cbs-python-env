#!/bin/bash
# Snellius 2025 stack, 2025a toolchain
module purge
module load 2025
module load Python/3.13.1-GCCcore-14.2.0
module load Python-bundle-PyPI/2025.04-GCCcore-14.2.0
module load SciPy-bundle/2025.06-gfbf-2025a
module load matplotlib/3.10.3-gfbf-2025a
module load networkx/3.5-gfbf-2025a
module load dask/2025.5.1-gfbf-2025a
module load IPython/9.3.0-GCCcore-14.2.0
module load JupyterLab/4.4.4-GCCcore-14.2.0
module load PyYAML/6.0.2-GCCcore-14.2.0
module load BeautifulSoup/4.13.4-GCCcore-14.2.0
module load pydantic/2.11.7-GCCcore-14.2.0
module load Graphviz/13.1.2-GCCcore-14.2.0-minimal
# module load CUDA/12.8.0
# module load cuDNN/9.10.1.4-CUDA-12.8.0
# > These are technically not needed for running the pip-installed torch, 
# > which brings its own CUDA libraries.
# > They only matter if we ever end up compiling CUDA code ourselves.
