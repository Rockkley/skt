# NEON PUSH 3D — course rebuild

This source revision contains the complete four-course rebuild and the Android validation target.

## Courses
- Coastline Plaza: entry, stair plaza, transition bowl, boardwalk transfer, final line.
- City Street: street entry, school stairs, parking gap, transit plaza, last block.
- Freight Yard: yard entry, loading dock, container gap, crane transfer, outbound bay.
- Hillside Run: roll-in, switchback, canyon gap, ridge run, finish stretch.

Each course has a visible finish arch and a gameplay finish trigger. The level smoke test verifies five separated sections, obstacle density, environment detail, rail availability, and finish alignment.

## Player
- The push animation uses one dedicated pushing foot through a complete stroke: step-out, plant, drive, recover, and deck return.
- Ollie pop is tuned to approximately 0.75 m at zero speed, with a capped approach-speed bonus.
- The mobile 3D render scale is raised to 0.95.
- The push counterbalance is neutral when coasting; only an active push stroke drives the arms and torso.

Build output is produced by the Android APK workflow after the scene, gameplay, ragdoll, and export checks pass.
