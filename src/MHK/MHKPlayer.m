#import "MHKPlayer.h"
#import "MHKImage.h"
#import <Foundation/Foundation.h>

struct MHKPlayer {
    MHKScript *script;
    CGImageRef *cels;
    size_t celCount;
    int16_t *hotX, *hotY; // per cel, from the 'REGS' resources
    uint32_t *frameStarts; // index into script->commands of each frame's first command
    uint32_t frameCount;
    uint32_t tempo;
    uint32_t soundFrame, soundArg;   // the first sound op (3): the frame it sits in and its argument
    int hasSound;
    uint32_t *delays;      // per frame, the milliseconds it stays: the op 4 value in force when its frame end is reached (100 before any)
    uint32_t *cueFrames;   // every sound op: the frame it starts with and its tWAV (argument + the script's cel set word)
    uint16_t *cueSounds;
    uint32_t cueCount;
    BOOL sequential;       // cel references name the library, not a cel: the n-th reference is cel n
    uint32_t *celOrdinals; // per command, how many cel references come before it
};

static int16_t signedWord(const uint8_t *p) { return (int16_t)(p[0] << 8 | p[1]); }

// The hot spots of a cel set are the 'REGS' resource with the set's id (x of
// each cel) and the one after it (y of each cel); sets without them use 0, 0.
static void loadRegistration(MHKArchive *archive, uint16_t set, MHKPlayer *p)
{
    uint32_t tag = MHK_TYPE('R', 'E', 'G', 'S');
    size_t length;
    const uint8_t *xs = MHKArchiveResourceData(archive, tag, set, &length);
    // some sets carry one leading word before the cels' values (13 cels, 14 words). Kid Pix Deluxe 3X's console (Data/Easel.MHK, set 1000)
    // has it too but stops short of its last cels (244 cels, 240 words, the values at 2.2.4's places), so a short list starting at 0 has it.
    size_t skip = length == (p->celCount + 1) * 2 || (xs && length < p->celCount * 2 && length >= 2 && signedWord(xs) == 0) ? 2 : 0;
    for (size_t i = 0; xs && i < p->celCount && skip + i * 2 + 1 < length; i++)
        p->hotX[i] = signedWord(xs + skip + i * 2);
    const uint8_t *ys = MHKArchiveResourceData(archive, tag, set + 1, &length);
    skip = length == (p->celCount + 1) * 2 || (ys && length < p->celCount * 2 && length >= 2 && signedWord(ys) == 0) ? 2 : 0;
    for (size_t i = 0; ys && i < p->celCount && skip + i * 2 + 1 < length; i++)
        p->hotY[i] = signedWord(ys + skip + i * 2);
}

