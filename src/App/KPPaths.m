#import "KPPaths.h"
#import <Foundation/Foundation.h>
#include "../Effects/KPConfig.h"

// What was read for one Resources folder: the cfg's directory section, unquoted, and the localized folder.
@interface KPPathsInfo : NSObject {
@public
    NSString *localized, *cfgFile;
    NSMutableDictionary *values;   // lower-cased key -> raw value
}
@end
@implementation KPPathsInfo
- (void)dealloc { [localized release]; [cfgFile release]; [values release]; [super dealloc]; }
@end

static NSMutableDictionary *gInfos;

void KPPathsReset(void)
{
    @synchronized ([KPPathsInfo class]) { [gInfos release]; gInfos = nil; }
}

static NSString *unquoted(const char *v)
{
    NSString *s = [NSString stringWithUTF8String:v] ?: [NSString stringWithCString:v encoding:NSMacOSRomanStringEncoding];
    s = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if ([s length] >= 2 && [s hasPrefix:@"\""]) {
        NSRange close = [s rangeOfString:@"\"" options:0 range:NSMakeRange(1, [s length] - 1)];
        if (close.location != NSNotFound) s = [s substringWithRange:NSMakeRange(1, close.location - 1)];
    }
    return s;
}

// The cfg's own keys of [LoginlessDirectoryOrganization] that the port asks for; KPConfig has no enumeration, so they are named.
static NSArray *directoryKeys(void)
{
    static NSArray *keys;
    if (!keys) keys = [@[@"Delimiter", @"LibraryExtension", @"ApplicationResourcesPath", @"ApplicationNonLocalizedResourcesPath",
        @"DataPath", @"DataNonLocalizedPath", @"GraphicsTransitionsPath", @"SoundTransitionsPath", @"SoundTransitionsFilePath",
        @"EaselDocumentsDirname", @"PickerDocumentsDirname", @"TemporarySlidesDirname", @"OpenIdeaMachinePath",
        @"CommonLibraryDirname", @"CommonNonLocalizedLibraryDirname", @"LibraryInsideAppSupportSubPath",
        @"InternalLibraryLocationPath", @"InternalLibraryNonLocalizedLocationPath", @"UserLibraryPath",
        @"CommonBackgroundsDirname", @"CommonSoundsDirname", @"CommonStampsDirname", @"CommonStickersDirname",
        @"CommonToonsDirname", @"CommonIdeaGenDirname", @"CommonMoviesDirName", @"CommonFramesDirName",
        @"CommonNonLocalizedBackgroundsDirname", @"CommonNonLocalizedSoundsDirname", @"CommonNonLocalizedStampsDirname",
        @"CommonNonLocalizedStickersDirname", @"CommonNonLocalizedToonsDirname", @"CommonNonLocalizedIdeaGenDirname",
        @"CommonNonLocalizedMoviesDirName", @"CommonNonLocalizedFramesDirName",
        @"UserBackgroundFile", @"UserSoundsFile", @"UserStampsFile", @"UserStickersFile", @"UserToonsFile", @"UserMoviesFile",
        @"UserFramesFile", @"UserBaseSupportPath", @"UserSupportPath", @"DirUsers"] retain];
    return keys;
}

