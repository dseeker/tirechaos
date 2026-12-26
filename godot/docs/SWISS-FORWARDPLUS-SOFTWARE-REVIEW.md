# Swiss surface: hosted software Forward+ review

This artifact-only workflow compares the same five production Swiss terrain cameras, source commit, surveyed geometry, photo macro, physical exposure and High quality settings. Only the opt-in surface shader changes. CPU Mesa lavapipe is forced via one ICD and Godot verifies the actual Forward+ Vulkan rendering device; Compatibility and headless framebuffer substitution are rejected.

On the dedicated `godot/swiss-forwardplus-review` branch, GitHub Actions uses two isolated Ubuntu 24.04 jobs. The checksum-pinned Godot 4.8 editor is sufficient, no export templates. Each renders 480×270 with three frames per camera; import is capped at ten minutes, rendering at 25 minutes, each job at 45 minutes. Raw logs, package versions, renderer device, PNGs, SHA256s, physical camera positions and real draw counts are retained for seven days, including partial logs on failure. The comparison job rejects missing sites, different poses, wrong source, shader, resolution, device or AA, and all-identical frames.

This is an experimental **CPU Vulkan visual review**, not GPU performance, final image acceptance or 1080p temporal-quality evidence. Three warm-up frames do not settle TAA as a hardware review would; native fixture default stays 48. A successful comparison demonstrates evidence integrity and changed framebuffer, not that the change is visually better. Assess paired PNGs separately.

References: [Godot RenderingServer](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html), [Mesa Vulkan ICD configuration](https://docs.mesa3d.org/install.html), [GitHub-hosted runner specifications](https://docs.github.com/en/actions/reference/runners/github-hosted-runners).
