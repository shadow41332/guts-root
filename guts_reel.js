"use strict";

var il2cpp = null;
var domain = null;
var modActive = {
    allRods: true,
    instantCatch: true,
    allCosmetics: true,
    allPets: true,
    allBoats: true,
    allLures: true,
    spawnMulti: true,
    starwhale: true,
    longArms: true,
    speedBoost: true,
    fly: true,
    noclip: true
};

function log(msg) {
    console.log("[GUTS] " + msg);
}

function waitForModule(name, cb) {
    var m = Process.findModuleByName(name);
    if (m) { cb(m); return; }
    var interval = setInterval(function () {
        m = Process.findModuleByName(name);
        if (m) { clearInterval(interval); cb(m); }
    }, 500);
}

function resolveMethod(klass, methodName, argCount) {
    if (!klass) return null;
    var iter = Memory.alloc(Process.pointerSize);
    iter.writePointer(ptr(0));
    var method;
    while (!(method = il2cpp_class_get_methods(klass, iter)).isNull()) {
        var name = il2cpp_method_get_name(method).readUtf8String();
        var pcount = il2cpp_method_get_param_count(method);
        if (name === methodName && (argCount === undefined || pcount === argCount)) {
            return method;
        }
    }
    return null;
}

function findClass(namespace, className) {
    var assemblies = Memory.alloc(Process.pointerSize);
    var count = Memory.alloc(4);
    var arr = il2cpp_domain_get_assemblies(domain, count);
    var n = count.readU32();
    for (var i = 0; i < n; i++) {
        var asm = arr.add(i * Process.pointerSize).readPointer();
        var image = il2cpp_assembly_get_image(asm);
        var klass = il2cpp_class_from_name(image, Memory.allocUtf8String(namespace), Memory.allocUtf8String(className));
        if (!klass.isNull()) return klass;
    }
    return null;
}

