# Night Haul

Night Haul is an offline Android road horror prototype in Godot 4.5.1. Drive County Road 06 from inside a worn truck cab, keep the windshield clear and reach the checkpoint. The crossing takes about four minutes at cruise speed. The route starts under a violet dusk and fades into a rain-dark night. Driving, weather and the original creatures are rendered in 3D.

## Install

Open [Actions → Android APK](https://github.com/redlydi/Night-haul/actions/workflows/android.yml), select a successful run and download **Night-Haul-Android** under **Artifacts**. Unpack the ZIP and open **Night-Haul.apk**. GitHub may require sign-in and Android may ask you to allow installs from the app that opened the APK.

The prototype supports Android 7.0 and later in landscape on arm64 and x86_64. The APK uses a prototype debug certificate. PR #1 builds require the original certificate for in-place updates. Builds on other refs can use a different debug key. A different key requires removing the previous installation. This package is for sideloading.

## Drive

Tap **ENTER CAB**, then tap the key marked **IGN** on the dashboard. The truck returns to cruise speed when the gas and brake are released. Thumb controls sit at the screen edges so you can steer and use a pedal at the same time. Drag anywhere away from the driving buttons to look around.

| Control | Touch | Keyboard |
| --- | --- | --- |
| Steer | Left / right | A / D or arrows |
| Accelerate / brake | GAS / BRAKE | W or Up / Space, S or Down |
| Look around | Drag inside the cabin | Drag with the mouse |
| Ignition | Key on the dash | I |
| Headlights | LAMPS on the dash | F |
| Radio | RADIO on the dash cycles two channels and off | R |
| Wipers | WIPER on the dash | E |
| Start or resume | Menu button | Enter |

Braking early can make an encounter retreat. A stalking creature can follow your lane and jump onto the windshield even after you stop. Use the wipers to dislodge it before it claws through. Closing or switching away from the app pauses the drive.

## Build and verify

Install Godot **4.5.1** and its Android debug export template. Set `ANDROID_SDK_ROOT` to an SDK with platform 35, platform tools and build tools 35.0.0. Set `JAVA_HOME` to your JDK (CI uses Java 17). Run `tools/build-android.sh`, setting `GODOT_BIN` if necessary. Output is `build/android/Night-Haul.apk`.

The build checks encounters, mobile controls and movement, boots the extracted APK without the source tree, and verifies the manifest and certificate. GitHub Actions also runs the APK on Android 15 at 16:9 and 20:9. It uploads screenshots and logcat with the result, plus matching dusk and night views from the cab rendered by the desktop Compatibility renderer.

`game/drive.gd` owns the trip and encounter rules. `game/3d/night3d.gd` connects the spatial scene to the simulation. The road streams nearby mesh chunks. Its 13.8 m of crowned asphalt carries two lanes, continuous double yellow lines, white edge paint and paved shoulders. Forest geometry is grouped into MultiMeshes with distance-based LOD. The scene uses two unshadowed spotlights, distance fog and a sky shader with a baked cloud map. Ambient light and fog change with distance travelled, so every replay starts at dusk. All materials target Godot's Compatibility renderer. No network access is needed after installation.

The cab, road, signs, cloud texture, creature designs and audio were authored for Night Haul. The tree meshes and foliage are optimized derivatives of [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) and [Fir Tree 01](https://polyhaven.com/a/fir_tree_01), published by Poly Haven under [CC0](https://polyhaven.com/license).
