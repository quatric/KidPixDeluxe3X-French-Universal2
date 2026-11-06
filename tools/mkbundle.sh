#!/bin/sh
# Assembles build/Kid Pix Deluxe 3X.app: the Universal 2 host, the ported frameworks
# and the original Kid Pix Deluxe 3X's Info.plist and resources (linked, not copied). ORIG is the app from
# the distributed zip, which carries its Libraries in Contents/Resources.
set -e
cd "$(dirname "$0")/.."
ORIG=${ORIG:-$(cd .. && pwd)/kidpix3d-work/deluxe3x-fr/orig/Kid Pix Deluxe 3X.app}
APP="build/Kid Pix Deluxe 3X.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks"
make >/dev/null
clang -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -fno-objc-arc -fobjc-exceptions -DGL_SILENCE_DEPRECATION -Wno-deprecated-declarations -Isrc/HSQTKit -framework Cocoa -framework VideoToolbox -framework QuartzCore -framework UniformTypeIdentifiers \
	-Fbuild/Frameworks -Wl,-rpath,@executable_path/../Frameworks \
	build/Frameworks/SMKFoundation.framework/Versions/A/SMKFoundation \
	build/Frameworks/SMKCheckForUpdates.framework/Versions/B/SMKCheckForUpdates \
	-lz -framework ImageIO -framework AVFoundation -framework AVKit -framework CoreMedia -framework CoreVideo -framework CoreText \
	-o "$APP/Contents/MacOS/Kid Pix Deluxe 3X" src/App/main.m src/App/KPCanvasView.m src/Effects/KPColorEffects.c src/Effects/KPWarpEffects.c src/Effects/KPConfig.c src/Effects/KPPads.c src/Effects/KPRealBrush.c src/Effects/KPBlurBrush.c src/Effects/KPSmearBrush.c src/Effects/KPExtrusionBrush.c src/Effects/KPGradient.c src/Effects/KPRainbow.c src/Effects/KPVoice.c src/Engine/RParticleSystem.c src/Engine/KPEnginePage.c src/Engine/RRealBrushTool.c src/Engine/RPadBrushTool.c src/Engine/RPixelFxTool.c src/Engine/RWarpTool.c src/Engine/RDragTool.c src/Engine/RTimerTool.c src/Engine/RPathTool.c src/Engine/RToolMgr.c src/Engine/RToolBase.c src/Engine/RLibraryList.c src/Engine/RStampSets.c src/Engine/RButton.c src/QuickDraw/*.c src/App/KPSoundPlayer.m src/App/KPPreferences.m src/App/KPVideoRecording.m src/App/KPHighlightButton.m src/App/KPSlideShowControls.m src/App/KPChooseFileDialog.m src/App/KPImportAccessory.m src/App/KPPanelAccessories.m src/App/KPFrameCollection.m src/App/KPControls.m src/App/KPMediaKit.m src/App/KPPrefPanel.m src/App/KPEaselView.m src/App/KPCursors.m src/App/KPSplash.m src/App/KPColorPicker.m src/App/KPAlert.m src/App/KPStampPaintView.m src/App/KPFontImageConsumer.m src/HSQTKit/QTCapture.m src/HSQTKit/QTMovie.m src/HSQTKit/QTMovieView.m src/HSQTKit/QTSampleBuffer.m src/HSQTKit/QTTime.m src/HSQTKit/QTTrack.m src/HSQTKit/QTVisualContext.m src/App/KPToolSound.m src/App/KPPaths.m src/QuickDraw/QDNav.m src/QuickDraw/QDMovie.m src/App/KPSlideShow.m src/App/KPSlideShowView.m src/App/KPSlideListView.m src/MHK/MHKWriter.c src/App/KPToonView.m src/App/KPTransition.m src/App/KPLibraryPanelView.m src/Engine/RLibraryPanel.c src/MHK/MHK.c src/MHK/MHKRegion.c src/MHK/MHKImage.m src/MHK/MHKScript.c src/MHK/MHKPlayer.m src/MHK/MHKMovie.m src/MHK/MHK3DA.m src/MHK/MHKSWF.m
for fv in SMKFoundation:A SMKCoreAdditions:D SMKCheckForUpdates:B; do
	f=${fv%:*}; v=${fv#*:}
	fw="$APP/Contents/Frameworks/$f.framework"
	mkdir -p "$fw/Versions/$v/Resources"
	cp "build/Frameworks/$f.framework/Versions/$v/$f" "$fw/Versions/$v/$f"
	# the layout codesign expects: Versions/Current, top-level links, Info.plist under Resources
	ln -s "$v" "$fw/Versions/Current"
	ln -s "Versions/Current/$f" "$fw/$f"
	ln -s "Versions/Current/Resources" "$fw/Resources"
	python3 -I - "$f" "$fw/Versions/$v/Resources/Info.plist" <<'P'
import plistlib,sys
n=sys.argv[1]
plistlib.dump({'CFBundleExecutable':n,'CFBundleIdentifier':'com.mackiev.'+n,'CFBundleName':n,'CFBundlePackageType':'FMWK','CFBundleVersion':'1','CFBundleShortVersionString':'1.0','CFBundleInfoDictionaryVersion':'6.0'},open(sys.argv[2],'wb'))
P
done
if [ -n "$STANDALONE" ]; then
	# a bundle that carries everything (resources, and the installer's libraries when LIBS is a folder)
	ditto "$ORIG/Contents/Resources" "$APP/Contents/Resources"
	[ -d "${LIBS:-}" ] && ditto "$LIBS" "$APP/Contents/Libraries"
else
	ln -s "$ORIG/Contents/Resources" "$APP/Contents/Resources"
	# the toons, stamps, frames and sounds are in Resources/Libraries (found through KPD3.cfg); LIBS adds a Contents/Libraries
	[ -d "${LIBS:-}" ] && ln -s "$LIBS" "$APP/Contents/Libraries"
fi
python3 -I - "$ORIG/Contents/Info.plist" "$APP/Contents/Info.plist" <<'P'
import plistlib,sys
p=plistlib.load(open(sys.argv[1],'rb'))
p['LSMinimumSystemVersion']='11.0'
p['CFBundleExecutable']='Kid Pix Deluxe 3X'   # the port's host, under the original's name
p['NSCameraUsageDescription']='Kid Pix uses the camera to record video.'
p['NSMicrophoneUsageDescription']='Kid Pix uses the microphone so the voice brushes can follow your voice and so you can record sounds.'
p.pop('NSPrincipalClass',None)
plistlib.dump(p,open(sys.argv[2],'wb'))
P
# only a standalone bundle can be sealed: the linked Resources point outside it
[ -n "$STANDALONE" ] && codesign --force --deep --sign - "$APP"
echo built "$APP"
