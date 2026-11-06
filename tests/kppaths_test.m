// KPPaths: the original's KPD3.cfg directory variables, from a text cfg of the 2.2.4 form, the Spanish Edition's and the UK Edition's, and,
// when KP3D_ORIG names it, from a real edition's Resources folder (with its libraries installed): the UK Edition 2.2.2 here.
#import <Foundation/Foundation.h>
#import "../src/App/KPPaths.h"

static int fails;
#define CHECK(c) do { if (!(c)) { printf("FAIL line %d: %s\n", __LINE__, #c); fails++; } } while (0)

static NSString *makeEdition(NSString *root, NSString *lproj, NSString *cfgFolder, NSString *cfg)
{
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:root error:NULL];
    [fm createDirectoryAtPath:[root stringByAppendingPathComponent:lproj] withIntermediateDirectories:YES attributes:nil error:NULL];
    [@"\"a\" = \"b\";" writeToFile:[[root stringByAppendingPathComponent:lproj] stringByAppendingPathComponent:@"Localizable.strings"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    [cfg writeToFile:[[root stringByAppendingPathComponent:cfgFolder] stringByAppendingPathComponent:@"KPD3.cfg"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    return root;
}

static void checkExists(NSString *resources, NSString *relative)
{
    NSString *p = KPResourcePath(resources, relative);
    BOOL ok = [[NSFileManager defaultManager] fileExistsAtPath:p];
    if (!ok) { printf("FAIL missing %s -> %s\n", [relative UTF8String], [p UTF8String]); fails++; }
}

int main(void)
{
    @autoreleasepool {
        NSString *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent:@"kppaths_test"];
        // 2.2.4's form: localized data in en.lproj, the rest at the top.
        NSString *en = makeEdition([tmp stringByAppendingPathComponent:@"en"], @"en.lproj", @"en.lproj",
            @"[LoginlessDirectoryOrganization]\r\n"
            @"ApplicationResourcesPath\t= \"$(SYS_BUNDLE_RESORCES_PATH)/en.lproj\"\t\r\n"
            @"ApplicationNonLocalizedResourcesPath\t= \"$(SYS_BUNDLE_RESORCES_PATH)\"\r\n"
            @"DataPath = \"$(ApplicationResourcesPath)/Data\"\r\n"
            @"DataNonLocalizedPath = \"$(ApplicationNonLocalizedResourcesPath)/Data\"\r\n"
            @"\t; will be composed at runtime\r\n"
            @"CommonLibraryDirname = \"Libraries\"\r\n"
            @"InternalLibraryLocationPath = \"$(ApplicationResourcesPath)\"\r\n"
            @"CommonNonLocalizedToonsDirname = \"Toons\"\r\n"
            @"CommonToonsDirname = \"Toons\"\r\n"
            @"CommonIdeaGenDirname = \"Idea Machine\"\r\n"
            @"[DirectoryOrganization]\r\nDataPath = \"elsewhere\"\r\n");
        CHECK([KPResourcePath(en, @"en.lproj/Data/Easel.MHK") isEqualToString:[en stringByAppendingPathComponent:@"en.lproj/Data/Easel.MHK"]]);
        CHECK([KPResourcePath(en, @"Data/Tools/Brushes.MHK") isEqualToString:[en stringByAppendingPathComponent:@"Data/Tools/Brushes.MHK"]]);
        CHECK([KPResourcePath(en, @"en.lproj/KPD3.cfg") isEqualToString:[en stringByAppendingPathComponent:@"en.lproj/KPD3.cfg"]]);
        CHECK([KPResourcePath(en, @"en.lproj/Libraries/Toons") isEqualToString:[en stringByAppendingPathComponent:@"en.lproj/Libraries/Toons"]]);
        CHECK([KPResourcePath(en, @"en.lproj/Idea Machine") isEqualToString:[en stringByAppendingPathComponent:@"en.lproj/Idea Machine"]]);
        CHECK([KPResourcePath(en, @"en.lproj/BGCategories.plist") isEqualToString:[en stringByAppendingPathComponent:@"en.lproj/BGCategories.plist"]]);
        CHECK([KPLibraryKindDirname(en, @"Toons", YES) isEqualToString:@"Toons"]);
        CHECK([KPLibraryKindDirname(en, @"Stamps", YES) isEqualToString:@"Stamps"]);      // not in the cfg: the kind itself

        // The Spanish Edition's form: one language, everything at the top, Spanish folder names.
        NSString *es = makeEdition([tmp stringByAppendingPathComponent:@"es"], @"Spanish.lproj", @"",
            @";\n[LoginlessDirectoryOrganization]\n"
            @"ApplicationResourcesPath\t= \"$(SYS_BUNDLE_RESORCES_PATH)\"\t\n"
            @"DataPath\t\t\t\t\t= \"$(ApplicationResourcesPath)/Data\"\t\t\n"
            @"CommonLibraryDirname\t\t= \"Bibliotecas\"\n"
            @"InternalLibraryLocationPath\t\t= \"$(ApplicationResourcesPath)\"\n"
            @"CommonToonsDirname\t\t\t= \"Caricaturas\"\n"
            @"CommonStickersDirname\t\t= \"Calcomanías\"\n"
            @"CommonMoviesDirName         = \"Películas\"\n"
            @"CommonIdeaGenDirname\t\t= \"Máquina de Ideas\"\n");
        CHECK([KPLocalizedFolder(es) isEqualToString:[es stringByAppendingPathComponent:@"Spanish.lproj"]]);
        CHECK([KPResourcePath(es, @"en.lproj/KPD3.cfg") isEqualToString:[es stringByAppendingPathComponent:@"KPD3.cfg"]]);
        CHECK([KPResourcePath(es, @"en.lproj/Data/Easel.MHK") isEqualToString:[es stringByAppendingPathComponent:@"Data/Easel.MHK"]]);
        CHECK([KPResourcePath(es, @"Data/Tools/Brushes.MHK") isEqualToString:[es stringByAppendingPathComponent:@"Data/Tools/Brushes.MHK"]]);
        CHECK([KPResourcePath(es, @"en.lproj/Libraries/Toons") isEqualToString:[es stringByAppendingPathComponent:@"Bibliotecas/Caricaturas"]]);
        CHECK([KPResourcePath(es, @"en.lproj/Libraries/Toons/Fantasy.klb") isEqualToString:[es stringByAppendingPathComponent:@"Bibliotecas/Caricaturas/Fantasy.klb"]]);
        CHECK([KPResourcePath(es, @"en.lproj/Idea Machine") isEqualToString:[es stringByAppendingPathComponent:@"Máquina de Ideas"]]);
        CHECK([KPResourcePath(es, @"en.lproj/BGCategories.plist") isEqualToString:[es stringByAppendingPathComponent:@"Spanish.lproj/BGCategories.plist"]]);
        CHECK([KPLibraryKindDirname(es, @"Stickers", YES) isEqualToString:@"Calcomanías"]);   // no NonLocalized key: the localized name
        CHECK([KPLibraryKindDirname(es, @"Movies", NO) isEqualToString:@"Películas"]);
        CHECK([KPCfgPath(es, @"DataPath") isEqualToString:[es stringByAppendingPathComponent:@"Data"]]);
        CHECK(KPCfgPath(es, @"NoSuchKey") == nil);

        // The UK Edition's form: everything at the top as in the Spanish Edition, the English folder names, the strings in en_UK.lproj.
        NSString *uk = makeEdition([tmp stringByAppendingPathComponent:@"uk"], @"en_UK.lproj", @"",
            @";\n[LoginlessDirectoryOrganization]\n"
            @"ApplicationResourcesPath\t= \"$(SYS_BUNDLE_RESORCES_PATH)\"\t\n"
            @"DataPath\t\t\t\t\t= \"$(ApplicationResourcesPath)/Data\"\t\t\n"
            @"CommonLibraryDirname\t\t= \"Libraries\"\n"
            @"InternalLibraryLocationPath\t\t= \"$(ApplicationResourcesPath)\"\n"
            @"CommonToonsDirname\t\t\t= \"Toons\"\n"
            @"CommonIdeaGenDirname\t\t= \"Idea Machine\"\n");
        CHECK([KPLocalizedFolder(uk) isEqualToString:[uk stringByAppendingPathComponent:@"en_UK.lproj"]]);
        CHECK([KPResourcePath(uk, @"en.lproj/KPD3.cfg") isEqualToString:[uk stringByAppendingPathComponent:@"KPD3.cfg"]]);
        CHECK([KPResourcePath(uk, @"en.lproj/Data/Tools/Tp.MHK") isEqualToString:[uk stringByAppendingPathComponent:@"Data/Tools/Tp.MHK"]]);
        CHECK([KPResourcePath(uk, @"en.lproj/Libraries/Toons") isEqualToString:[uk stringByAppendingPathComponent:@"Libraries/Toons"]]);
        CHECK([KPResourcePath(uk, @"en.lproj/Idea Machine") isEqualToString:[uk stringByAppendingPathComponent:@"Idea Machine"]]);
        CHECK([KPResourcePath(uk, @"en.lproj/BGCategories.plist") isEqualToString:[uk stringByAppendingPathComponent:@"en_UK.lproj/BGCategories.plist"]]);

        // The real editions: every archive and list the port reads must resolve to a file (Kid Pix Deluxe 3X has no FramesCategories.plist).
        NSArray *files = @[@"en.lproj/KPD3.cfg", @"en.lproj/Data/Easel.MHK", @"en.lproj/Data/Picker.MHK", @"en.lproj/Data/Splash.MHK",
            @"en.lproj/Data/StartupMovie.MHK", @"en.lproj/Data/PickerUndo.MHK", @"en.lproj/Data/EaselHelp.MHK", @"en.lproj/Data/PickerHelp.MHK",
            @"en.lproj/Data/RDlgLogin.MHK", @"en.lproj/Data/TransSound.MHK", @"en.lproj/Data/Tools/Tp.MHK", @"en.lproj/Data/Tools/Icons.MHK",
            @"en.lproj/Data/Tools/Cyclic.MHK", @"en.lproj/Data/Tools/WackyBrushSounds.MHK", @"Data/Tools/Brushes.MHK", @"Data/Tools/TextureMaps.MHK",
            @"Data/Tools/Anims.MHK", @"Data/Tools/CutRgns.MHK", @"Data/StarySky.MHK", @"Data/GFXTransitions.MHK",
            @"Data/Soundfx/TransitionSounds.MHK", @"en.lproj/BGCategories.plist", @"en.lproj/Idea Machine",
            @"en.lproj/Libraries/Stamps"];      // the French edition has no Kid Pix User Guide.pdf
        int editions = 0;
        for (NSString *env in @[@"KP3D_ORIG"]) {
            const char *r = getenv([env UTF8String]);
            if (!r || ![[NSFileManager defaultManager] fileExistsAtPath:@(r)]) continue;
            NSString *res = [@(r) stringByStandardizingPath];
            for (NSString *f in files) checkExists(res, f);
            editions++;
        }
        [[NSFileManager defaultManager] removeItemAtPath:tmp error:NULL];
        printf("kppaths: %d failures (%d real Resources folders checked)\n", fails, editions);
    }
    return fails != 0;
}
