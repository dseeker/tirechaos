# Actual Vulkan Forward+ renderer validation on CPU only

The cloud computer used for visual tests has no `/dev/dri` hardware graphics device and initially had the Vulkan loader but no ICD. No system package or global driver configuration was changed. A local disposable software Vulkan driver was extracted from the signed Debian 13 (trixie) archive.

## Reproducible trust and device checks

- Debian official `InRelease` verified against the installed Debian archive keyring (`sqv`, three valid archive signatures); its SHA256 for `main/binary-amd64/Packages.xz` matched the downloaded index. The locally downloaded amd64 packages matched their signed index SHA256 and size, then `dpkg-deb -x` extracted them into a temporary directory, not the system.
- `mesa-vulkan-drivers` 25.0.7-2+deb13u1 SHA256 `caf2f7d296b7522efe74e40a74bce762a3ce84c33b53b5e54e1248ac2e0a13a5`; `vulkan-tools` 1.4.304.0+dfsg1-1 SHA256 `742d1cd78c333a94b8214e21ba455d47884dc32f110016ffe6998cf88f2a2f94`. Local library dependencies checked with `ldd`, none missing. Only a temporary `VK_DRIVER_FILES` manifest pointing to extracted `libvulkan_lvp.so` was selected; no vendor/device capability overrides.
- Actual `vulkaninfo --summary` reported Vulkan API 1.4.305, `PHYSICAL_DEVICE_TYPE_CPU`, `llvmpipe (LLVM 19.1.7, 256 bits)`, Mesa 25.0.7-2+deb13u1, and actual X11 surface extensions. This is Mesa **lavapipe software Vulkan using CPU**, not a hardware graphics card.

Primary references: [Debian Mesa Vulkan drivers](https://packages.debian.org/trixie/mesa-vulkan-drivers), [Debian Vulkan tools](https://packages.debian.org/trixie/vulkan-tools), [Mesa local Vulkan driver selection](https://docs.mesa3d.org/install.html), [Godot rendering device reference](https://docs.godotengine.org/en/stable/classes/class_renderingdevice.html).

## Actual game-render proof

Exact source root `c5746ba` with accepted continuous Highland normal field (`0762832`) and the inspection-only fixture herein. No normal game project settings were changed; before and after `project.godot` SHA256 identical `229f485a6db5f7c69938d92250a4dc4188bedab693ad3902c6a8dc570aa4bf87`. Actual Godot 4.8 runtime identified `Vulkan 1.4.305 - Forward+ - Using Device #0: Unknown - llvmpipe (LLVM 19.1.7, 256 bits)` and both explicit renderer/driver checks passed. Both real native renders had original desktop physical-light units enabled, actual TAA enabled, 2× MSAA, SSAO, SSIL and volumetric fog enabled; real native `regional_landcover.gdshader` selected (not Web shader). Identical actual game-camera eye (1016.0, 254.993, -650.0), far 4500m/near0.027m, physical camera aperture9, 480×270 readback. Two real frames per variant, each 595,588 submitted primitives / 274 draws.

The field-on candidate and the field-off baseline both completed exit0, no shader errors. Existing cleanup warnings are not hidden. Actual matched ground ROI adjacent luminance variation vertical 0.009666→0.005929 (38.7% lower), horizontal 0.003847→0.002300 (40.2% lower). Repeating fine stripe bands visibly reduced under the actual native PBR/physical light path, confirming this correction is not specific to WebGL. Broad underlying actual terrain shading remains. The native image is still dark and sparse; a 480×270 software snapshot is not a photorealism claim.

The first render including load/initial pipeline compilation took ~138 seconds, and warm-cache matched baseline ~41 seconds. These timings are **not gameplay frame-rate benchmarks** and are not representative of a user's GPU.

Reproduce using the verified local lavapipe ICD manifest (actual absolute path) and authentic native project settings:

```sh
VK_DRIVER_FILES=/path/to/lvp-local.json godot --rendering-method forward_plus --rendering-driver vulkan --gpu-index 0 --resolution 480x270 --script res://tests/highland_forward_plus_software_probe.gd -- --highland-scale --regional-landcover-art --capture-path=/tmp/baseline.png
VK_DRIVER_FILES=/path/to/lvp-local.json godot --rendering-method forward_plus --rendering-driver vulkan --gpu-index 0 --resolution 480x270 --script res://tests/highland_forward_plus_software_probe.gd -- --highland-scale --regional-landcover-art --highland-light-normal-field --capture-path=/tmp/improved.png
```

The fixture hard-fails a renderer fallback, missing RenderingDevice, disabled physical mode/TAA, or incorrect field binding. Actual native hardware image acceptance, anti-aliasing/shadow stability at target resolution and GPU performance still require a real desktop graphics card.