static KPPathsInfo *infoFor(NSString *resources)
{
    if (!resources) return nil;
    @synchronized ([KPPathsInfo class]) {
        if (!gInfos) gInfos = [[NSMutableDictionary alloc] init];
        KPPathsInfo *info = gInfos[resources];
        if (info) return info;
        info = [[[KPPathsInfo alloc] init] autorelease];
        NSFileManager *fm = [NSFileManager defaultManager];
        // The localized folder: the known ones first, then any .lproj with the app's strings.
        NSMutableArray *candidates = [NSMutableArray arrayWithArray:@[@"en.lproj", @"English.lproj", @"en_UK.lproj", @"en_GB.lproj", @"Spanish.lproj", @"es.lproj", @"French.lproj", @"fr.lproj"]];
        for (NSString *name in [[fm contentsOfDirectoryAtPath:resources error:NULL] sortedArrayUsingSelector:@selector(compare:)])
            if ([[name pathExtension] isEqualToString:@"lproj"] && ![candidates containsObject:name]) [candidates addObject:name];
        for (NSString *name in candidates) {
            NSString *folder = [resources stringByAppendingPathComponent:name];
            if ([fm fileExistsAtPath:[folder stringByAppendingPathComponent:@"Localizable.strings"]]) { info->localized = [folder retain]; break; }
        }
        if (!info->localized) info->localized = [resources retain];
        NSString *cfg = [info->localized stringByAppendingPathComponent:@"KPD3.cfg"];
        if (![fm fileExistsAtPath:cfg]) cfg = [resources stringByAppendingPathComponent:@"KPD3.cfg"];
        info->cfgFile = [cfg retain];
        info->values = [[NSMutableDictionary alloc] init];
        KPConfig *config = KPConfigCreateWithFile([cfg fileSystemRepresentation]);
        if (config) {
            for (NSString *key in directoryKeys()) {
                const char *v = NULL;
                if (KPConfigGetString(config, "LoginlessDirectoryOrganization", [key UTF8String], &v) && v)
                    info->values[[key lowercaseString]] = unquoted(v);
            }
            KPConfigFree(config);
        }
        // The SYS_* names the original's path object fills in (FUN_0017a5f6).
        NSMutableDictionary *sys = info->values;
        sys[@"sys_bundle_resorces_path"] = resources;
        NSString *display = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleDisplayName"]
            ?: [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleName"] ?: @"Kid Pix 3D";
        sys[@"sys_bundle_display_name"] = display;
        sys[@"sys_root_path"] = @"/";
        sys[@"sys_users_path"] = @"/Users";
        sys[@"sys_home_path"] = NSHomeDirectory();
        struct { NSSearchPathDirectory d; NSSearchPathDomainMask m; NSString *k; } dirs[] = {
            {NSDocumentDirectory, NSUserDomainMask, @"sys_user_documents_path"},
            {NSApplicationSupportDirectory, NSLocalDomainMask, @"sys_local_application_support_path"},
            {NSApplicationSupportDirectory, NSUserDomainMask, @"sys_user_application_support_path"},
            {NSApplicationSupportDirectory, NSNetworkDomainMask, @"sys_network_application_support_path"},
            {NSPicturesDirectory, NSUserDomainMask, @"sys_user_pictures_path"},
            {NSMoviesDirectory, NSUserDomainMask, @"sys_user_movies_path"},
            {NSMusicDirectory, NSUserDomainMask, @"sys_user_sounds_path"},
        };
        for (size_t i = 0; i < sizeof dirs / sizeof *dirs; i++) {
            NSString *p = [NSSearchPathForDirectoriesInDomains(dirs[i].d, dirs[i].m, YES) firstObject];
            if (p) sys[dirs[i].k] = p;
        }
        sys[@"sys_tmp_folder_path"] = NSTemporaryDirectory();
        gInfos[resources] = info;
        return info;
    }
}

static NSString *expand(KPPathsInfo *info, NSString *value, int depth)
{
    if (!value || depth > 16) return nil;
    NSMutableString *out = [NSMutableString string];
    NSUInteger i = 0, n = [value length];
    while (i < n) {
        NSRange open = [value rangeOfString:@"$(" options:0 range:NSMakeRange(i, n - i)];
        if (open.location == NSNotFound) { [out appendString:[value substringFromIndex:i]]; break; }
        NSRange close = [value rangeOfString:@")" options:0 range:NSMakeRange(open.location, n - open.location)];
        if (close.location == NSNotFound) return nil;
        [out appendString:[value substringWithRange:NSMakeRange(i, open.location - i)]];
        NSString *name = [[value substringWithRange:NSMakeRange(open.location + 2, close.location - open.location - 2)] lowercaseString];
        NSString *sub = expand(info, info->values[name], depth + 1);
        if (!sub) return nil;
        [out appendString:sub];
        i = close.location + 1;
    }
    return out;
}

static NSString *cfgValue(KPPathsInfo *info, NSString *key)
{
    return expand(info, info->values[[key lowercaseString]], 0);
}

NSString *KPCfgPath(NSString *resources, NSString *key)
{
    KPPathsInfo *info = infoFor(resources);
    return info ? cfgValue(info, key) : nil;
}

NSString *KPConfigFilePath(NSString *resources)
{
    return infoFor(resources)->cfgFile;
}

NSString *KPLocalizedFolder(NSString *resources)
{
    return infoFor(resources)->localized ?: resources;
}

static NSString *kindKey(NSString *kind, BOOL nonLocalized)
{
    NSString *suffix = ([kind isEqualToString:@"Movies"] || [kind isEqualToString:@"Frames"]) ? @"DirName" : @"Dirname";
    return [NSString stringWithFormat:@"Common%@%@%@", nonLocalized ? @"NonLocalized" : @"", kind, suffix];
}

NSString *KPLibraryKindDirname(NSString *resources, NSString *kind, BOOL nonLocalized)
{
    KPPathsInfo *info = infoFor(resources);
    if (!info) return kind;
    NSString *name = nonLocalized ? cfgValue(info, kindKey(kind, YES)) : nil;
    if (![name length]) name = cfgValue(info, kindKey(kind, NO));
    return [name length] ? name : kind;
}

NSString *KPResourcePath(NSString *resources, NSString *relative)
{
    if (!resources) return relative;
    KPPathsInfo *info = infoFor(resources);
    NSString *fallback = [resources stringByAppendingPathComponent:relative];
    if (!info) return fallback;
    if ([relative isEqualToString:@"en.lproj/KPD3.cfg"]) return info->cfgFile;
    if ([relative hasPrefix:@"en.lproj/Data/"]) {
        NSString *data = cfgValue(info, @"DataPath");
        return data ? [data stringByAppendingPathComponent:[relative substringFromIndex:14]] : fallback;
    }
    if ([relative hasPrefix:@"Data/"]) {
        NSString *data = cfgValue(info, @"DataNonLocalizedPath");
        if (![data length]) data = cfgValue(info, @"DataPath");
        return data ? [data stringByAppendingPathComponent:[relative substringFromIndex:5]] : fallback;
    }
    if ([relative isEqualToString:@"en.lproj/Libraries"] || [relative hasPrefix:@"en.lproj/Libraries/"]) {
        NSString *base = cfgValue(info, @"InternalLibraryLocationPath"), *dir = cfgValue(info, @"CommonLibraryDirname");
        if (!base || !dir) return fallback;
        NSString *path = [base stringByAppendingPathComponent:dir];
        NSArray *rest = [[relative substringFromIndex:18] pathComponents];
        if ([rest count] && [rest[0] isEqualToString:@"/"]) rest = [rest subarrayWithRange:NSMakeRange(1, [rest count] - 1)];
        if ([rest count]) {
            path = [path stringByAppendingPathComponent:KPLibraryKindDirname(resources, rest[0], NO)];
            for (NSUInteger k = 1; k < [rest count]; k++) path = [path stringByAppendingPathComponent:rest[k]];
        }
        return path;
    }
    if ([relative isEqualToString:@"en.lproj/Idea Machine"]) {
        NSString *base = cfgValue(info, @"ApplicationResourcesPath"), *dir = cfgValue(info, @"CommonIdeaGenDirname");
        return base && dir ? [base stringByAppendingPathComponent:dir] : fallback;
    }
    if ([relative isEqualToString:@"en.lproj/Kid Pix User Guide.pdf"]) {
        NSString *guide = [info->localized stringByAppendingPathComponent:@"Kid Pix User Guide.pdf"];
        if ([[NSFileManager defaultManager] fileExistsAtPath:guide]) return guide;
        for (NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:info->localized error:NULL])
            if ([[[name pathExtension] lowercaseString] isEqualToString:@"pdf"]) return [info->localized stringByAppendingPathComponent:name];
        return fallback;
    }
    if ([relative hasPrefix:@"en.lproj/"]) return [info->localized stringByAppendingPathComponent:[relative substringFromIndex:9]];
    return fallback;
}

