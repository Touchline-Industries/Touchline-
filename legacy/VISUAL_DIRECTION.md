# Touchline visual direction — v0.6.14 visual foundation locked

## Environment language

A small first-person home office that feels like a physical place rather than a management dashboard. The atmosphere takes inspiration from the tactile, low-poly physicality and restrained lighting of Inscryption Act 1, without reproducing its characters, layouts or artwork.

- Weathered dark oak, walnut and aged plaster.
- Deep burgundy rug, cork career board and brass details.
- Cold blue rain light from the window against warm pools of desk-lamp light.
- Clutter with purpose: notebooks, binders, books, mugs, medals, a tactics sketch and pinned notes.
- Subtle environmental motion only: rain trails, dust motes, a moving handset during calls.

## Camera and interaction

- First-person camera at human eye height.
- Mouse look, smooth walking acceleration/friction, sprint and small movement bob.
- Collision with the room, desk and chair.
- Laptop, phone and career board are real objects in the scene. The player must approach and press `E`; the game does not teleport the player between them.
- Short eased camera movement on interaction gives each object a little physical weight.

## Laptop language

The laptop should contrast with the old cabin: slim metallic chassis, thin bezel, clean typography, clear spacing, dark slate surfaces, desaturated teal accents and a restrained amber highlight. Inside the Touchline OS, vacancy, mail, assignment, calendar and matchday screens share one visual system.

## Rendering and performance

- Panda3D real-time 3D engine.
- Local procedural meshes and generated textures; no external model downloads.
- Static meshes are merged by render state; only phone, dust and rain elements remain individually animated.
- One shadow-casting directional light, restrained point lights, modest antialiasing and no costly bloom/volumetric pipeline.
- Design target: integrated graphics and mainstream laptops, not a high-end GPU benchmark.

## Rendering and material update (v0.6.14)

- Nine seamless 1024px materials with mapped detail density based on actual mesh face dimensions.
- Mipmapped texture sampling and 16× anisotropic filtering where supported.
- More restrained per-face vertex tinting, with distinct specular response for satin wood, brushed metal, plaster, paper and woven fabric.
- 2048px directional shadows with safe fallback, cool window bounce, warm desk-lamp pools and modest 2× MSAA.
- Larger UI type, higher font raster resolution, three save-slot cards and a split manager-profile creation screen.

## Final graphics lock (v0.6.14)

The wall bookcase and trophy shelf are assembled from supported parts with all book and display object bases meeting their surfaces. Sconces are mounted to the actual side walls. The lighting rig uses a restrained neutral bounce, one warm desk practical, a cool window fill, and paired wall practicals. The room-sized floor tile uses narrow staggered planks mapped once across the floor. Entry fields are left-aligned with an inset and game text uses a larger global scale.

## Version boundary

v0.6.14 is the final planned graphics / UI foundation. Avoid another full office redesign during v0.7–v1.0 unless a concrete playability issue is found. Those releases should focus on career progression, clubs and leagues, player/world simulation, and matchday depth.


## 0.6.7 polish pass

- Keep the laptop interaction view at a comfortable distance; show the complete display, hinge, keyboard deck and front trackpad.
- Keep all 2D career screens inside a responsive centred root to prevent cropping on narrower aspect ratios.
- Use a continuous floor plane without raised seam strips.
- Combine a focused directional shadow map with subtle low-cost contact shadows.
- Audio direction: restrained indoor rain bed, alternating close wooden footsteps, tactile interface clicks, gentle object creak and warm confirmation chime.
- Collision direction: sweep movement in short substeps, slide against edges, and recover to nearest safe space if the player is ever embedded.


## 0.6.10 feedback pass

The profile creation UI is now a centred card using a Windows system sans-serif font, and screen scaling fills common widescreen resolutions without pushing controls to the edges. Raised strips formerly laid across the walking floor were removed; wall skirting now stays against the room perimeter. Floor grain is deliberately low contrast. Audio explicitly activates Panda3D OpenAL and includes a native Windows WAV compatibility path, with a menu test chime (`V`). The laptop approach camera is farther away to keep the complete device framed.


## 0.6.10 feel and readability pass

- Keep the office geometry and lighting identity from 0.6.9. This is a refinement pass, not another environment reset.
- Laptop UI uses warm charcoal surfaces, softened parchment text, muted sage selection states and subdued brass highlights. Avoid pure black backgrounds, white text and saturated accent fills.
- First-person motion should feel hand-authored and physical: restrained acceleration, smooth deceleration, gentle gait motion, subtle lean and footsteps tied to real movement distance. Avoid exaggerated camera shake or high-speed FPS handling.
- Sound is a core feedback layer: ambience, footsteps, phone calls, object interactions and UI confirmation should each have distinct volume and timing. Prefer Panda3D OpenAL for mixing; use native Windows WAV playback as a compatibility fallback for effects.


## v0.6.11 stability and simulation foundation

- Keep the current first-person room and laptop identity stable.
- The career calendar is now the authority for date progression and scheduled club matches.
- The upper-left manager HUD exposes reputation, experience, popularity, morale and fitness at a glance.
- Prioritize stability and accurate simulation in the next gameplay releases; avoid major graphics rewrites unless needed for usability.


## v0.6.15 UI lock
The laptop UI now uses a restrained graphite/forest palette, larger typography and clearer task cards. Further visual redesign is paused while the tactical, simulation and team-sheet foundations are built.

## v0.8.5 management desktop
The live laptop UI uses an original professional football-management visual language:
- Deep navy surfaces rather than warm timber inside the device.
- Pitch-green active states and restrained brass highlights.
- A club masthead and persistent date / office navigation.
- A compact left workspace rail with a clear selected state.
- Player-centred Academy and Pathways screens with readable identity, ability, potential, attributes and development progress.
- Consistent information density, larger typography and clear panel grouping.
