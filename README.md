# Night Haul

A native Android vertical slice built with Godot 4.5.1 and GDScript. Drive a night haul down County Road 06 and reach the checkpoint before your windshield fails. At cruising speed the run lasts about four minutes.

## Install on Android

Open [Actions → Android APK](https://github.com/redlydi/Night-haul/actions/workflows/android.yml) and select a successful run. Under **Artifacts**, download **Night-Haul-Android**, unpack the ZIP and open **Night-Haul.apk**. GitHub may require you to sign in to download artifacts. Android may ask you to allow installs from the browser or file manager that opened the APK.

The APK is signed with a prototype debug key, requires Android 7.0 or later, supports arm64 and x86_64 and plays offline in landscape. The viewport adjusts to wider phones, and the controls stay inside the Android safe area. If Android rejects an update because it was signed with a different debug key, uninstall the previous prototype before installing. The build carries no save data. This APK is for sideloading, not for a Play Store submission.

## Drive

| Control | Touch | Keyboard |
| --- | --- | --- |
| Steer | Left or right at the bottom left | A / D or arrows |
| Accelerate | GAS | W or Up |
| Brake | BRAKE | Space, S or Down |
| Use wipers | WIPE | E |
| Start or resume | Center button | Enter |

You can steer while holding a pedal. The truck returns to cruise when you release the pedals. Parking does not advance the trip. Some creatures retreat when you brake early. Others track your lane and attack even if you stop. A fast hit cracks the glass, and wipers can dislodge a creature before it claws through. Switching away from the app pauses the run.

## Build and verify

Install Godot **4.5.1** and its official Android debug export template. Set `ANDROID_SDK_ROOT` to an SDK containing platform 35, platform tools and build tools 35.0.0. Set `JAVA_HOME` to a JDK (CI uses Java 17). Run `tools/build-android.sh` from this checkout. Set `GODOT_BIN` if the editor binary is named differently.

The script imports resources, runs the drive and scene integration checks, exports `build/android/Night-Haul.apk` then boots the extracted APK resources in isolation, checks the manifest and verifies the signature. GitHub Actions also installs the exported APK on an Android 15 emulator, starts a haul at 16:9 and 20:9, and uploads screenshots and logcat alongside the APK.

`game/drive.gd` owns trip and encounter state, `game/road.gd` draws the road in 2D perspective, and `game/night.gd` connects the model to input, sound and the cab. Art files are bundled PNGs and sound is bundled synthesized WAV audio. The cab and two creature poses were generated for the prototype and processed into sprites. No stock previews or network services are shipped.
