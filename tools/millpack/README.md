# Add-on pack installers

The add-on packs (Free Holiday Animation Pack, Free Valentine's Day Animation Pack, The Hebrew Alphabet Pack) are MacKiev "Mill"
installers. `Contents/Resources/Archive.zplist` is a zlib-compressed NSArchiver stream naming each file's install path and its
segments in `Archive.zp`; every segment is either a zlib stream or stored data, followed by a 9-byte trailer (a type byte, `ff`
compressed or `00` stored, the 4-byte uncompressed length and a 4-byte checksum).

    clang -framework Foundation -lz tools/millpack/zplist_dump.m -o build/zplist_dump
    build/zplist_dump <pack>.app/Contents/Resources/Archive.zplist > list.txt
    python3 -I tools/millpack/zp_extract.py <pack>.app/Contents/Resources/Archive.zp list.txt <out folder>

What they hold:
- The Hebrew Alphabet Pack: `Libraries/Stamps/Hebrew.klb` (37 tBMP stamps: the letters, the final forms and the vowel points).
  It goes in the game's `Contents/Libraries/Stamps/`, where it is the tenth stamp set.
- Free Valentine's Day Animation Pack: `Libraries/Toons/3D Holidays.klb` (44,866,487 bytes) and `English.lproj/ToonsCategories.plist`.
  Both are byte-identical to the files Kid Pix 3D 2.2.4 already ships.
- Free Holiday Animation Pack: an older `3D Holidays.klb` (22,351,198 bytes) that the Valentine's one replaces, and a category
  list with a "Frames" 3D category that has no library. Not installed.

A whole application (the UK Edition's `Kid Pix Installer.app`, or the Spanish Edition's `Instalador Kid Pix.app`) is one `YAPackTask` object whose file list is the bundle's
tree: directories, files (each fork's segments) and symlinks (`SymLinkData`). `zplist_json.m` dumps the list as JSON with every
attribute and the tasks (install subpath, source), and `zp_tree.py` rebuilds what each `YAPackTask` installs:

    clang -framework Foundation -lz tools/millpack/zplist_json.m -o build/zplist_json
    build/zplist_json <installer>.app/Contents/Resources/Archive.zplist > zplist.json
    python3 -I tools/millpack/zp_tree.py <installer>.app/Contents/Resources/Archive.zp zplist.json <out folder>

`zp_package.py` unpacks chosen packages whole, by their keys in `YAAllObjectsPropertiesKey`, without applying the tasks (the Kid Pix
Deluxe 3X French Edition's app is `731C0608-8529-4AF2-839D-97B68DCF50E8`; its icon task is for Mac OS X 10.2 only):

    python3 -I tools/millpack/zp_package.py zplist.json <installer>.app/Contents/Resources/Archive.zp <out folder> <key>=<name> ...
