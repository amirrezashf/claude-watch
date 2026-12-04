/*
 * Read-only macOS Dynamic Store observer for Claude Watch Phase 10.
 *
 * It emits only the normalized token "network-event". It never prints or
 * persists changed keys, addresses, DNS servers, interface names, SSIDs, or
 * Dynamic Store values. It requires no entitlement, administrator privilege,
 * daemon, installation, or persistent state.
 */
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/IOMessage.h>
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <SystemConfiguration/SystemConfiguration.h>
#include <stdio.h>
#include <stdlib.h>

static void emit_event(const char *event) {
    if (fputs(event, stdout) < 0 || fputc('\n', stdout) == EOF ||
        fflush(stdout) != 0) {
        /* The parent has gone away; expose no network data. */
        _Exit(EXIT_FAILURE);
    }
}

static void lifecycle_changed(SCDynamicStoreRef store, CFArrayRef changed_keys,
                              void *info) {
    (void)store;
    (void)changed_keys;
    (void)info;

    emit_event("network-event");
}

static void power_changed(void *info, io_service_t service,
                          natural_t message_type, void *message_argument) {
    io_connect_t root_port = *(io_connect_t *)info;
    (void)service;

    switch (message_type) {
        case kIOMessageCanSystemSleep:
            IOAllowPowerChange(root_port, (long)message_argument);
            break;
        case kIOMessageSystemWillSleep:
            /* Invalidate before sleep, then acknowledge immediately. */
            emit_event("network-event");
            IOAllowPowerChange(root_port, (long)message_argument);
            break;
        case kIOMessageSystemHasPoweredOn:
            /* A distinct generic token lets Bash invalidate on every wake. */
            emit_event("resume-event");
            break;
        default:
            break;
    }
}

int main(void) {
    const void *keys_values[] = {
        CFSTR("State:/Network/Global/IPv4"),
        CFSTR("State:/Network/Global/IPv6"),
        CFSTR("State:/Network/Global/DNS")
    };
    const void *pattern_values[] = {
        CFSTR("^State:/Network/Interface/[^/]+/IPv4$"),
        CFSTR("^State:/Network/Interface/[^/]+/IPv6$"),
        CFSTR("^State:/Network/Interface/[^/]+/DNS$")
    };
    SCDynamicStoreContext context = {0, NULL, NULL, NULL, NULL};
    SCDynamicStoreRef store;
    CFArrayRef keys;
    CFArrayRef patterns;
    CFRunLoopSourceRef source;
    IONotificationPortRef power_port = NULL;
    io_object_t power_notifier = IO_OBJECT_NULL;
    io_connect_t root_port = IO_OBJECT_NULL;

    store = SCDynamicStoreCreate(NULL, CFSTR("ClaudeWatchLifecycle"),
                                 lifecycle_changed, &context);
    if (store == NULL) {
        return EXIT_FAILURE;
    }
    keys = CFArrayCreate(NULL, keys_values, 3, &kCFTypeArrayCallBacks);
    patterns = CFArrayCreate(NULL, pattern_values, 3, &kCFTypeArrayCallBacks);
    if (keys == NULL || patterns == NULL ||
        !SCDynamicStoreSetNotificationKeys(store, keys, patterns)) {
        if (patterns != NULL) CFRelease(patterns);
        if (keys != NULL) CFRelease(keys);
        CFRelease(store);
        return EXIT_FAILURE;
    }
    CFRelease(patterns);
    CFRelease(keys);

    source = SCDynamicStoreCreateRunLoopSource(NULL, store, 0);
    if (source == NULL) {
        CFRelease(store);
        return EXIT_FAILURE;
    }
    root_port = IORegisterForSystemPower(&root_port, &power_port, power_changed,
                                         &power_notifier);
    if (root_port == IO_OBJECT_NULL || power_port == NULL ||
        power_notifier == IO_OBJECT_NULL) {
        if (power_notifier != IO_OBJECT_NULL) {
            IODeregisterForSystemPower(&power_notifier);
        }
        if (power_port != NULL) {
            IONotificationPortDestroy(power_port);
        }
        if (root_port != IO_OBJECT_NULL) {
            IOServiceClose(root_port);
        }
        CFRelease(source);
        CFRelease(store);
        return EXIT_FAILURE;
    }
    CFRunLoopAddSource(CFRunLoopGetCurrent(), source, kCFRunLoopCommonModes);
    CFRunLoopAddSource(CFRunLoopGetCurrent(),
                       IONotificationPortGetRunLoopSource(power_port),
                       kCFRunLoopCommonModes);
    CFRunLoopRun();

    CFRunLoopRemoveSource(CFRunLoopGetCurrent(),
                          IONotificationPortGetRunLoopSource(power_port),
                          kCFRunLoopCommonModes);
    IODeregisterForSystemPower(&power_notifier);
    IONotificationPortDestroy(power_port);
    IOServiceClose(root_port);
    CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, kCFRunLoopCommonModes);
    CFRelease(source);
    CFRelease(store);
    return EXIT_SUCCESS;
}
