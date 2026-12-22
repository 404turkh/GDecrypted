#include "SAPGuestBridge.h"

#include "../../../NativeDevice/include/GDecryptedDevice.h"

#import "../../Device/GroupFairPlay.h"

char *GDLocalList(const char *request);
char *GDLocalInstall(const char *request, void (*progress)(void *, int32_t, uint64_t, uint64_t), void *context);
void GDLocalFree(char *reply);
