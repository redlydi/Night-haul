# Night Haul cab

The cab geometry and controls were authored for this project. Material atlases adapt ambientCG’s CC0 Fabric030, Leather001, Metal032 and Plastic001. Place their downloaded ZIP archives in `build/cab-sources` before baking. [ambientCG license](https://docs.ambientcg.com/license/) The dashboard type and textures are baked by the scripts here. The installed DejaVu fonts are used only to render lettering into images at build-authoring time. Their font files are not distributed with the game.

To regenerate the model with Blender 4.3+, run from the repository root:

```sh
python3 tools/art/cab_textures.py build/cab-work
blender -b --factory-startup -t 4 -P tools/art/cab_mesh.py -- build/cab-work assets/3d/cab_night.glb
```

The first command requires Pillow and NumPy. The Godot project loads the checked-in GLB directly and does not require those tools at runtime or in APK CI.
