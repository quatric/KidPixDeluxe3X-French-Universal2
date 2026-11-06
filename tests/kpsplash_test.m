// KPSplash: Splash.MHK's card plays its 72 frames and closes at the end.
#import "../src/App/KPPaths.h"
#import "../src/App/KPSplash.h"
static int fails;
#define CHECK(c, m) do { if (!(c)) { printf("FAIL %s\n", m); fails++; } } while (0)
int main(void)
{
    @autoreleasepool {
        [NSApplication sharedApplication];
        const char *res = getenv("KP3D_RESOURCES");
        if (!res) { puts("kpsplash: skipped (no KP3D_RESOURCES)"); return 0; }
        setenv("KP3D_NOSOUND", "1", 1);
        setenv("KP3D_NOSTARTUP", "1", 1);
        setenv("KP3D_NOSPEECH", "1", 1);
        KPSplash *s = [KPSplash splashWithResourcesPath:[NSString stringWithUTF8String:res]];
        CHECK(s != nil, "the card loads");
        CHECK(s.frameCount == 72, "72 frames");
        CHECK(NSEqualSizes(s.window.contentView.frame.size, NSMakeSize(1024, 768)), "1024 x 768");
        __block int closed = 0;
        s.completion = ^{ closed++; };
        [s show];
        for (int i = 0; i < 71; i++) [s stepFrame];
        CHECK(s.currentFrame == 71 && closed == 0, "the last frame is shown");
        [s stepFrame];
        CHECK(closed == 1, "it closes after the last frame");
        [s close];
        CHECK(closed == 1, "closing twice calls back once");
        CHECK([KPSplash splashWithResourcesPath:@"/nonexistent"] == nil, "no archive, no card");
        // the start-up movie after the card: Kid Pix Deluxe 3X's is the title picture patched by script 11000's 267 frames, then the window closes a second later
        unsetenv("KP3D_NOSTARTUP");
        KPSplash *m = [KPSplash splashWithResourcesPath:[NSString stringWithUTF8String:res]];
        __block int mclosed = 0;
        m.completion = ^{ mclosed++; };
        [m show];
        for (int i = 0; i < 71; i++) [m stepFrame];
        [m stepFrame];
        if ([[NSFileManager defaultManager] fileExistsAtPath:KPResourcePath([NSString stringWithUTF8String:res], @"en.lproj/Data/StartupMovie.MHK")]) {
            CHECK(mclosed == 0 && m.startupMovieTicks == 267, "the card hands over to the movie (267 ticks)");
            CGImageRef a = [m copyMovieImageAtTick:0], b = [m copyMovieImageAtTick:200];
            CHECK(a && b && CGImageGetWidth(b) == 1024 && CGImageGetHeight(b) == 768, "the stage is 1024 x 768");
            if (a) {      // the title picture is there from the first tick: the logo's purple monitor in the middle, not the bare sky
                uint8_t px[4] = {0};
                CGContextRef one = CGBitmapContextCreate(px, 1, 1, 8, 4, CGColorSpaceCreateDeviceRGB(), kCGImageAlphaPremultipliedLast);
                CGContextDrawImage(one, CGRectMake(-512, -384, 1024, 768), a);
                CGContextRelease(one);
                CHECK(px[0] + px[1] + px[2] > 120, "the movie starts on the title picture");
            }
            CGImageRelease(a); CGImageRelease(b);
            for (int i = 0; i < 278; i++) [m performSelector:@selector(stepMovie)];
            CHECK(mclosed == 1, "the movie closes after its last frame");
            // a click on the card goes to the movie, a second one on the movie closes
            KPSplash *k = [KPSplash splashWithResourcesPath:[NSString stringWithUTF8String:res]];
            __block int kclosed = 0;
            k.completion = ^{ kclosed++; };
            [k show];
            [k skip];
            CHECK(kclosed == 0 && k.startupMovieTicks == 267, "a click on the card starts the movie");
            [k skip];
            CHECK(kclosed == 1, "a click on the movie closes it");
        }
    }
    puts(fails ? "kpsplash FAILED" : "kpsplash: all passed");
    return fails != 0;
}