const char *KPResourceFSPath(const char *resources, const char *relative)
{
    if (!resources) return relative;
    return [KPResourcePath([NSString stringWithUTF8String:resources], [NSString stringWithUTF8String:relative]) fileSystemRepresentation];
}

// The text of the edition's MENU resources (the localized folder's Localized.rsrc, a resource file in its data fork), keyed by
// menu id * 100 + item (0: the menu's title), without the command codes the original appends after a backslash ("Quitter\107").
static NSDictionary *KPMenuTexts(NSString *rsrc)
{
    NSData *data = [NSData dataWithContentsOfFile:rsrc];
    const uint8_t *d = [data bytes];
    size_t n = [data length];
    if (n < 16) return nil;
#define BE16(p) ((uint32_t)(p)[0] << 8 | (p)[1])
#define BE32(p) ((uint32_t)(p)[0] << 24 | (uint32_t)(p)[1] << 16 | (uint32_t)(p)[2] << 8 | (p)[3])
    uint32_t dataOff = BE32(d), mapOff = BE32(d + 4), mapLen = BE32(d + 12);
    if ((size_t)mapOff + mapLen > n || mapLen < 30) return nil;
    const uint8_t *map = d + mapOff;
    uint32_t typeList = BE16(map + 24), types = BE16(map + typeList) + 1;
    NSMutableDictionary *texts = [NSMutableDictionary dictionary];
    for (uint32_t t = 0; t < types && typeList + 10 + 8 * t <= mapLen; t++) {
        const uint8_t *e = map + typeList + 2 + 8 * t;
        if (memcmp(e, "MENU", 4)) continue;
        uint32_t count = BE16(e + 4) + 1, refs = typeList + BE16(e + 6);
        for (uint32_t r = 0; r < count && refs + 12 * r + 12 <= mapLen; r++) {
            const uint8_t *ref = map + refs + 12 * r;
            int menu = (int16_t)BE16(ref);
            size_t at = (size_t)dataOff + (BE32(ref + 4) & 0xffffff);
            if (at + 4 > n) continue;
            size_t length = BE32(d + at), p = 14;
            const uint8_t *m = d + at + 4;
            if (at + 4 + length > n) continue;
            for (int item = 0; p < length && (item == 0 || m[p]); item++) {
                size_t len = m[p];
                if (p + 1 + len > length) break;
                NSString *text = [[[NSString alloc] initWithBytes:m + p + 1 length:len encoding:NSMacOSRomanStringEncoding] autorelease];
                NSRange slash = [text rangeOfString:@"\\"];
                if (slash.location != NSNotFound) text = [text substringToIndex:slash.location];
                texts[@(menu * 100 + item)] = text;
                p += 1 + len + (item ? 4 : 0);
            }
        }
    }
#undef BE16
#undef BE32
    return texts;
}

