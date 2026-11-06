#import "KPPaths.h"
#import "KPLibraryPanelView.h"
#include "../QuickDraw/QDPixMap.h"
#import "../MHK/MHKPlayer.h"
#include "../Engine/RButton.h"

// A frame of a 'tSCR' script of the original's tool panel art (Tp.MHK) as an image, nil when it cannot be drawn.
static NSImage *KPChromeImage(MHKArchive *archive, uint16_t script)
{
    MHKPlayer *player = archive ? MHKPlayerCreate(archive, script) : NULL;
    if (!player) return nil;
    CGSize size = MHKPlayerSize(player);
    NSImage *result = nil;
    if (size.width >= 1 && size.height >= 1 && size.width < 2000 && size.height < 2000) {
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        CGContextRef context = CGBitmapContextCreate(NULL, (size_t)size.width, (size_t)size.height, 8, 0, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(space);
        MHKPlayerDrawFrame(player, 0, context);
        CGImageRef image = CGBitmapContextCreateImage(context);
        CGContextRelease(context);
        result = [[[NSImage alloc] initWithCGImage:image size:NSMakeSize(size.width, size.height)] autorelease];
        CGImageRelease(image);
    }
    MHKPlayerFree(player);
    return result;
}

enum { KPPanelWidth = 260, KPPanelHeight = 24 + 16 * 22, KPPanelOrigin = 40, KPHandleWidth = 42, KPHandleHeight = 45, KPHandleStep = 28 };

@implementation KPLibraryPanelView {
    RLibraryPanel *_panel;
    QDPixMap _pixels;
    QDGrafPort _port;
    void (^_choose)(int);
    NSImage *_bar, *_tabNormal[2], *_tabLocked[2];   // MBTN 18901 of Tp.MHK: the bar (tSCR 18289), the tabs (18290 and 18293, locked 18315 and 18316)
    int _width;                                        // the view's width: the panel and, with handles, their column
    BOOL _handles;
    RButton _handle[2];                                // the two tab handles as the original's RButtons: latch buttons whose states choose the art
    NSMutableDictionary *_art;                         // tSCR id -> image, for the handles' normal, pressed and locked pieces
    int _pressedHandle;
}

static void KPPanelChoose(void *user, int item)
{
    KPLibraryPanelView *view = (KPLibraryPanelView *)user;
    if (view->_choose) view->_choose(item);
}

- (instancetype)initWithList:(RLibraryList *)list categories:(const int *)categories tabTitles:(NSArray<NSString *> *)titles
                      onChoose:(void (^)(int))choose
{
    self = [super initWithFrame:NSMakeRect(0, 0, KPPanelWidth, KPPanelHeight)];
    if (!self) return nil;
    _choose = [choose copy];
    BOOL art = [self loadChrome];
    _handles = art && [titles count] == 2;   // the two-tab panels get the original's stacked handles at the right edge
    _width = KPPanelWidth + (_handles ? KPHandleWidth : 0);
    [self setFrameSize:NSMakeSize(_width, KPPanelHeight)];
    QDRect content, bounds;
    QDSetRect(&content, KPPanelOrigin, KPPanelOrigin, KPPanelOrigin + _width, KPPanelOrigin + KPPanelHeight);
    QDSetRect(&bounds, 0, 0, _width, KPPanelHeight);
    QDNewPixMap(&_pixels, &bounds);
    QDOpenPort(&_port, &_pixels);
    _panel = RLibraryPanelNewTabs(list, &content, "Library", categories, (int)[titles count], KPPanelChoose, self);   // one tab per title
    for (NSUInteger t = 0; t < [titles count]; t++)
        RLibraryPanelSetTabTitle(_panel, (int)t, [titles[t] UTF8String]);
    if (art) {
        if (_handles) {
            RLibraryPanelUseHandles(_panel, KPHandleWidth, KPHandleHeight, KPHandleStep);
            [self syncHandles];
        }
        else _panel->skipTabs = 1;
    }
    return self;
}

// The panels' own tab art: MBTN 18901 (`FUN_0018e764`) names tSCR 18289 for the bar and 18290 and 18315 for a tab (normal and locked).
// Needs the original's Tp.MHK (the app's Resources folder, or KP3D_RESOURCES); without it the tabs stay plain shapes.
- (BOOL)loadChrome
{
    NSMutableArray *folders = [NSMutableArray array];
    if ([[NSBundle mainBundle] resourcePath]) [folders addObject:[[NSBundle mainBundle] resourcePath]];
    if (getenv("KP3D_RESOURCES")) [folders addObject:[NSString stringWithUTF8String:getenv("KP3D_RESOURCES")]];
    for (NSString *folder in folders) {
        NSString *path = KPResourcePath(folder, @"en.lproj/Data/Tools/Tp.MHK");
        MHKArchive *archive = MHKArchiveOpen([path fileSystemRepresentation]);
        if (!archive) continue;
        _bar = [KPChromeImage(archive, 18289) retain];
        static const uint16_t normal[2] = {18290, 18293}, pressed[2] = {18291, 18294}, locked[2] = {18315, 18316};
        _art = [[NSMutableDictionary alloc] init];
        for (int t = 0; t < 2; t++) {
            _tabNormal[t] = [KPChromeImage(archive, normal[t]) retain];
            _tabLocked[t] = [KPChromeImage(archive, locked[t]) retain];
            NSImage *down = KPChromeImage(archive, pressed[t]);
            if (_tabNormal[t]) _art[@(normal[t])] = _tabNormal[t];
            if (_tabLocked[t]) _art[@(locked[t])] = _tabLocked[t];
            if (down) _art[@(pressed[t])] = down;
            // MBTN 18901 rows 1 and 2: normal, pressed, no on art, locked art: a latch button
            short ids[4] = {(short)normal[t], (short)pressed[t], 0, (short)locked[t]};
            RButtonInit(&_handle[t], RButtonKindPush);
            RButtonSetBitmaps(&_handle[t], ids);
        }
        _pressedHandle = -1;
        MHKArchiveClose(archive);
        if (_bar && _tabNormal[0] && _tabLocked[0] && _tabNormal[1] && _tabLocked[1]) return YES;
        [self releaseChrome];
    }
    return NO;
}

- (void)releaseChrome
{
    [_bar release]; _bar = nil;
    [_art release]; _art = nil;
    for (int t = 0; t < 2; t++) { [_tabNormal[t] release]; _tabNormal[t] = nil; [_tabLocked[t] release]; _tabLocked[t] = nil; }
}

- (BOOL)hasChrome { return _panel && _panel->skipTabs; }
- (BOOL)hasHandles { return _handles; }
- (int)handleState:(int)handle { return _handles && handle >= 0 && handle < 2 ? _handle[handle].state : -1; }

- (void)drawChrome
{
    NSDictionary *attributes = @{NSFontAttributeName: [NSFont systemFontOfSize:9], NSForegroundColorAttributeName: [NSColor blackColor]};
    if (_handles) {
        // the original's layout: handle 0 at the top of the right column, handle 1 28 pixels lower and over it; the locked piece sits
        // 3 (first) or 5 (second) pixels left of the normal one (the tSCR rectangles: 318 and 315, 318 and 313)
        for (int t = 0; t < 2; t++) {
            BOOL current = _panel->list->tab == t;
            NSImage *piece = _art[@(_handle[t].bitmap[_handle[t].state])] ?: (current ? _tabLocked[t] : _tabNormal[t]);
            NSSize ps = [piece size];
            NSRect r = NSMakeRect(_width - ps.width - (current ? (t ? 5 : 3) : 0), t * KPHandleStep, ps.width, ps.height);
            [piece drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
            NSString *title = [NSString stringWithUTF8String:_panel->tabTitles[t]];
            NSSize ts = [title sizeWithAttributes:attributes];
            [title drawAtPoint:NSMakePoint(NSMidX(r) - ts.width / 2, NSMidY(r) - ts.height / 2) withAttributes:attributes];
        }
        return;
    }
    int tabs = _panel->tabCount;
    NSRect strip = NSMakeRect(0, 0, _width, RLibraryPanelTabRows(tabs) * RLibraryPanelTabHeight);
    [_bar drawInRect:strip fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
    for (int t = 0; t < tabs; t++) {
        QDRect q;
        RLibraryPanelTabRect(tabs, _width, t, &q);
        NSRect r = NSMakeRect(q.left, q.top, q.right - q.left, q.bottom - q.top);
        NSImage *piece = _panel->list->tab == t ? _tabLocked[0] : _tabNormal[0];
        [piece drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
        NSString *title = [NSString stringWithUTF8String:_panel->tabTitles[t]];
        NSSize ts = [title sizeWithAttributes:attributes];
        [title drawAtPoint:NSMakePoint(NSMinX(r) + MAX(2, (r.size.width - ts.width) / 2), NSMinY(r) + (RLibraryPanelTabHeight - ts.height) / 2) withAttributes:attributes];
    }
}

- (void)dealloc
{
    [self releaseChrome];
    RLibraryPanelDispose(_panel);
    QDDisposePixMap(&_pixels);
    [_choose release];
    [super dealloc];
}

- (RLibraryPanel *)panel { return _panel; }
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }

- (void)drawRect:(NSRect)dirty
{
    RLibraryPanelDraw(_panel, &_port);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(_pixels.pixels, _width, KPPanelHeight, 8, _pixels.rowWords * 4, space, kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
    CGImageRef image = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    CGColorSpaceRelease(space);
    CGContextRef target = [[NSGraphicsContext currentContext] CGContext];
    CGContextSaveGState(target);
    CGContextTranslateCTM(target, 0, KPPanelHeight);   // the view is flipped, the image is not
    CGContextScaleCTM(target, 1, -1);
    CGContextDrawImage(target, CGRectMake(0, 0, _width, KPPanelHeight), image);
    CGContextRestoreGState(target);
    CGImageRelease(image);
    if (self.hasChrome) [self drawChrome];
}

// Keeps the handles' button states in step with the panel's tab: the current tab is locked (a click on a latch button), the other one
// lets go (the leave message), and a handle held down shows its pressed art.
- (void)syncHandles
{
    if (!_handles) return;
    for (int t = 0; t < 2; t++) {
        RButton *b = &_handle[t];
        if (_panel->list->tab == t && b->state != RButtonStateLocked) RButtonHandle(b, RButtonClick, false);
        else if (_panel->list->tab != t && b->state == RButtonStateLocked) RButtonHandle(b, RButtonLeave, false);
        else if (_panel->list->tab != t && _pressedHandle == t && b->state != RButtonStatePressed) RButtonHandle(b, RButtonPress, false);
        else if (_panel->list->tab != t && _pressedHandle != t && b->state == RButtonStatePressed) RButtonHandle(b, RButtonLeave, false);
    }
}

- (int)drainEvents
{
    int taken = 0;
    QDEventRecord e;
    while (QDGetNextEvent(QDEveryEvent, &e))
        if (RLibraryPanelHandleEvent(_panel, &e)) taken++;
    [self syncHandles];
    [self setNeedsDisplay:YES];
    return taken;
}

- (void)mouseDown:(NSEvent *)event
{
    NSPoint p = [self convertPoint:[event locationInWindow] fromView:nil];
    QDPoint where = {(int16_t)(p.y + KPPanelOrigin), (int16_t)(p.x + KPPanelOrigin)};
    _pressedHandle = -1;
    if (_handles)
        for (int t = 1; t >= 0; t--) {   // the second handle is over the first
            QDRect r;
            QDGetControlBounds(_panel->tabs[t], &r);
            if (p.x >= r.left && p.x < r.right && p.y >= r.top && p.y < r.bottom) { _pressedHandle = t; break; }
        }
    [self syncHandles];
    [self setNeedsDisplay:YES];   // the pressed art shows while the button is down
    QDPostEvent(QDMouseDown, 0, where, 0, (uint32_t)([event timestamp] * 60.0));
    [self drainEvents];
}

- (void)mouseUp:(NSEvent *)event
{
    _pressedHandle = -1;
    [self syncHandles];
    [self setNeedsDisplay:YES];
}

- (void)keyDown:(NSEvent *)event
{
    NSString *chars = [event characters];
    unichar k = [chars length] ? [chars characterAtIndex:0] : 0;
    uint32_t message = k == NSUpArrowFunctionKey ? 30 : k == NSDownArrowFunctionKey ? 31 : (k == '\r' || k == 3) ? 13 : 0;
    if (!message) { [super keyDown:event]; return; }
    QDPoint nowhere = {0, 0};
    QDPostEvent(QDKeyDown, message, nowhere, 0, (uint32_t)([event timestamp] * 60.0));
    [self drainEvents];
}

- (void)scrollWheel:(NSEvent *)event
{
    // the wheel is the scroll bar's arrow: a press on the bar's top or bottom end
    NSRect b = [self bounds];
    QDPoint where = {(int16_t)(KPPanelOrigin + ([event scrollingDeltaY] > 0 ? _panel->topOffset + 4 : b.size.height - 4)), (int16_t)(KPPanelOrigin + b.size.width - _panel->handleWidth - 8)};
    QDPostEvent(QDMouseDown, 0, where, 0, 0);
    [self drainEvents];
}

@end
