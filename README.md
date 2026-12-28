# NoisyWater

Water for Godot 4.8: a sea that reaches the horizon and rolls into the beach, and pools. One system for desktop
(Forward+) and the web (Compatibility), written in GDScript and shaders only.

![Beach, desktop renderer](docs/beach_desktop.jpg)

| | |
| --- | --- |
| ![Pool, web renderer](docs/pool_web_renderer.jpg) Pool with ripples, web renderer | ![Shallows, web renderer](docs/shallows_web_renderer.jpg) Clear shallows, web renderer |
| ![Underwater](docs/underwater_desktop.jpg) Under the surface | ![NoisyTerrain](docs/noisyterrain_desktop.jpg) On NoisyTerrain |

## Try it

Open the project and press play. Click to look round, WASD to walk and swim, 1 for the beach, 2 for the pool, and click again
to throw a ball in. To see the web renderer on a desktop, choose Compatibility at the top right of the editor.

## Use it in your project

Copy `addons/noisy_water/` to the same path in your project. There is no plugin to turn on.

1. Add a `NoisyWater` node and choose a `preset`: SEA or POOL. The node's height is the water's height.
2. For a pool, set `size`. Everything else can be changed after choosing the preset.

Presets are applied when you choose them in the inspector. From code, call `apply_preset(NoisyWater.Preset.POOL)`.

### On NoisyTerrain

Point `terrain` at your `NoiseTerrain` node. The water then:

- turns off the terrain's own water
- fills at the terrain's `sea_level`, or at the node's own height if you turn off `use_terrain_sea_level`
- fades its swells in shallow water, and sends waves up the beaches
- stays in place when the terrain moves its origin
- leaves canyon floors dry if you fill higher than they are (checked within about 3 km of the camera)

If you fill at another height, the terrain still colours its beaches at `sea_level`, so change that as well if you can.

### On other ground

- **A script with `get_height(x, z)`**: set it as `terrain`, as the demo does.
- **Only collision shapes**: turn on `read_colliders`. The ground is read once as the camera comes near; call `refresh_ground()`
  after changing it.
- **In the editor**, waves follow the ground only if the terrain's script is a `@tool`, as in the demo. NoiseTerrain's is not, so
  there the sea washes over the beach until you press play.
- **Neither**: foam still lies along whatever the water touches, but no waves run up the beach.

### Objects that disturb the water

Attach `noisy_water_object.gd` to the object, or add a `NoisyWaterObject` node as its child if it has a script already. Only
these objects make ripples; the player does too, if you give it one. With `floats` on, a `RigidBody3D` floats and tilts with the waves.

### From code

| | |
| --- | --- |
| `get_water_height(position)` | Height of the surface there, waves included, ripples not |
| `is_under_water(position)` | |
| `NoisyWater.find_at(get_tree(), position)` | The water at a position, or null |
| `add_ripple(position, radius, strength)` | A splash |
| `camera_submerged(under)` | Signal, for example to muffle sound |

## What it costs

- `reflections` mirrors the scene as well as the sky, and is the dearest part. AUTO turns it off on the web and on phones.
- Ripples stop working out anything 12 seconds after the last movement.
- The water copies the screen once a frame, to bend what is seen through it.

## Good to know

- **Sun shadows on the web:** the Compatibility renderer adds a sun with shadows on top of the finished picture, which comes out far
  too bright. The demo turns them off there (`demo/demo_sun.gd`).
- **Tonemapping on the web:** Linear, Reinhard and Filmic match. With ACES or AgX, what is seen through the water is a little off.
- See-through objects cannot be seen through the water; this is how Godot draws any water that bends the view.
- Pools can be turned in steps of 90 degrees. At other angles ripples do not bounce off the walls.
- Where two waters meet, they are not blended.

## Still to come

A lake preset, and a stream node that finds its own level, with a setting for how full it gets.