// The shell's menu titles that are the original's own items (Kid Pix Deluxe 3X's MENU 129 File, 130 Edit, 131 Import, 132 Toolbox,
// 135 Help, 202 the movie window's Edit): their text in the edition's language comes from its Localized.rsrc.
static const struct { const char *key; int menu, item; } KPMenuItems[] = {
    {"File", 129, 0}, {"Edit", 130, 0}, {"Import", 131, 0}, {"Help", 135, 0},
    {"Quit", 129, 19}, {"Save", 129, 6}, {"Idea Machine\u2026", 129, 4}, {"Undo", 202, 1},
    {"Alphabet Text\u2026", 132, 1}, {"Say It This Way\u2026", 132, 4}, {"Kid Pix User Guide", 135, 1},
};

// The shell's own items, which the original's menus do not have, in the languages of the editions ported (the localized folder's name).
static NSDictionary *KPShellTexts(NSString *folder)
{
    if ([folder isEqualToString:@"French.lproj"] || [folder isEqualToString:@"fr.lproj"])
        return @{
            @"Preferences\u2026": @"Pr\u00e9f\u00e9rences\u2026",
            @"Open Picture\u2026": @"Ouvrir un dessin\u2026",
            @"Save Picture\u2026": @"Enregistrer le dessin\u2026",
            @"Export With Toons\u2026": @"Exporter avec les animations\u2026",
            @"Add Page to Slide Show": @"Ajouter la page au diaporama",
            @"Save Slide Show\u2026": @"Enregistrer le diaporama\u2026",
            @"Open Slide Show\u2026": @"Ouvrir un diaporama\u2026",
            @"Export Slide Show Registry\u2026": @"Exporter le registre des diaporamas\u2026",
            @"Import Slide Show Registry\u2026": @"Importer un registre de diaporamas\u2026",
            @"Export Slide Show Movie\u2026": @"Exporter le diaporama en film\u2026",
            @"Slide Time\u2026": @"Dur\u00e9e de la diapositive\u2026",
            @"Show Slides\u2026": @"Afficher les diapositives\u2026",
            @"Replace Selected Slide": @"Remplacer la diapositive s\u00e9lectionn\u00e9e",
            @"Play Slide Show": @"Lire le diaporama",
            @"Slide Show Timer\u2026": @"Minuterie du diaporama\u2026",
            @"Slide Show Click to Advance": @"Avancer le diaporama d\u2019un clic",
            @"Slide Show Background Color\u2026": @"Couleur de fond du diaporama\u2026",
            @"Flatten\u2026": @"Aplanir\u2026",
            @"Stamp Editor\u2026": @"\u00c9diteur de tampons\u2026",
            @"Login\u2026": @"Connexion\u2026",
            @"Slide Show Options\u2026": @"Options du diaporama\u2026",
            @"Slide Show Transitions\u2026": @"Transitions du diaporama\u2026",
            @"Slide Show Transition": @"Transition du diaporama",
            @"Slide Show Transition Sound": @"Son de transition du diaporama",
            @"Transition's own": @"Celui de la transition",
            @"Reduced Size Exports": @"Exportations en taille r\u00e9duite",
            @"Export Movie to Music\u2026": @"Exporter le film vers Musique\u2026",
            @"Export Movie\u2026": @"Exporter un film\u2026",
            @"Choose Frame\u2026": @"Choisir un cadre\u2026",
            @"Import Picture\u2026": @"Importer une image\u2026",
            @"Import Background\u2026": @"Importer un d\u00e9cor\u2026",
            @"Record Video\u2026": @"Enregistrer une vid\u00e9o\u2026",
            @"Add Sound\u2026": @"Ajouter un son\u2026",
            @"Remove Last Sound": @"Supprimer le dernier son",
            @"Redo": @"R\u00e9tablir",
            @"Colors\u2026": @"Couleurs\u2026",
            @"Eye Dropper": @"Pipette",
            @"No Transition": @"Aucune transition",
            @"Random": @"Au hasard",
            @"Vanish": @"Disparition",
            @"Marching Ants": @"Pointill\u00e9s anim\u00e9s",
            @"Firecracker": @"P\u00e9tard",
        };
    return nil;
}

