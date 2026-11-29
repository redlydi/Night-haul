# Night Haul

Night Haul is an offline Android road horror prototype in Godot 4.5.1. Drive County Road 06 from inside a worn truck cab, keep the windshield clear and reach the checkpoint. The crossing takes about four minutes at cruise speed. The route starts under a violet dusk and fades into a rain-dark night. Driving, weather and the original creatures are rendered in 3D.

## Install

Open [Actions → Android APK](https://github.com/redlydi/Night-haul/actions/workflows/android.yml), select a successful run and download **Night-Haul-Android** under **Artifacts**. Unpack the ZIP and open **Night-Haul.apk**. GitHub may require sign-in and Android may ask you to allow installs from the app that opened the APK.

The prototype supports Android 7.0 and later in landscape on arm64 and x86_64. The APK uses a prototype debug certificate. PR #1 builds require the original certificate for in-place updates. Builds on other refs can use a different debug key. A different key requires removing the previous installation. This package is for sideloading.

## Drive

Tap **ENTER CAB**, then tap the key icon at the upper left or the physical ignition key on the dashboard. The truck returns to cruise speed when the gas and brake are released. Thumb controls sit at the screen edges so you can steer and use a pedal at the same time. Drag anywhere away from the driving buttons to look around.

| Control | Touch | Keyboard |
| --- | --- | --- |
| Steer | Left / right | A / D or arrows |
| Accelerate / brake | Pedal icons along the lower right edge | W or Up / Space, S or Down |
| Look around | Drag inside the cabin | Drag with the mouse |
| Ignition | Key icon | I |
| Headlights | Headlight icon | F |
| Radio | Radio icon opens the receiver panel | R toggles power |
| Station / track / volume | Three rows in the receiver panel | Brackets / comma and period / minus and equals |
| Dome light | Cabin light icon | L |
| VHS | Cassette icon cycles OFF, SUBTLE and STRONG | V |
| Wipers | Wiper icon | E |
| Start or resume | Menu button | Enter |

Braking early can make an encounter retreat. A stalking creature can follow your lane and jump onto the windshield even after you stop. Use the wipers to dislodge it before it claws through. Closing or switching away from the app pauses the drive.

## The Last Transmission

Select **ENTER CAB** for the first story chapter, then start the engine. It takes about five minutes of active play. Stopping or retuning the radio leaves the chapter running. The spoken English transmissions have Russian subtitles. **FREE DRIVE** retains the original delivery and creature encounters.

## Radio and VHS

The single-player receiver ships with five offline stations. Wild Country plays at 96.7 FM, Midnight Blues at 88.3 FM, Highway Rock at 104.5 FM, Dispatch on CB Channel 19, and Unknown Signal at 66.6 FM. Open the radio panel to turn it on, tune either way, skip tracks or adjust volume. The receiver retains a playhead for each station during a run. Distance and rain change interference and how much treble gets through. To swap music, replace the stream references and labels in the station table in `game/3d/radio.gd`. [Recording sources and license](assets/3d/radio/CREDITS.md)

VHS defaults to SUBTLE. Tap the cassette icon in the upper right to cycle the modes. OFF bypasses the full-screen shader. STRONG increases tracking drift, grain, scanlines and color separation. The HUD is drawn after the effect and the selected mode is saved locally.

## Build and verify

Install Godot **4.5.1** and its Android debug export template. Set `ANDROID_SDK_ROOT` to an SDK with platform 35, platform tools and build tools 35.0.0. Set `JAVA_HOME` to your JDK (CI uses Java 17). Run `tools/build-android.sh`, setting `GODOT_BIN` if necessary. Output is `build/android/Night-Haul.apk`.

The build checks encounters, mobile controls and movement, boots the extracted APK without the source tree, and verifies the manifest and certificate. GitHub Actions also runs the APK on Android 15 at 16:9 and 20:9. It uploads screenshots and logcat with the result, plus views of the cab, mirrors, radio and VHS modes in desktop Compatibility.

`game/drive.gd` owns the trip and encounter rules. `game/3d/night3d.gd` connects the spatial scene to the simulation. The road streams nearby 68 m chunks. Its paved cross-section is 28.0 m throughout the route. Two 4.36 m marked lanes leave broad paved shoulders. Beyond the asphalt are gravel verges, drainage banks, signs and intermittent guardrails. Ground and rail collisions match the mesh, and the truck slows at the outer gravel or against the rail. Forest meshes use MultiMesh batching, distance-based LOD and culling. Two headlights, wet-pavement highlights, distance fog, low mist along the ditches and a cloud map all run in Compatibility. Ambient light and fog change with distance travelled, so every replay starts at dusk. All materials target Godot's Compatibility renderer. No network access is needed after installation.

The pavement, signs, cloud map and creature designs were authored for Night Haul. The wet forest floor uses albedo and normal maps adapted from Poly Haven's [Brown Mud Leaves 01](https://polyhaven.com/a/brown_mud_leaves_01) under [CC0](https://polyhaven.com/license). The undergrowth, mossy stones and fallen trunk also adapt Poly Haven CC0 models. [Undergrowth asset credits](tools/art/UNDERGROWTH.md) The pine and fir meshes are optimized derivatives of [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) and [Fir Tree 01](https://polyhaven.com/a/fir_tree_01), published by Poly Haven under [CC0](https://polyhaven.com/license). The Norway spruce adapts tevy's [Norway Spruce v1](https://tevy.dev/models/norway-spruce) under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

The roadside oaks come from the supplied `Night_Haul_Oak_Rainy_Forest_15m.glb`. `game/route_oaks.gd` places 14 landmarks along the route. The 21,840-triangle mesh switches to a 7,344-triangle mesh at 56 m. Both versions share the original bark, foliage and root artwork in mipmapped textures compressed for the desktop and Android renderers.

Cab geometry and PBR sources are documented in [Cab art](tools/art/CAB.md). The chapter’s three original voice clips use CMU Flite TTS and local radio processing. [Flite license](https://github.com/festvox/flite/blob/master/COPYING)
