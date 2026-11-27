# openfoam211-arm64

OpenFOAM 2.1.x built for **aarch64 (ARM64)** in a container, using GitHub Actions.
Made for running old solvers such as ddtFoam on ARM devices (e.g. Podroid on Android).

Based on [konradmalik/openfoam211-docker](https://github.com/konradmalik/openfoam211-docker),
trimmed: no ParaView/Qt, no PyFoam, no scotch; aarch64 patches for `etc/settings.sh` and wmake rules.

## Build
Actions tab -> `build-openfoam211-arm64` -> Run workflow.
The image is pushed to `ghcr.io/<your-username>/openfoam211:latest`
(set the package to Public in Package settings).

## Use
```
podman pull ghcr.io/<your-username>/openfoam211:latest
podman run -it --rm -v $HOME/work:/work ghcr.io/<your-username>/openfoam211:latest
```

## Status
Untested on aarch64 until the first successful Actions run. Build log inside the image: `/opt/build.log`.
