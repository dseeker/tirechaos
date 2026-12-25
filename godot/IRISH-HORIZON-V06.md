# Actual Irish regional sky and far-plane correction

The full-scale Irish camera used a 650 m far plane even though its actual playable geometry is 1,440 × 960 m, with an additional 1,600 m scenic apron. The actual maximum horizontal distance between a playable corner and the opposite visual apron corner is 3,974.318 m. The opt-in `--regional-horizon-art` uses a scene-dependent actual camera far distance of 4,154.317 m, rather than exposing the source's lower hemisphere because distant terrain is clipped. No physical bounds, terrain height, collider, target, progression or movement changed.

The original licensed `sunflowers_puresky.hdr` is a 2048 × 1024 optical probe. Direct Godot image readback showed its lower half contains intentionally smeared/mirrored cloud information, not a real landscape. The first attempted fix that clamped a single upper row was rejected: that itself vertically stretches cloud colors into a wall. The final sky shader samples **only true direction coordinates** (`SKY_COORDS`) and smoothly removes the lower invalid source contribution, blending valid sky below 7.2° to neutral aerial radiance by 2.5° above the physical horizon. The actual upper photograph/sun direction remains untouched. The renderer-specific fog is modestly adjusted for the real, unclipped regional apron. No per-camera crop, fake geometry or edited screenshot is used.

See the [Godot 4.8 sky shader reference](https://docs.godotengine.org/en/4.8/tutorials/shaders/shader_reference/sky_shader.html) for `SKY_COORDS`, and [Camera3D](https://docs.godotengine.org/en/4.8/classes/class_camera3d.html) for the actual far clipping plane.

## Native visual acceptance (scope only)

Actual software-native Compatibility screenshots at four cardinal directions (0°, 90°, 180°, 270°) at the same game camera eye (385.0, 109.83, 170.6) and FOV verified the mirrored cloud wall disappeared in every heading; real distant landscape is visible rather than clipped. Old camera far 650.0, new 4154.317, measured farthest playable-to-apron corner 3974.318. Geometry remained the same; the east view submitted 120292→125492 primitives, other three cardinal views identical primitive count. Actual native renderer completed without shader errors. Temporary capture project values match the Web's non-photometric/TAA settings only, exact original source settings restored.

Run actual graphical inspection:

```sh
godot --rendering-method gl_compatibility --script res://tests/regional_horizon_stripe_views.gd -- --irish-scale --highland-scale --regional-landcover-art --capture-dir=/tmp/horizon-old
godot --rendering-method gl_compatibility --script res://tests/regional_horizon_stripe_views.gd -- --irish-scale --highland-scale --regional-landcover-art --regional-horizon-art --capture-dir=/tmp/horizon-new
```

The fixture checks the actual camera far plane against all real apron corners and actual sky shader binding. Real native scene output is not a GPU Forward+ image-quality or performance validation. The distant scenery remains visually sparse and relatively flat; this is a targeted projection/clipping fix, not a claim of final photoreal scenery. The independent Highland stripe diagnostics established that flat lit material and terrain-shadow removal do **not** solve its stripe boundary; no unverified Highland correction is included in this accepted source increment.
