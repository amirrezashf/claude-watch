/*
 * Read-only macOS Dynamic Store observer for Claude Watch Phase 10.
 *
 * It emits only the normalized token "network-event". It never prints or
 * persists changed keys, addresses, DNS servers, interface names, SSIDs, or
 * Dynamic Store values. It requires no entitlement, administrator privilege,
 * daemon, installation, or persistent state.
 */
#include <CoreFoundation/CoreFoundation.h>
#include <SystemConfiguration/SystemConfiguration.h>
#include <stdio.h>
#include <stdlib.h>

static void lifecycle_changed(SCDynamicStoreRef store, CFArrayRef changed_keys,
                              void *info) {
    (void)store;
    (void)changed_keys;
    (void)info;

    if (fputs("network-event\n", stdout) < 0 || fflush(stdout) != 0) {
        /* The parent has gone away; exit without exposing any network data. */
        _Exit(EXIT_FAILURE);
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
    CFRunLoopAddSource(CFRunLoopGetCurrent(), source, kCFRunLoopCommonModes);
    CFRunLoopRun();

    CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, kCFRunLoopCommonModes);
    CFRelease(source);
    CFRelease(store);
    return EXIT_SUCCESS;
}
