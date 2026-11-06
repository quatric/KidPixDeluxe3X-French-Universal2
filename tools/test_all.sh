#!/bin/sh
# Builds and runs the whole port's tests: the C tests of the effects, engine and QuickDraw layers as arm64 and x86_64, the canvas test
# in its four modes (plain, with the original's resources, with KP3D_ENGINE=1, both) and, with BUNDLE=1, the built app's click test.
# KP3D_ORIG is the original Kid Pix Deluxe 3X's Resources folder with its Libraries (default: the one under kidpix3d-work/deluxe3x-fr).
# SKIP_C=1 leaves out the C tests (an hour of builds) when only the Objective-C shell changed.
cd "$(dirname "$0")/.." || exit 1
mkdir -p build
ORIG=${KP3D_ORIG:-$(cd .. && pwd)/kidpix3d-work/deluxe3x-fr/orig/Kid Pix Deluxe 3X.app/Contents/Resources}
fails=0
note() { printf '%s\n' "$*"; }

for f in tests/*_test.c; do
    [ -n "$SKIP_C" ] && break
    t=$(basename "$f" _test.c)
    case $t in mhk_*) continue ;; esac
    if ! clang -arch arm64 -arch x86_64 -O1 -Wall -o "build/${t}_all" "$f" src/Effects/*.c src/Engine/*.c src/QuickDraw/*.c src/MHK/MHK.c src/MHK/MHKWriter.c src/MHK/MHKRegion.c \
        -lz -framework CoreText -framework CoreGraphics -framework CoreFoundation -framework ImageIO 2>build/${t}_all.log; then
        note "BUILD FAIL $t (build/${t}_all.log)"; fails=$((fails + 1)); continue
    fi
    for a in arm64 x86_64; do
        if ! KP3D_ORIG="$ORIG/" arch -$a "build/${t}_all" >"build/${t}_$a.out" 2>&1; then note "FAIL $t $a"; fails=$((fails + 1)); fi
    done
    rm -f "build/${t}_all"
done

# the Objective-C shim tests (QuickTime movies over AVFoundation) as arm64 and x86_64
for t in kppaths qdmovie qdnav slideshow kppreferences kpvideorecording kphighlightbutton kpslideshowcontrols kpchoosefiledialog kpimportaccessory kppanelaccessories kpframecollection kpcontrols kpmediakit kpprefpanel kpfontimageconsumer kpeasel kpcursors kpsplash kpcolorpicker kpdialogs kpstamppaint kpalert mhkplayer; do
    if ! clang -arch arm64 -arch x86_64 -fno-objc-arc -O1 -Wall -o "build/${t}_all" "tests/${t}_test.m" src/QuickDraw/QDMovie.m src/QuickDraw/QDNav.m src/App/KPSlideShow.m src/App/KPSlideShowView.m src/App/KPSlideListView.m src/App/KPTransition.m src/App/KPPreferences.m src/App/KPVideoRecording.m src/App/KPHighlightButton.m src/App/KPSlideShowControls.m src/App/KPChooseFileDialog.m src/App/KPImportAccessory.m src/App/KPPanelAccessories.m src/App/KPFrameCollection.m src/App/KPControls.m src/App/KPMediaKit.m src/App/KPPrefPanel.m src/App/KPFontImageConsumer.m src/App/KPEaselView.m src/App/KPPaths.m src/Effects/KPConfig.c src/App/KPCursors.m src/App/KPSplash.m src/App/KPColorPicker.m src/App/KPStampPaintView.m src/App/KPAlert.m src/MHK/MHKPlayer.m src/HSQTKit/*.m -fobjc-exceptions -DGL_SILENCE_DEPRECATION -Isrc/HSQTKit -framework VideoToolbox -framework AVKit -framework QuartzCore -Wno-deprecated-declarations -Wno-implicit-enum-enum-cast -framework UniformTypeIdentifiers src/App/KPSoundPlayer.m src/MHK/MHKImage.m src/MHK/MHKScript.c src/QuickDraw/*.c src/MHK/MHK.c src/MHK/MHKWriter.c \
        -lz -framework Foundation -framework Cocoa -framework AVFoundation -framework CoreMedia -framework CoreVideo -framework CoreGraphics -framework CoreText -framework CoreFoundation -framework ImageIO 2>build/${t}_all.log; then
        note "BUILD FAIL $t (build/${t}_all.log)"; fails=$((fails + 1)); continue
    fi
    for a in arm64 x86_64; do
        if ! KP3D_RESOURCES="$ORIG" KP3D_ORIG="$ORIG" arch -$a "build/${t}_all" >"build/${t}_$a.out" 2>&1; then note "FAIL $t $a"; fails=$((fails + 1)); fi
    done
    rm -f "build/${t}_all"
done

# the original's Libraries folder (toons, stamps) for the canvas test's real toon: KP3D_LIBRARIES, else the installed app's
if [ -z "$KP3D_LIBRARIES" ] && [ -d "$ORIG/Libraries/Toons" ]; then
    KP3D_LIBRARIES="$ORIG/Libraries"
fi
export KP3D_LIBRARIES
clang -fno-objc-arc -framework Cocoa -framework ImageIO -framework AVFoundation -framework CoreMedia -framework CoreVideo -framework CoreText -lz \
    tests/canvas_test.m src/App/KPCanvasView.m src/Effects/*.c src/Engine/*.c src/QuickDraw/*.c src/App/KPToonView.m src/App/KPTransition.m \
    src/App/KPSoundPlayer.m src/App/KPPreferences.m src/App/KPToolSound.m src/App/KPPaths.m src/QuickDraw/QDMovie.m src/MHK/*.c src/MHK/*.m -o build/canvas_test 2>build/canvas_test.log || { note "BUILD FAIL canvas_test"; fails=$((fails + 1)); }
if [ -x build/canvas_test ]; then
    build/canvas_test >build/canvas_plain.out 2>&1 || { note "FAIL canvas plain"; fails=$((fails + 1)); }
    KP3D_ENGINE=1 build/canvas_test >build/canvas_engine.out 2>&1 || { note "FAIL canvas engine"; fails=$((fails + 1)); }
    if [ -d "$ORIG" ]; then
        KP3D_RESOURCES="$ORIG" build/canvas_test >build/canvas_res.out 2>&1 || { note "FAIL canvas resources"; fails=$((fails + 1)); }
        KP3D_RESOURCES="$ORIG" KP3D_ENGINE=1 build/canvas_test >build/canvas_res_engine.out 2>&1 || { note "FAIL canvas resources+engine"; fails=$((fails + 1)); }
    else
        note "skipped the resource modes: $ORIG not found"
    fi
fi

# BUNDLE=1 builds the app and runs its click test with and without KP3D_ENGINE=1. The click test needs the original's data (stamps, toons,
# movie), so it runs in a copy of the installed standalone app (KP3D_APP, default the fresh build/Kid Pix Deluxe 3X.app) whose binary
# is replaced by the fresh build; the installed app itself is not touched.
if [ -n "$BUNDLE" ]; then
    APP=${KP3D_APP:-build/Kid Pix Deluxe 3X.app}
    sh tools/mkbundle.sh >build/mkbundle.log 2>&1 || { note "BUILD FAIL bundle"; fails=$((fails + 1)); }
    if [ -d "$APP" ]; then
        rm -rf build/clicktest.app && ditto "$APP" build/clicktest.app
        rm -f "build/clicktest.app/Contents/MacOS/Kid Pix Deluxe 3X" && cp "build/Kid Pix Deluxe 3X.app/Contents/MacOS/Kid Pix Deluxe 3X" "build/clicktest.app/Contents/MacOS/Kid Pix Deluxe 3X"
        for e in "" 1; do
            out=$(KP3D_ENGINE=$e KP3D_CLICKTEST=1 timeout 180 "build/clicktest.app/Contents/MacOS/Kid Pix Deluxe 3X" 2>&1 | tail -1)
            case $out in *"0 problems"*) ;; *) note "FAIL click test (engine='$e'): $out"; fails=$((fails + 1)) ;; esac
        done
    else
        note "skipped the click test: $APP not found"
    fi
fi

if [ $fails -eq 0 ]; then note "everything passed"; else note "$fails failure(s)"; fi
exit $fails
