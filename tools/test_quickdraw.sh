#!/bin/sh
# Builds and runs every QuickDraw shim test as arm64 and x86_64.
cd "$(dirname "$0")/.." || exit 1
mkdir -p build
status=0
for t in qdrect qdregion qdpixmap qdgrafport qdgworld qdtext qdpicture qdevent qdwindow qdcontrol qdtextedit qdeventhandler qdresource qdfile qdgraphics; do
    clang -arch arm64 -arch x86_64 -Wall -o build/${t}_test tests/${t}_test.c src/QuickDraw/*.c src/MHK/MHK.c -lz \
        -framework CoreText -framework CoreGraphics -framework CoreFoundation -framework ImageIO || status=1
    for a in arm64 x86_64; do
        printf '%s %s: ' "$t" "$a"
        KP3D_ORIG="${KP3D_ORIG:-$(cd .. && pwd)/kidpix3d-work/deluxe3x-fr/orig/Kid Pix Deluxe 3X.app/Contents/Resources/}" arch -$a build/${t}_test || status=1
    done
done
exit $status