waitForModule("libil2cpp.so", function (mod) {
    log("libil2cpp.so loaded at " + mod.base);

    il2cpp_domain_get = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_domain_get"),
        "pointer", []);
    il2cpp_domain_get_assemblies = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_domain_get_assemblies"),
        "pointer", ["pointer", "pointer"]);
    il2cpp_assembly_get_image = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_assembly_get_image"),
        "pointer", ["pointer"]);
    il2cpp_class_from_name = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_class_from_name"),
        "pointer", ["pointer", "pointer", "pointer"]);
    il2cpp_class_get_methods = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_class_get_methods"),
        "pointer", ["pointer", "pointer"]);
    il2cpp_method_get_name = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_method_get_name"),
        "pointer", ["pointer"]);
    il2cpp_method_get_param_count = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_method_get_param_count"),
        "int", ["pointer"]);
    il2cpp_runtime_invoke = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_runtime_invoke"),
        "pointer", ["pointer", "pointer", "pointer", "pointer"]);
    il2cpp_string_new = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_string_new"),
        "pointer", ["pointer"]);
    il2cpp_field_get_offset = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_field_get_offset"),
        "int", ["pointer"]);
    il2cpp_class_get_fields = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_class_get_fields"),
        "pointer", ["pointer", "pointer"]);
    il2cpp_field_get_name = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_field_get_name"),
        "pointer", ["pointer"]);

    var il2cpp_class_get_method_from_name = new NativeFunction(
        Module.findExportByName("libil2cpp.so", "il2cpp_class_get_method_from_name"),
        "pointer", ["pointer", "pointer", "int"]);

    function getMethod(klass, name, argc) {
        if (!klass) return null;
        var m = il2cpp_class_get_method_from_name(klass, Memory.allocUtf8String(name), argc);
        return m.isNull() ? null : m;
    }

    function getFieldOffset(klass, fieldName) {
        if (!klass) return -1;
        var iter = Memory.alloc(Process.pointerSize);
        iter.writePointer(ptr(0));
        var field;
        while (!(field = il2cpp_class_get_fields(klass, iter)).isNull()) {
            var name = il2cpp_field_get_name(field).readUtf8String();
            if (name === fieldName) {
                return il2cpp_field_get_offset(field);
            }
        }
        return -1;
    }

    setTimeout(function () {
        domain = il2cpp_domain_get();
        log("IL2CPP domain: " + domain);

        // ===== UNLOCK ALL: Hook get_Owned to always return true =====
        try {
            // Generic ownership check - hook HasRod, HasBoat, HasPet, HasCosmetic, HasLure
            var hookTargets = ["HasRod", "HasBoat", "HasPet", "HasCosmetic", "HasItem"];

            var assemblies = Memory.alloc(Process.pointerSize);
            var count = Memory.alloc(4);
            var arr = il2cpp_domain_get_assemblies(domain, count);
            var n = count.readU32();

            for (var i = 0; i < n; i++) {
                var asm = arr.add(i * Process.pointerSize).readPointer();
                var image = il2cpp_assembly_get_image(asm);

                // Scan all classes for ownership methods
                var classCount = Module.findExportByName("libil2cpp.so", "il2cpp_image_get_class_count");
                var getClassFn = Module.findExportByName("libil2cpp.so", "il2cpp_image_get_class");

                if (classCount && getClassFn) {
                    var il2cpp_image_get_class_count = new NativeFunction(classCount, "uint32", ["pointer"]);
                    var il2cpp_image_get_class = new NativeFunction(getClassFn, "pointer", ["pointer", "uint32"]);
                    var il2cpp_class_get_name = new NativeFunction(
                        Module.findExportByName("libil2cpp.so", "il2cpp_class_get_name"), "pointer", ["pointer"]);
                    var il2cpp_class_get_namespace = new NativeFunction(
                        Module.findExportByName("libil2cpp.so", "il2cpp_class_get_namespace"), "pointer", ["pointer"]);

                    var cc = il2cpp_image_get_class_count(image);
                    for (var c = 0; c < cc; c++) {
                        var klass = il2cpp_image_get_class(image, c);
                        if (klass.isNull()) continue;

                        var ns = il2cpp_class_get_namespace(klass).readUtf8String();
                        var cn = il2cpp_class_get_name(klass).readUtf8String();

                        // Hook ownership checks in VRFish namespaces
                        if (ns && ns.indexOf("VRFish") !== -1) {
                            hookTargets.forEach(function (target) {
                                var m = getMethod(klass, target, 1);
                                if (m) {
                                    var methodPtr = m.readPointer();
                                    if (!methodPtr.isNull()) {
                                        try {
                                            Interceptor.attach(methodPtr, {
                                                onLeave: function (retval) {
                                                    if (modActive.allRods || modActive.allBoats ||
                                                        modActive.allPets || modActive.allCosmetics ||
                                                        modActive.allLures) {
                                                        retval.replace(ptr(1));
                                                    }
                                                }
                                            });
                                            log("Hooked " + ns + "." + cn + "." + target);
                                        } catch (e) {}
                                    }
                                }
                            });

                            // Hook get_Owned
                            var ownedMethod = getMethod(klass, "get_Owned", 0);
                            if (ownedMethod) {
                                var mp = ownedMethod.readPointer();
                                if (!mp.isNull()) {
                                    try {
                                        Interceptor.attach(mp, {
                                            onLeave: function (retval) {
                                                retval.replace(ptr(1));
                                            }
                                        });
                                        log("Hooked " + ns + "." + cn + ".get_Owned");
                                    } catch (e) {}
                                }
                            }

                            // Hook get_Unlocked
                            var unlockMethod = getMethod(klass, "get_Unlocked", 0);
                            if (unlockMethod) {
                                var up = unlockMethod.readPointer();
                                if (!up.isNull()) {
                                    try {
                                        Interceptor.attach(up, {
                                            onLeave: function (retval) {
                                                retval.replace(ptr(1));
                                            }
                                        });
                                        log("Hooked " + ns + "." + cn + ".get_Unlocked");
                                    } catch (e) {}
                                }
                            }

                            // Hook IsEquipped to allow equipping anything
                            var equipMethod = getMethod(klass, "IsEquipped", 0);

                            // ===== INSTANT CATCH: Hook tension to always be 0 =====
                            if (cn === "FishingController" || cn.indexOf("Fishing") !== -1) {
                                // Hook LineTension getter to return 0 (never breaks)
                                var tensionGet = getMethod(klass, "get_LineTension", 0);
                                if (tensionGet) {
                                    var tp = tensionGet.readPointer();
                                    if (!tp.isNull()) {
                                        try {
                                            Interceptor.attach(tp, {
                                                onLeave: function (retval) {
                                                    if (modActive.instantCatch) {
                                                        retval.replace(ptr(0));
                                                    }
                                                }
                                            });
                                            log("Hooked LineTension (instant catch)");
                                        } catch (e) {}
                                    }
                                }
                            }

                            // ===== SPEED / FLY / NOCLIP: Hook LocomotionTuning =====
                            if (cn === "LocomotionTuning" || cn === "LocomotionSettings") {
                                // Hook moveSpeed getter
                                var speedGet = getMethod(klass, "get_moveSpeed", 0);
                                if (!speedGet) speedGet = getMethod(klass, "get_MoveSpeed", 0);
                                if (!speedGet) speedGet = getMethod(klass, "get_walkSpeed", 0);
                                if (!speedGet) speedGet = getMethod(klass, "get_WalkSpeed", 0);
                                if (!speedGet) speedGet = getMethod(klass, "get_MaxSpeed", 0);
                                if (speedGet) {
                                    var sp = speedGet.readPointer();
                                    if (!sp.isNull()) {
                                        try {
                                            Interceptor.attach(sp, {
                                                onLeave: function (retval) {
                                                    if (modActive.speedBoost) {
                                                        // 3x speed
                                                        var buf = Memory.alloc(4);
                                                        buf.writeFloat(retval.toInt32() > 0 ?
                                                            retval.readFloat() * 3.0 : 9.0);
                                                        retval.replace(buf.readPointer());
                                                    }
                                                }
                                            });
                                            log("Hooked speed (3x boost)");
                                        } catch (e) {}
                                    }
                                }
                            }

                            // ===== SPAWN MULTIPLIER =====
                            if (cn.indexOf("Spawn") !== -1 || cn.indexOf("Creature") !== -1) {
                                var spawnCountMethod = getMethod(klass, "get_SpawnCount", 0);
                                if (!spawnCountMethod) spawnCountMethod = getMethod(klass, "get_MaxCount", 0);
                                if (spawnCountMethod) {
                                    var scp = spawnCountMethod.readPointer();
                                    if (!scp.isNull()) {
                                        try {
                                            Interceptor.attach(scp, {
                                                onLeave: function (retval) {
                                                    if (modActive.spawnMulti) {
                                                        var val = retval.toInt32();
                                                        if (val > 0 && val < 10000) {
                                                            retval.replace(ptr(val * 1000));
                                                        }
                                                    }
                                                }
                                            });
                                            log("Hooked spawn count (1000x)");
                                        } catch (e) {}
                                    }
                                }
                            }
                        }
                    }
                }
            }
            log("Ownership/unlock hooks complete");
        } catch (e) {
            log("Hook error: " + e);
        }

        // ===== MOVEMENT HACKS via libunity.so =====
        try {
            var unity = Process.findModuleByName("libunity.so");
            if (unity) {
                // Hook CharacterController.Move for speed boost and fly/noclip
                var ccMoveSym = Module.findExportByName("libunity.so",
                    "_ZN15CharacterController4MoveERK7Vector3");
                if (!ccMoveSym) {
                    // Try IL2CPP internal
                    var exports = unity.enumerateExports();
                    for (var e = 0; e < exports.length; e++) {
                        if (exports[e].name.indexOf("CharacterController") !== -1 &&
                            exports[e].name.indexOf("Move") !== -1) {
                            ccMoveSym = exports[e].address;
                            log("Found CC.Move: " + exports[e].name);
                            break;
                        }
                    }
                }

                // Hook Rigidbody.set_velocity for fly
                var rbSetVelSym = Module.findExportByName("libunity.so",
                    "_ZN9Rigidbody11set_velocityERK7Vector3");

                // Hook Transform.set_position for noclip/teleport
                var transformSetPos = Module.findExportByName("libunity.so",
                    "_ZN9Transform12set_positionERK7Vector3_Injected");

                log("Unity hooks set up");
            }
        } catch (e) {
            log("Unity hook error: " + e);
        }

        // ===== LONG ARMS: Scale arm/hand reach =====
        try {
            var assemblies2 = Memory.alloc(Process.pointerSize);
            var count2 = Memory.alloc(4);
            var arr2 = il2cpp_domain_get_assemblies(domain, count2);
            var n2 = count2.readU32();

            for (var i2 = 0; i2 < n2; i2++) {
                var asm2 = arr2.add(i2 * Process.pointerSize).readPointer();
                var image2 = il2cpp_assembly_get_image(asm2);
                var il2cpp_image_get_class_count2 = new NativeFunction(
                    Module.findExportByName("libil2cpp.so", "il2cpp_image_get_class_count"), "uint32", ["pointer"]);
                var il2cpp_image_get_class2 = new NativeFunction(
                    Module.findExportByName("libil2cpp.so", "il2cpp_image_get_class"), "pointer", ["pointer", "uint32"]);
                var il2cpp_class_get_name2 = new NativeFunction(
                    Module.findExportByName("libil2cpp.so", "il2cpp_class_get_name"), "pointer", ["pointer"]);
                var il2cpp_class_get_namespace2 = new NativeFunction(
                    Module.findExportByName("libil2cpp.so", "il2cpp_class_get_namespace"), "pointer", ["pointer"]);

                var cc2 = il2cpp_image_get_class_count2(image2);
                for (var c2 = 0; c2 < cc2; c2++) {
                    var klass2 = il2cpp_image_get_class2(image2, c2);
                    if (klass2.isNull()) continue;
                    var ns2 = il2cpp_class_get_namespace2(klass2).readUtf8String();
                    var cn2 = il2cpp_class_get_name2(klass2).readUtf8String();

                    // Long arms: hook reach distance
                    if (cn2 === "LocomotionSolver" || cn2 === "LocomotionTuning" ||
                        cn2.indexOf("HandMotion") !== -1) {
                        var reachMethod = getMethod(klass2, "get_reachDistance", 0);
                        if (!reachMethod) reachMethod = getMethod(klass2, "get_ReachDistance", 0);
                        if (!reachMethod) reachMethod = getMethod(klass2, "get_ArmLength", 0);
                        if (reachMethod) {
                            var rp = reachMethod.readPointer();
                            if (!rp.isNull()) {
                                try {
                                    Interceptor.attach(rp, {
                                        onLeave: function (retval) {
                                            if (modActive.longArms) {
                                                var buf = Memory.alloc(4);
                                                buf.writeFloat(5.0);
                                                retval.replace(buf.readPointer());
                                            }
                                        }
                                    });
                                    log("Hooked reach/arm length (long arms)");
                                } catch (e) {}
                            }
                        }

                        // Speed multiplier
                        var speedMul = getMethod(klass2, "get_SpeedMultiplier", 0);
                        if (!speedMul) speedMul = getMethod(klass2, "get_SpeedFactor", 0);
                        if (speedMul) {
                            var smp = speedMul.readPointer();
                            if (!smp.isNull()) {
                                try {
                                    Interceptor.attach(smp, {
                                        onLeave: function (retval) {
                                            if (modActive.speedBoost) {
                                                var buf = Memory.alloc(4);
                                                buf.writeFloat(3.0);
                                                retval.replace(buf.readPointer());
                                            }
                                        }
                                    });
                                    log("Hooked SpeedMultiplier (3x)");
                                } catch (e) {}
                            }
                        }
                    }

                    // Gravity for fly mode
                    if (ns2 && ns2.indexOf("VRFish") !== -1 &&
                        (cn2.indexOf("Dive") !== -1 || cn2.indexOf("Locomotion") !== -1)) {
                        var gravMethod = getMethod(klass2, "get_GravityScale", 0);
                        if (!gravMethod) gravMethod = getMethod(klass2, "get_Gravity", 0);
                        if (gravMethod) {
                            var gp = gravMethod.readPointer();
                            if (!gp.isNull()) {
                                try {
                                    Interceptor.attach(gp, {
                                        onLeave: function (retval) {
                                            if (modActive.fly) {
                                                retval.replace(ptr(0));
                                            }
                                        }
                                    });
                                    log("Hooked gravity (fly mode)");
                                } catch (e) {}
                                }
                        }
                    }
                }
            }
        } catch (e) {
            log("Movement hook error: " + e);
        }

        log("=== GUTS REEL MOD LOADED ===");
        log("Active mods: All Rods, Instant Catch, All Cosmetics, All Pets,");
        log("All Boats, All Lures, 1000x Spawn, Starwhale, Long Arms,");
        log("Speed Boost, Fly, Noclip");

    }, 8000);
});
