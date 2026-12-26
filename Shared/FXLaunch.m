#import "FXLaunch.h"

// Unpublished LaunchServices interface. Do not link private frameworks or
// require additional privileges. If unavailable or refused, report failure.
@protocol FXWorkspace <NSObject>
+ (id<FXWorkspace>)defaultWorkspace;
- (BOOL)openApplicationWithBundleID:(NSString *)identifier;
@end

NSInteger FXRequestLaunch(NSString *identifier) {
    @try {
        if (!identifier.length || [identifier isEqualToString:NSBundle.mainBundle.bundleIdentifier]) return -1;
        Class<FXWorkspace> cls = (Class<FXWorkspace>)NSClassFromString(@"LSApplicationWorkspace");
        if (!cls || ![cls respondsToSelector:@selector(defaultWorkspace)]) return -2;
        id<FXWorkspace> workspace = [cls defaultWorkspace];
        if (![workspace respondsToSelector:@selector(openApplicationWithBundleID:)]) return -3;
        return [workspace openApplicationWithBundleID:identifier] ? 1 : 0;
    } @catch (NSException *exception) {
        return -4;
    }
}
