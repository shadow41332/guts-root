/*
 * Jollys Loader - App Safety Bypass
 * Hooks com.oculus.appsafety to prevent root/mod detection
 */

'use strict';

Java.perform(function() {
    try {
        var SuperUserSafetySignal = Java.use("com.oculus.appsafety.signals.SuperUserSafetySignal");

        if (SuperUserSafetySignal.checkPackages) {
            SuperUserSafetySignal.checkPackages.implementation = function() {
                var ArrayList = Java.use("java.util.ArrayList");
                return ArrayList.$new();
            };
            console.log("[JL] Hooked SuperUserSafetySignal.checkPackages");
        }

        if (SuperUserSafetySignal.checkBinaries) {
            SuperUserSafetySignal.checkBinaries.implementation = function() {
                var ArrayList = Java.use("java.util.ArrayList");
                return ArrayList.$new();
            };
            console.log("[JL] Hooked SuperUserSafetySignal.checkBinaries");
        }
    } catch (e) {
        console.log("[JL] AppSafety hook skipped: " + e.message);
    }

    // Additional safety signal hooks
    try {
        var classes = [
            "com.oculus.appsafety.signals.AdbEnabledSignal",
            "com.oculus.appsafety.signals.DeveloperModeSignal"
        ];
        classes.forEach(function(cls) {
            try {
                var C = Java.use(cls);
                C.check.implementation = function() {
                    return false;
                };
                console.log("[JL] Hooked " + cls);
            } catch (e) {}
        });
    } catch (e) {}
});

console.log("[JL] AppSafety bypass loaded");
