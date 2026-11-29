# Roadside undergrowth

The undergrowth models adapt the 1K glTF releases listed below. Poly Haven publishes all four assets under [CC0 1.0](https://polyhaven.com/license).

| Game asset | Poly Haven source | Adaptation |
| --- | --- | --- |
| `roadside_fern.glb` | [Fern 02](https://polyhaven.com/a/fern_02) by Rob Tuytel and Rico Cilliers. [Source glTF](https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/fern_02/fern_02_1k.gltf) · [Alpha map](https://dl.polyhaven.org/file/ph-assets/Models/png/1k/fern_02/fern_02_alpha_1k.png) | Fern A. Retains all 784 source triangles. |
| `woodland_shrub.glb` | [Shrub 02](https://polyhaven.com/a/shrub_02) by Rico Cilliers. [Source glTF](https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/shrub_02/shrub_02_1k.gltf) · [Alpha map](https://dl.polyhaven.org/file/ph-assets/Models/png/1k/shrub_02/shrub_02_alpha_1k.png) | Shrub B. Reduced from 5,242 to 1,310 triangles. |
| `mossy_stones.glb` | [Rock Moss Set 01](https://polyhaven.com/a/rock_moss_set_01) by Kless Gyzen. [Source glTF](https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/rock_moss_set_01/rock_moss_set_01_1k.gltf) | Rocks 03 and 04. Reduced to 549 and 635 triangles. Both reuse the same color and normal maps. |
| `fallen_trunk.glb` | [Dead Tree Trunk 02](https://polyhaven.com/a/dead_tree_trunk_02) photographed by Jenelle van Heerden and processed by Rico Cilliers. [Source glTF](https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/dead_tree_trunk_02/dead_tree_trunk_02_1k.gltf) | Reduced from 83,128 to 1,163 triangles. The model follows the local ground slope. |

The foliage combines the original diffuse and alpha maps into one masked texture per model. Rocks and wood retain their original color and tangent-space normal maps at up to 768 and 512 pixels respectively. All game textures generate mipmaps and use GPU compression for desktop and Android. Each mesh uses one material surface.

The route places repeatable fern colonies, shrubs, and scattered rocks and logs in streamed road chunks. Placement uses the road profile’s pavement edge and terrain heights. Each side batches props by mesh and culls them at 56–91 m from the batch centre. Ferns and rocks also use the importer’s screen-space mesh LOD. The props use the road's existing lights and fog.
