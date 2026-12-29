/*
 * Jollys Loader - Root Hide
 * Comprehensive root detection bypass for Gilla
 */

'use strict';

Java.perform(function() {
    // File.exists - hide root binaries
    var File = Java.use("java.io.File");
    var rootPaths = [
        "/system/bin/su", "/system/xbin/su", "/sbin/su",
        "/data/local/bin/su", "/data/local/xbin/su",
        "/system/app/Superuser.apk", "/system/app/SuperSU",
        "/data/adb/magisk", "/data/adb/ksu",
        "/system/bin/magisk", "/system/xbin/magisk"
    ];

    File.exists.implementation = function() {
        var path = this.getAbsolutePath();
        for (var i = 0; i < rootPaths.length; i++) {
            if (path.indexOf(rootPaths[i]) !== -1) return false;
        }
        if (path.indexOf("frida") !== -1) return false;
        if (path.indexOf("magisk") !== -1) return false;
        return this.exists();
    };

    // Runtime.exec - block root detection commands
    var Runtime = Java.use("java.lang.Runtime");
    var blockedCmds = ["su", "which su", "type su", "busybox", "magisk"];

    Runtime.exec.overload("java.lang.String").implementation = function(cmd) {
        for (var i = 0; i < blockedCmds.length; i++) {
            if (cmd.indexOf(blockedCmds[i]) !== -1) {
                console.log("[JL] Blocked exec: " + cmd);
                throw Java.use("java.io.IOException").$new("Permission denied");
            }
        }
        return this.exec(cmd);
    };

    Runtime.exec.overload("[Ljava.lang.String;").implementation = function(cmds) {
        if (cmds && cmds.length > 0) {
            var cmd0 = cmds[0].toString();
            for (var i = 0; i < blockedCmds.length; i++) {
                if (cmd0.indexOf(blockedCmds[i]) !== -1) {
                    console.log("[JL] Blocked exec array: " + cmd0);
                    throw Java.use("java.io.IOException").$new("Permission denied");
                }
            }
        }
        return this.exec(cmds);
    };

    // Build properties spoof
    var Build = Java.use("android.os.Build");
    Build.TAGS.value = "release-keys";
    Build.TYPE.value = "user";

    // SystemProperties - hide debug/root indicators
    try {
        var SystemProperties = Java.use("android.os.SystemProperties");
        SystemProperties.get.overload("java.lang.String").implementation = function(key) {
            if (key === "ro.debuggable") return "0";
            if (key === "ro.secure") return "1";
            if (key === "ro.build.type") return "user";
            if (key === "ro.build.tags") return "release-keys";
            return this.get(key);
        };
        SystemProperties.get.overload("java.lang.String", "java.lang.String").implementation = function(key, def) {
            if (key === "ro.debuggable") return "0";
            if (key === "ro.secure") return "1";
            if (key === "ro.build.type") return "user";
            if (key === "ro.build.tags") return "release-keys";
            return this.get(key, def);
        };
    } catch (e) {}

    // PackageManager - hide root packages
    try {
        var PM = Java.use("android.app.ApplicationPackageManager");
        var rootPackages = [
            "com.topjohnwu.magisk", "me.weishu.kernelsu",
            "eu.chainfire.supersu", "com.koushikdutta.superuser",
            "com.noshufou.android.su", "com.thirdparty.superuser",
            "com.yellowes.su", "com.zachspong.temprootremovejb"
        ];

        PM.getPackageInfo.overload("java.lang.String", "int").implementation = function(pkg, flags) {
            for (var i = 0; i < rootPackages.length; i++) {
                if (pkg === rootPackages[i]) {
                    throw Java.use("android.content.pm.PackageManager$NameNotFoundException").$new(pkg);
                }
            }
            return this.getPackageInfo(pkg, flags);
        };
    } catch (e) {}

    // Debug detection
    try {
        var Debug = Java.use("android.os.Debug");
        Debug.isDebuggerConnected.implementation = function() { return false; };
    } catch (e) {}

    console.log("[JL] Root hide hooks installed");
});

console.log("[JL] Root hide loaded");
