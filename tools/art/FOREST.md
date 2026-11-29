# Roadside conifers

The tall trees adapt Poly Haven's [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) and [Fir Tree 01](https://polyhaven.com/a/fir_tree_01). Rob Tuytel photographed the source material and Rico Cilliers modeled the assets. Poly Haven releases these assets under [CC0](https://polyhaven.com/license). The two fir silhouettes come from separate trees in the fir source scene.

The close meshes retain decimated source trunks, dead limbs, and living branches. Eight orthogonal depth slices carry color and alpha baked from the source needle geometry and diffuse maps. The three close meshes range from 1,928 to 3,017 triangles. Each version beyond 73 m uses two crossed slices of the complete tree, totaling four triangles. Outer rows use this cheaper mesh at all distances. Side-specific MultiMesh batches share the meshes and textures across streamed road chunks. The trees stop rendering at 185–200 m. Roadside grass uses an original solid-blade mesh and stops rendering at 70 m.

The close foliage atlases fit within 1024 × 1024 pixels. The distant maps fit within 512 × 512. All atlases have alpha-edge color bleed and generate mipmaps. Both furthest tree rows and young understory firs reuse the distant materials.
