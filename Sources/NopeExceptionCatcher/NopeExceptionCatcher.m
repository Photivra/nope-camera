#import "NopeExceptionCatcher.h"

NSException * _Nullable NopeCatchException(void (NS_NOESCAPE ^block)(void)) {
    @try {
        block();
    } @catch (NSException *exception) {
        return exception;
    }
    return nil;
}
