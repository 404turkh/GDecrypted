#import <Foundation/Foundation.h>
void gdecrypted_group_reset(void);
void gdecrypted_group_cancel(void);
BOOL gdecrypted_group_decrypt(NSURL *source, NSURL *destination, BOOL *encrypted, NSError **error);
// Effective entitlements of this running, re-signed process, not just its profile.
NSArray<NSString *> * _Nullable gdecrypted_group_signed_groups(void);
