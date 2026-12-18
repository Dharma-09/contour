#include "CMultitouch.h"

#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>

// Layout of MultitouchSupport's touch record, as used by open-source projects
// such as OpenMultitouchSupport. The framework is private, so it is loaded at
// run time and every symbol is checked.
typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, velocity; } MTVector;
typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    int32_t state;
    int32_t fingerID;
    int32_t handID;
    MTVector normalized;
    float zTotal;
    int32_t field9;
    float angle;
    float majorAxis;
    float minorAxis;
    MTVector absolute;
    int32_t field14;
    int32_t field15;
    float zDensity;
} MTTouch;

_Static_assert(sizeof(MTTouch) == 96, "MTTouch must match the framework's 96-byte record");

typedef void *MTDeviceRef;
typedef int (*MTContactCallback)(MTDeviceRef, MTTouch *, int32_t, double, int32_t);

static CFMutableArrayRef (*pCreateList)(void);
static void (*pRegister)(MTDeviceRef, MTContactCallback);
static void (*pUnregister)(MTDeviceRef, MTContactCallback);
static void (*pStart)(MTDeviceRef, int32_t);
static void (*pStop)(MTDeviceRef);

static CTFrameCallback gCallback;
static CFMutableArrayRef gDevices;

#define MAX_TOUCHES 20

static int contactCallback(MTDeviceRef device, MTTouch *touches, int32_t count, double timestamp, int32_t frame) {
    (void)frame;
    CTFrameCallback cb = gCallback;
    if (!cb) return 0;
    CTTouch out[MAX_TOUCHES];
    int32_t n = count < MAX_TOUCHES ? count : MAX_TOUCHES;
    for (int32_t i = 0; i < n; i++) {
        out[i].identifier = touches[i].identifier;
        out[i].state = touches[i].state;
        out[i].x = touches[i].normalized.position.x;
        out[i].y = touches[i].normalized.position.y;
        out[i].size = touches[i].zTotal;
    }
    cb((uintptr_t)device, out, n, timestamp);
    return 0;
}

static int loadFramework(void) {
    static int loaded = 0;
    if (loaded) return loaded;
    void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW);
    if (!h) { loaded = -1; return loaded; }
    pCreateList = dlsym(h, "MTDeviceCreateList");
    pRegister = dlsym(h, "MTRegisterContactFrameCallback");
    pUnregister = dlsym(h, "MTUnregisterContactFrameCallback");
    pStart = dlsym(h, "MTDeviceStart");
    pStop = dlsym(h, "MTDeviceStop");
    loaded = (pCreateList && pRegister && pStart && pStop) ? 1 : -1;
    return loaded;
}

int32_t CTStart(CTFrameCallback callback) {
    if (loadFramework() != 1) return -1;
    CTStop();
    gCallback = callback;
    gDevices = pCreateList();
    if (!gDevices) return 0;
    CFIndex n = CFArrayGetCount(gDevices);
    for (CFIndex i = 0; i < n; i++) {
        MTDeviceRef d = (MTDeviceRef)CFArrayGetValueAtIndex(gDevices, i);
        pRegister(d, contactCallback);
        pStart(d, 0);
    }
    return (int32_t)n;
}

void CTStop(void) {
    if (!gDevices) return;
    CFIndex n = CFArrayGetCount(gDevices);
    for (CFIndex i = 0; i < n; i++) {
        MTDeviceRef d = (MTDeviceRef)CFArrayGetValueAtIndex(gDevices, i);
        if (pUnregister) pUnregister(d, contactCallback);
        pStop(d);
    }
    CFRelease(gDevices);
    gDevices = NULL;
}
