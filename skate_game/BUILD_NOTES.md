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

## NEON PUSH 0.7.3 — biomechanical skate animation pass

- Normal skate stance now uses the production Mixamo skeleton with a flexed athletic base, pelvis/chest weight transfer, subtle head/arm counterbalance, and smooth return to the planted pose.
- Ollie is phased into preload, rear-foot tail pop, front-foot slide, airborne tuck, catch, and landing compression. Rear-knee extension is clamped to a flexed-safe pose rather than reversing through hyperextension.
- Kickflip and heelflip use the same front foot in regular stance, with distinct toe-side versus heel-leading ankle/toe articulation. Rear-foot pop and scoop are separate from the front-foot flick.
- Push animation uses one rear foot while the front support foot stays on the deck. Board acceleration is gated to the planted drive phase; a released stroke completes its recovery instead of snapping back.
- Boardslide and 50-50 use different balance/contact poses: central-deck rail stance versus both-truck stance.
- Goofy stance mirrors the paired bone poses after the regular anatomical roles are composed.
- Regression checks cover the no-acceleration swing phase, planted push acceleration, and distinct kickflip/heelflip front-foot actions.

Android package version: 0.7.3 (version code 20).

## NEON PUSH 0.7.4 — contact-driven runner propulsion

- Runner speed no longer increases as a function of accumulated distance. Propulsion is generated only during the rear-foot planted drive window; swing and recovery produce zero forward force, while rolling drag acts between pushes.
- Added a separate 360 Ollie trick entry. It rotates the board/body around the vertical axis without reusing the Tre Flip input.
- Added regression coverage for swing/drive/recovery propulsion gating and a full 360 Ollie board rotation.
- Android package version: 0.7.4 (version code 21).


## 0.7.5 — synchronized contact-phase propulsion
- Unified the runner's propulsion and procedural push animation on one phase clock.
- Paused the push phase while airborne or grinding, preventing mid-air phase drift and accidental acceleration immediately after landing.
- Added regression coverage for phase pause/resume and grounded cadence.
- Android package version: 0.7.5 (build 22).


## 0.7.6 — eight-phase push animation
- Replaced the compressed push gesture with eight explicit phases: weight shift, unload, backswing, planted drive, toe-off, return, deck replant and rolling inertia.
- Kept the support foot pose stable through the rear-foot stroke and added a regression assertion.
- Synchronized propulsion with the planted-drive window; push cadence now scales with runner speed and pauses during airtime/grinds.
- Android package version: 0.7.6 (build 23).


## 0.7.7 — runtime foot-contact IK
- Added two independent SkeletonIK3D chains with board-relative foot targets.
- During the planted push window, the support foot remains deck-locked while the rear foot is held at the known ground plane; toe-off releases ground IK and phase 8 re-locks both feet to the deck.
- Free flips disable deck IK so the shoes are not glued to the rotating board; goofy swaps support/push anchors.
- Added smoke checks for rig setup, push ground contact, toe-off release, inertia replant and free-flip release.
- Android package version: 0.7.7 (build 24).


## 0.7.8 — propulsion requires planted-foot load
- Runner acceleration now multiplies the planted-drive envelope by the rear-foot IK contact load.
- Swing, toe-off, recovery, airtime and grind phases contribute no propulsion; losing ground IK contact removes the force even if a pose is still visible.
- Added regression checks for non-zero contact load during the plant and zero load after toe-off.
- Android package version: 0.7.8 (build 25).


## 0.7.9 — landing-event trick catch
- Trick timers now define the pose envelope only; a trick is committed and scored only after ground contact.
- Early landings before the catch window cancel the trick and apply a failed-catch penalty instead of allowing a timer to finish on the ground.
- Added regression checks that duration alone or landing alone cannot complete a trick.
- Android package version: 0.7.9 (build 26).


## 0.8.0 — trick rotation calibration
- Corrected BACKSIDE 180 to use one half-turn (180°) in the shared trick-spin convention; 360 OLLIE remains two half-turn units (360°).
- Added runner smoke assertions for both catalogue mappings.
- Android version code: 27.


## NEON PUSH 0.8.1 — traversal and spin animation corrections
- Customization material caching now checks metadata existence before reading it; regression coverage verifies hoodie, hair/beanie and shorts tints across the imported modular rig.
- Ramp launches now fall back to visual-bounds collision when a jump is blocked or the skater reaches a ramp without enough clearance, preventing the runner from ghosting through ramp assemblies.
- Stair-jump airtime is calibrated against the 5.76 m staircase run and current scroll speed, including preload travel; ordinary Ollie timing remains unchanged.
- Backside 180 and 360 Ollie now rotate the rider root continuously with the deck. Chained spin tricks preserve the rider's current facing, and failed catches restore the pre-trick facing.
- Regression coverage includes blocked ramp contact, speed-dependent stair travel, and continuous/chained rider body yaw.

Android package version: 0.8.1 (version code 28).


## NEON PUSH 0.8.2 — trick landing recovery and rideable ramps
- Fixed the trick-landing state cycle: reaching the jump endpoint now counts as the catch event, the trick commits, and the next grounded update releases the catch pose and restores controls.
- Added a regression test that completes an air trick, verifies jump/trick/catch locks are cleared, then confirms lane input is accepted immediately after landing.
- Rebuilt standard ramps as low symmetrical rideable rollers with flush road-level entry/exit edges, 0.36 m maximum rise, and 3.70 m total run. The skater's ground height follows the ramp profile; ordinary contact no longer triggers obstacle damage or an automatic jump.
- Rebuilt the stair-assist kicker as a 0.24 m low-profile ramp and removed its raised block collider; preserving stair descent height handling.
- Added regression checks for ramp mesh/collider setup, riding during post-grind lock, ramp crown/entry height, and swept-window handling.

Android package version: 0.8.2 (version code 29).