MHKPlayer *MHKPlayerCreate(MHKArchive *archive, uint16_t scriptID)
{
    size_t length;
    const uint8_t *data = MHKArchiveResourceData(archive, MHK_TYPE('t', 'S', 'C', 'R'), scriptID, &length);
    MHKScript *script = data ? MHKScriptCreate(data, length) : NULL;
    if (!script)
        return NULL;
    // Scripts of the 3D scene libraries name cel set 1 in every script and use
    // 0x8001 for every cel; their cels are the 'tBMH' with the script's own id,
    // taken in order. Those archives have no 'REGS' hot spots. The firehose's spray
    // (Data/Eraser.MHK, script 3900) is the same with hot spots: it names a set
    // (3600) the archive does not hold, and its cels are those of set 3900.
    //
    // Kid Pix Deluxe 3X's start-up movie (Data/StartupMovie.MHK) also names a set (1000) its archive does not hold, but numbers its cels:
    // script 11000 uses cels 7 and 34 to 72, script 11001 (the children in the bubble) cels 8 to 25, all of them cels of the archive's one
    // set, tBMH 11000, placed by REGS 11000 and 11001. So a script that numbers its cels takes them by number, from its own set or else
    // from the archive's only one; the firehose's cels, numbered 1 to 14 in order, come out the same either way.
    uint32_t tBMH = MHK_TYPE('t', 'B', 'M', 'H');
    BOOL hasSet = MHKArchiveResourceData(archive, tBMH, script->celSet, NULL) != NULL;
    BOOL ownSet = MHKArchiveResourceData(archive, tBMH, scriptID, NULL) != NULL;
    BOOL numbered = NO;
    for (uint32_t i = 0; i < script->commandCount && !numbered; i++)
        if (script->commands[i].op == MHKScriptCommandCels)
            for (uint32_t k = 0; k < script->commands[i].itemCount; k++)
                if (script->cels[script->commands[i].firstItem + k].cel != 1) { numbered = YES; break; }
    BOOL sequential = (MHKArchiveResourceCount(archive, MHK_TYPE('R', 'E', 'G', 'S')) == 0 || !hasSet) && ownSet
        && !(numbered && !hasSet && MHKArchiveResourceCount(archive, MHK_TYPE('R', 'E', 'G', 'S')) > 0);
    uint16_t setID = sequential ? scriptID : hasSet ? script->celSet : ownSet ? scriptID : 0;
    if (!sequential && !hasSet && !ownSet && numbered && MHKArchiveResourceCount(archive, tBMH) == 1)
        MHKArchiveResourceIDs(archive, tBMH, &setID, 1);
    if (!setID) setID = script->celSet;
    size_t setLength;
    const uint8_t *set = MHKArchiveResourceData(archive, MHK_TYPE('t', 'B', 'M', 'H'), setID, &setLength);
    if (!set || setLength < 8) {
        MHKScriptFree(script);
        return NULL;
    }
    MHKPlayer *p = calloc(1, sizeof(*p));
    p->script = script;
    p->sequential = sequential;
    p->celCount = (size_t)(set[0] << 8 | set[1]);
    p->cels = calloc(p->celCount + 1, sizeof(CGImageRef));
    p->hotX = calloc(p->celCount + 1, sizeof(int16_t));
    p->hotY = calloc(p->celCount + 1, sizeof(int16_t));
    size_t paletteLength;
    const uint8_t *paletteData = MHKArchiveResourceData(archive, MHK_TYPE('t', 'P', 'A', 'L'), setID, &paletteLength);
    uint8_t palette[768];
    if (paletteData)
        MHKPaletteExpand(paletteData, paletteLength, palette);
    MHKImageCreateCels(set, setLength, paletteData ? palette : NULL, p->cels, p->celCount);
    loadRegistration(archive, setID, p);
    p->celOrdinals = calloc(script->commandCount + 1, sizeof(uint32_t));
    uint32_t ordinal = 0;
    for (uint32_t i = 0; i < script->commandCount; i++) {
        p->celOrdinals[i] = ordinal;
        if (script->commands[i].op == MHKScriptCommandCels)
            ordinal += script->commands[i].itemCount;
    }
    p->frameStarts = calloc(script->commandCount + 1, sizeof(uint32_t));
    p->delays = calloc(script->commandCount + 1, sizeof(uint32_t));
    p->cueFrames = calloc(script->commandCount + 1, sizeof(uint32_t));
    p->cueSounds = calloc(script->commandCount + 1, sizeof(uint16_t));
    // As the engine's sprite step (FUN_00161d4b) reads them: op 4 sets the sprite's delay in milliseconds (the clock is Microseconds / 1000,
    // FUN_0023e2ac), the sprite starting at 100 (FUN_00161700); op 3 plays tWAV argument + the script's second word (its cel set) on the channel
    // of its second argument, when the step reaches it, so in the frame that follows the last frame end.
    uint32_t start = 0, delay = 100;
    for (uint32_t i = 0; i < script->commandCount; i++) {
        if (script->commands[i].op == MHKScriptCommandFrame) {
            p->delays[p->frameCount] = delay;
            p->frameStarts[p->frameCount++] = start;
            start = i + 1;
        } else if (script->commands[i].op == 4 && script->commands[i].itemCount)
            p->tempo = delay = script->args[script->commands[i].firstItem];
        else if (script->commands[i].op == 3 && script->commands[i].itemCount) {
            uint32_t arg = script->args[script->commands[i].firstItem];
            if (!p->hasSound) {
                p->hasSound = 1;
                p->soundFrame = p->frameCount;
                p->soundArg = arg;
            }
            if ((uint16_t)(arg + script->celSet)) {      // a sound id of 0 plays nothing
                p->cueFrames[p->cueCount] = p->frameCount;
                p->cueSounds[p->cueCount++] = (uint16_t)(arg + script->celSet);
            }
        }
    }
    p->frameStarts[p->frameCount] = script->commandCount;
    return p;
}

void MHKPlayerFree(MHKPlayer *p)
{
    if (!p)
        return;
    for (size_t i = 0; i < p->celCount; i++)
        CGImageRelease(p->cels[i]);
    free(p->cels);
    free(p->hotX);
    free(p->hotY);
    free(p->frameStarts);
    free(p->celOrdinals);
    free(p->delays);
    free(p->cueFrames);
    free(p->cueSounds);
    MHKScriptFree(p->script);
    free(p);
}

CGSize MHKPlayerSize(const MHKPlayer *p)
{
    return CGSizeMake(p->script->right - p->script->left, p->script->bottom - p->script->top);
}

CGPoint MHKPlayerOrigin(const MHKPlayer *p)
{
    return CGPointMake(p->script->left, p->script->top);
}

uint32_t MHKPlayerFrameCount(const MHKPlayer *p)
{
    return p->frameCount;
}

int MHKPlayerSoundCue(const MHKPlayer *p, uint32_t *frame, uint32_t *arg)
{
    if (!p->hasSound) return 0;
    if (frame) *frame = p->soundFrame;
    if (arg) *arg = p->soundArg;
    return 1;
}

uint32_t MHKPlayerTempo(const MHKPlayer *p)
{
    return p->tempo;
}

