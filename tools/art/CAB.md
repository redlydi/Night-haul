# Night Haul cab

The static cab, controls, and all of the artwork inside the GLB were authored for this project. The dashboard type and textures are baked by the scripts here. The installed DejaVu fonts are used only to render lettering into images at build-authoring time. Their font files are not distributed with the game.

To regenerate the model with Blender 4.3+, run from the repository root:

```sh
python3 tools/art/cab_textures.py build/cab-work
blender -b --factory-startup -t 4 -P tools/art/cab_mesh.py -- build/cab-work assets/3d/cab_night.glb
```

The first command requires Pillow and NumPy. The Godot project loads the checked-in GLB directly and does not require those tools at runtime or in APK CI.
