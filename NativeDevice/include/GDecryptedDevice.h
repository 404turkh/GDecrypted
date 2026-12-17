#pragma once
#include <stdint.h>
// Jobs own their workers. free cancels and releases the caller's reference;
// workers retain their own reference until all callbacks have stopped.
void *gdecrypted_device_start(const char *json);
char *gdecrypted_device_poll(void *job);
void gdecrypted_device_cancel(void *job);
void gdecrypted_device_free(void *job);
void gdecrypted_device_string_free(char *value);