uint32_t MHKPlayerFrameDelay(const MHKPlayer *p, uint32_t index)
{
    if (!p->frameCount) return 100;
    return p->delays[index < p->frameCount ? index : p->frameCount - 1];
}

uint32_t MHKPlayerSoundsAtFrame(const MHKPlayer *p, uint32_t frame, uint16_t *sounds, uint32_t capacity)
{
    uint32_t n = 0;
    for (uint32_t i = 0; i < p->cueCount; i++)
        if (p->cueFrames[i] == frame) {
            if (n < capacity) sounds[n] = p->cueSounds[i];
            n++;
        }
    return n;
}

uint16_t MHKPlayerSoundBase(const MHKPlayer *p)
{
    return p->script->celSet;
}

// The context has its origin at the lower left; the script's rectangle has its
// origin at the top left, so y is flipped.
void MHKPlayerDrawFrame(const MHKPlayer *p, uint32_t index, CGContextRef context)
{
    MHKPlayerDrawFrameAt(p, index, context, 0, 0, MHKPlayerSize(p).height);
}

static void DrawFrameLimited(const MHKPlayer *p, uint32_t index, CGContextRef context, CGFloat dx, CGFloat dy, CGFloat height, uint32_t perCommand);
static void DrawFrameRange(const MHKPlayer *p, uint32_t index, CGContextRef context, CGFloat dx, CGFloat dy, CGFloat height, uint32_t from, uint32_t perCommand);

void MHKPlayerDrawFrameBase(const MHKPlayer *p, uint32_t index, CGContextRef context, CGFloat height)
{
    DrawFrameLimited(p, index, context, 0, 0, height, 1);
}

void MHKPlayerDrawFrameMask(const MHKPlayer *p, uint32_t index, CGContextRef context, CGFloat height)
{
    DrawFrameRange(p, index, context, 0, 0, height, 1, 0xffffffff);
}

// The same with the script's top left at (dx, dy) from the top left of a context `height` high.
void MHKPlayerDrawFrameAt(const MHKPlayer *p, uint32_t index, CGContextRef context, CGFloat dx, CGFloat dy, CGFloat height)
{
    DrawFrameLimited(p, index, context, dx, dy, height, 0xffffffff);
}

static void DrawFrameLimited(const MHKPlayer *p, uint32_t index, CGContextRef context, CGFloat dx, CGFloat dy, CGFloat height, uint32_t perCommand)
{
    DrawFrameRange(p, index, context, dx, dy, height, 0, perCommand);
}

// The cels `from` to `from + perCommand - 1` of each cel command of the frame.
static void DrawFrameRange(const MHKPlayer *p, uint32_t index, CGContextRef context, CGFloat dx, CGFloat dy, CGFloat height, uint32_t from, uint32_t perCommand)
{
    if (index >= p->frameCount)
        return;
    CGSize size = CGSizeMake(0, height - dy);
    for (uint32_t c = p->frameStarts[index]; c < p->frameStarts[index + 1]; c++) {
        const MHKScriptCommand *command = &p->script->commands[c];
        if (command->op != MHKScriptCommandCels)
            continue;
        for (uint32_t k = from; k < command->itemCount && k - from < perCommand; k++) {
            const MHKScriptCel *ref = &p->script->cels[command->firstItem + k];
            uint32_t cel = p->sequential ? p->celOrdinals[c] + k + 1 : ref->cel;
            if (cel < 1 || cel > p->celCount || !p->cels[cel - 1])
                continue;
            CGImageRef image = p->cels[cel - 1];
            CGFloat w = (CGFloat)CGImageGetWidth(image), h = (CGFloat)CGImageGetHeight(image);
            CGFloat left = ref->x - p->hotX[cel - 1];
            CGFloat top = ref->y - p->hotY[cel - 1];
            CGContextDrawImage(context, CGRectMake(left + dx, size.height - top - h, w, h), image);
        }
    }
}

// The union of the frame's cels, from the script's top left (it can reach past the script's own rectangle).
CGRect MHKPlayerContentBounds(const MHKPlayer *p, uint32_t index)
{
    CGRect all = CGRectNull;
    if (index >= p->frameCount)
        return all;
    for (uint32_t c = p->frameStarts[index]; c < p->frameStarts[index + 1]; c++) {
        const MHKScriptCommand *command = &p->script->commands[c];
        if (command->op != MHKScriptCommandCels)
            continue;
        for (uint32_t k = 0; k < command->itemCount; k++) {
            const MHKScriptCel *ref = &p->script->cels[command->firstItem + k];
            uint32_t cel = p->sequential ? p->celOrdinals[c] + k + 1 : ref->cel;
            if (cel < 1 || cel > p->celCount || !p->cels[cel - 1])
                continue;
            all = CGRectUnion(all, CGRectMake(ref->x - p->hotX[cel - 1], ref->y - p->hotY[cel - 1], CGImageGetWidth(p->cels[cel - 1]), CGImageGetHeight(p->cels[cel - 1])));
        }
    }
    return all;
}
