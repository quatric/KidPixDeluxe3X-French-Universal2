# Kid Pix Deluxe 3X French Edition

This port is of Kid Pix Deluxe 3X French Edition 1.2.5 (`1.2.5 F`, `1.2.5f1`, `com.mackiev.kidpix.fr`), the
`KID PIX Deluxe 3X French Edition.dmg` on the MacKiev mirror. It is a separate version with its own build, bundle and data. It
starts from the English Deluxe 3X port (`KidPixDeluxe3X-Universal2`, 1.2.4, `docs/deluxe3x-edition.md`). The Kid Pix 3D ports
(English, Spanish Edition, UK Edition) are separate too.

| | Kid Pix Deluxe 3X (English) | French Edition |
|---|---|---|
| Version | 1.2.4 (`1.2.4f1`) | 1.2.5 (`1.2.5 F`, `1.2.5f1`) |
| Bundle id | `com.mackiev.kidpix` | `com.mackiev.kidpix.fr` |
| Strings | `English.lproj` | `French.lproj` |
| Libraries | `Libraries/<Backgrounds, Sounds, Stamps, Stickers, Toons>` | `Bibliothèques/<Décors, Sons, Tampons, Autocollants, Animations>` |
| Idea Machine | `Idea Machine` | `Boîte à idées` |
| User guide | `English.lproj/Kid Pix User Guide.pdf` | none |
| Read aloud | Text tray voice list, Timer "When Text Reading Finishes" | neither |
| Dialog button titles | drawn in the art | blank pills, the titles written by the program |

The executable is the same program (the same strings, a few hundred bytes apart). The library files keep their English names
(`Animals.klb`) inside the French folders; their shown names come from the French category lists.

## Getting the original

The disk image holds the Mill installer `Programme d'installation de Kid Pix Deluxe 3X.app` and the libraries in `Bibliothèques`.
The installer's application package (object `731C0608…`, 485 entries) is unpacked with `tools/millpack/zp_package.py`, and the
libraries are copied into the app as the installer's "Install CD Content" task does. `zp_tree.py` would also apply the "Smart
Application Icons Installation" task, whose icons (67 KB `Application.icns`) are the set for Mac OS X 10.2 only; on any later system
the app keeps its own (385 KB, the same as 1.2.4's), so the package is unpacked alone:

    W=kidpix3d-work/deluxe3x-fr
    mkdir -p $W/dl && curl -o $W/dl/KPD3X-FR.dmg "https://repo.mariocube.com/Software%20MacKiev/Kid%20Pix%20Deluxe%203X%20French/KID%20PIX%20Deluxe%203X%20French%20Edition.dmg"
    hdiutil attach -readonly -nobrowse -mountpoint $W/mnt $W/dl/KPD3X-FR.dmg
    I="$W/mnt/Programme d'installation de Kid Pix Deluxe 3X.app/Contents/Resources"
    clang -framework Foundation -lz tools/millpack/zplist_json.m -o build/zplist_json
    build/zplist_json "$I/Archive.zplist" > build/zplist.json
    python3 -I tools/millpack/zp_package.py build/zplist.json "$I/Archive.zp" $W/payload 731C0608-8529-4AF2-839D-97B68DCF50E8=App
    ditto $W/payload/App "$W/orig/Kid Pix Deluxe 3X.app"
    ditto "$W/mnt/Bibliothèques" "$W/orig/Kid Pix Deluxe 3X.app/Contents/Resources/Bibliothèques"

`tools/mkbundle.sh` and `tools/test_all.sh` expect it at `kidpix3d-work/deluxe3x-fr/orig` beside the repository (`ORIG`,
`KP3D_ORIG`). The installer also puts twelve sample QuickTime movies (Bateaux, Chevaux, Vagues…) in the shared
`Kid Pix Deluxe 3X/Films QuickTime` folder, the default place for Import > Un film; the port does not use them.

## The data against 3X 1.2.4

The tool data is 1.2.4's. These archives differ in their art only: AutoHelp, EaselHelp, Picker, PickerHelp, PickerUndo,
RPickBgSndDlg, Splash, StampEd, StartupMovie, Thumbinf, TransitionSounds, Cyclic, Icons. The layout changes the port follows:

- **The dialogs' buttons.** The French cels are blank pills, 105 wide where 1.2.4's are 83 (their registration points move with them).
  The original writes each title from `Localizable.strings`' upper-case keys (`CANCEL` → `ANNULER`, `DONE` → `FINI`, `PREVIEW` → `APERÇU`).
  `KPEaselView` does the same when a dialog is built: a button whose art has a blank middle gets its title in the dialogs' font
  (`Dialog.DefaultTextFont`, Arial Black), in the outline's colour at rest and white or dark blue on the pressed fills. Pronounce's
  1395 is DONE; Choose a Sound (RPickBgSndDlg) keeps 1.2.4's art with its English titles, as the original does.
- **TimerSettings.** No "Lorsque la lecture du texte est terminée" option: MBTN 1889 has no 1411. Its art (17023 to 17026) is still in
  the archive and is kept out of the picture. The options sit 28 lower, so the seconds field follows script 17006.
- **RPickBgColorDlg.** Script 7734, the whole panel again, leaves out the title. The panel is drawn from 7700, which has it.
- **RDlgLogin.** The name box and the list are 42 wider (scripts 7603 and 7644 place the field and the list).
- **RPronounceDlg.** The two boxes are 10 further left (scripts 6517 and 6518 place the fields).
- **SlideShow (Options Audio).** The tick boxes are the left end of 1415 and 1416 (this was wrong in the English 3X port too).
- **`Tools/Tp.MHK`.** The Text tray (MBTN 9383) has no read aloud: 231 (the voice list), 232 (Read) and the arrows 236 and 237 are
  gone, so the voice name is not drawn. In the Sounds tray (MBTN 678), 211 and 213 are pressed through regions 832 and 834.

## Text

- **Menus.** 3X's menu bar text is in `Localized.rsrc`, not in `Localizable.strings`. `KPLocalized` falls back to the edition's
  MENU resources for the shell's items that are the original's own (Fichier, Édition, Importer, Aide, Quitter, Enregistrer,
  Boîte à idées…, Texte…, Dis-le ainsi…, Annuler), read when the app starts. The shell's own items, which the original does not
  have, have French titles in `KPShellTexts` (`src/App/KPPaths.m`).
- **Transitions.** The transition menu and the preferences pop-up take the names from the edition's STRL 7500 (`Data/Soundfx/`
  `TransitionSounds.MHK`), so they are French; the shell's three extra transitions have French names in `KPShellTexts`.
- **Help.** Without a user guide, the Help menu has no Kid Pix User Guide item.

## Known

- The Preferences window's labels are the shell's English ones. The original's are in `PlugIns/KPXPrefPanel.bundle`
  (`French.lproj/Preferences.strings`).
- No function map from 1.2.4 to the French executable has been made; they are the same program.
- The registration, CD install and update windows are not ported.
