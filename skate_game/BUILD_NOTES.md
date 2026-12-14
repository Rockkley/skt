# NEON PUSH 3D — course rebuild

This source revision contains the complete four-course rebuild and the Android validation target.

## Courses
- Coastline Plaza: entry, stair plaza, transition bowl, boardwalk transfer, final line.
- City Street: street entry, school stairs, parking gap, transit plaza, last block.
- Freight Yard: yard entry, loading dock, container gap, crane transfer, outbound bay.
- Hillside Run: roll-in, switchback, canyon gap, ridge run, finish stretch.

Each course has a visible finish arch and a gameplay finish trigger. The level smoke test verifies five separated sections, obstacle density, environment detail, rail availability, and finish alignment.

## Player
- The authored push clip is corrected on the production Mixamo rig: the support foot stays loaded over the deck while the kicking foot steps out, drives backward, folds, and returns.
- Ollie pop is tuned to approximately 0.78 m at zero speed, with a capped approach-speed bonus.
- The mobile 3D render scale is raised to 0.95.
- The push counterbalance is neutral when coasting; only an active push stroke drives the arms and torso.

Build output is produced by the Android APK workflow after the scene, gameplay, ragdoll, and export checks pass.

## Venue art and motion polish
- Coastline: lifeguard tower, surfboard rack, reflective promenade studs and gently bobbing channel buoys.
- City: traffic signals, overhead utility cables, road studs, street vending details and directional signage.
- Freight: forklift, stacked pallets, cargo gantry, suspended hooks and loading-bay markings.
- Hillside: instanced road reflectors, warning signage, planter details and slowly rotating wind turbines.
- Repeated micro-details use MultiMesh instances where practical; ambient motion is limited to a small number of landmark props.
- Release smoke tests assert venue-specific detail counts and the animated buoy/turbine setpieces.
