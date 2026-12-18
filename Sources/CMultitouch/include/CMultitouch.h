#ifndef CMULTITOUCH_H
#define CMULTITOUCH_H

#include <stdint.h>

/// One finger, copied out of Apple's private MultitouchSupport frame.
typedef struct {
    int32_t identifier;
    int32_t state;      // 3 = touching down, 4 = touching; 5+ = lifting or gone
    float x;            // 0 = left, 1 = right
    float y;            // 0 = bottom, 1 = top
    float size;
} CTTouch;

typedef void (*CTFrameCallback)(uintptr_t device, const CTTouch *touches, int32_t count, double timestamp);

/// Start receiving frames from every trackpad (built-in, Magic Trackpad, Magic Mouse).
/// Returns the number of devices started, or -1 if MultitouchSupport could not be loaded.
/// The callback runs on a background thread owned by the framework.
int32_t CTStart(CTFrameCallback callback);

/// Stop every device started by CTStart.
void CTStop(void);

#endif
