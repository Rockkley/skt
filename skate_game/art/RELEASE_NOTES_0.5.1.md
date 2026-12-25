# NEON PUSH 0.5.1 — Production art baseline

Android version: **0.5.1**  
Android version code: **7**  
Art source: **Blender 5.2.5 LTS**

## Generated assets

- Editable Blender scene: `art/NEON_PUSH_ArtSource.blend`
- Detailed, skinned 22-bone hero model: `assets/skateboarder.glb`
- Detailed skateboard model: `assets/skateboard.glb`
- Fourteen gameplay animation clips in the skate animation source:
  `idle`, `skate-stand`, `skate`, `drive`, `skate-air`, `skate-grab`, `jump`, `fall`, `crouch`, `ollie`, `kickflip`, `heelflip`, `pop-shove-it`, `boardslide`.
- Separate ground-recovery animation: `Move_get_up_from_the_ground`
- 22 Blender-authored environment models, including ramps, rails, street furniture, trees and volumetric buildings.

## Validation

- Blender generation and GLB validation completed successfully in GitHub Actions.
- GLB validation checks the required clip names, duplicate clips, skinned source rig, animated joint channels and non-zero animation time ranges.
- Android CI checks project import, GDScript parsing, runner behavior, imported rig/animation resources, ragdoll physics and main-scene startup before exporting the APK.

Headless CI does not replace visual quality assurance on a physical Android device.
