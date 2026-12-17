#ifndef GDECRYPTED_IPA_BRIDGE_H
#define GDECRYPTED_IPA_BRIDGE_H
#include <stddef.h>
#include <stdint.h>

int GDecryptedPrepareIPA(char *source, char *destination, unsigned char *input, size_t length, unsigned char **output, size_t *outputLength);
int GDecryptedInspectIPA(char *url, char *bundle, unsigned char **output, size_t *outputLength);
void GDecryptedIPAFree(unsigned char *pointer, size_t length);
#endif