NSString *KPLocalized(NSString *key, NSString *fallback)
{
    static NSDictionary *strings, *menus, *shell;
    static BOOL read;
    if (!read) {
        read = YES;
        const char *env = getenv("KP3D_RESOURCES");
        NSString *res = env ? [NSString stringWithUTF8String:env] : [[NSBundle mainBundle] resourcePath];
        NSString *folder = res ? KPLocalizedFolder(res) : nil;
        if (folder) {
            strings = [[NSDictionary dictionaryWithContentsOfFile:[folder stringByAppendingPathComponent:@"Localizable.strings"]] retain];
            NSDictionary *texts = KPMenuTexts([folder stringByAppendingPathComponent:@"Localized.rsrc"]);
            NSMutableDictionary *byKey = [NSMutableDictionary dictionary];
            for (size_t k = 0; k < sizeof KPMenuItems / sizeof KPMenuItems[0]; k++) {
                NSString *text = texts[@(KPMenuItems[k].menu * 100 + KPMenuItems[k].item)];
                if ([text length]) byKey[[NSString stringWithUTF8String:KPMenuItems[k].key]] = text;
            }
            menus = [byKey copy];
            shell = [KPShellTexts([folder lastPathComponent]) retain];
        }
    }
    NSString *s = key ? strings[key] : nil;
    if (![s isKindOfClass:[NSString class]] || ![s length]) s = key ? menus[key] : nil;
    if (![s length]) s = key ? shell[key] : nil;
    return [s length] ? s : fallback;
}
