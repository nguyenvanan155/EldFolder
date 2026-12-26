#import "FXLaunch.h"
#import <UIKit/UIKit.h>

// Only request explicit Apple identifiers. Do not enumerate applications.
@interface UIImage (FXAppleArtwork)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)identifier
                                                format:(NSInteger)format
                                                 scale:(CGFloat)scale;
@end

static NSData *FXIconSample(UIImage *image) {
    CGImageRef cg = image.CGImage;
    if (!cg || CGImageGetWidth(cg) < 60 || CGImageGetWidth(cg) != CGImageGetHeight(cg)) return nil;
    unsigned char pixels[16 * 16 * 4] = {0};
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(pixels,16,16,8,64,space,
                                             kCGBitmapByteOrder32Big | kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!ctx) return nil;
    CGContextSetInterpolationQuality(ctx,kCGInterpolationHigh);
    CGContextDrawImage(ctx,CGRectMake(0,0,16,16),cg);
    CGContextRelease(ctx);
    int low=255, high=0, count=0;
    for (NSInteger i=0; i<sizeof(pixels); i+=4) {
        if (pixels[i+3] < 80) continue;
        int y=(pixels[i]+pixels[i+1]*2+pixels[i+2])/4;
        low=MIN(low,y); high=MAX(high,y); count++;
    }
    if (count < 100 || high-low < 8) return nil;
    return [NSData dataWithBytes:pixels length:sizeof(pixels)];
}

UIImage *FXSystemIcon(NSString *identifier) {
    if (![identifier hasPrefix:@"com.apple."] || !NSThread.isMainThread) return nil;
    @try {
        if (![UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) return nil;
        UIImage *image = [UIImage _applicationIconImageForBundleIdentifier:identifier format:2 scale:3.0];
        NSData *signature = FXIconSample(image);
        if (!signature) return nil;
        // Some OS versions supply the same generic grid for unavailable artwork.
        static NSData *placeholder;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            @try {
                UIImage *empty = [UIImage _applicationIconImageForBundleIdentifier:@"local.folderx.missing-icon-reference" format:2 scale:3.0];
                placeholder = FXIconSample(empty);
            } @catch (NSException *ignored) {}
        });
        return [signature isEqualToData:placeholder] ? nil : image;
    } @catch (NSException *ignored) {
        return nil;
    }
}
