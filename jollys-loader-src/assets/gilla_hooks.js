/*
 * Jollys Loader - Gilla Hook Script
 * Null Meridian Interactive
 *
 * IL2CPP hooks for Gilla (com.playgilla.gilla)
 * Config driven via /data/local/tmp/jl_gilla_config.json
 */

'use strict';

const CONFIG_PATH = "/data/local/tmp/jl_gilla_config.json";
const CMD_PATH = "/data/local/tmp/jl_gilla_config_cmd.json";

var config = {
    STAFF_ROLE_SPOOF: true,
    UNLOCK_ALL_COSMETICS: true,
    FREE_SHOP: true,
    UNKILLABLE: true,
    BECOME_MONSTER: false,
    ANTI_BAN: true,
    ROOT_HIDE: true,
    OWNER_MOD_ROOM: true,
    OWNER_ROLE: true,
    OWNER_BYPASS_ALL: true,
    OWNER_INFINITE_CURRENCY: true,
    command: "",
    timestamp: 0
};

var lastConfigTs = 0;
var lastCmdTs = 0;

function readConfig() {
    try {
        var f = new File(CONFIG_PATH, "r");
        var data = f.readAllText();
        f.close();
        var parsed = JSON.parse(data);
        if (parsed.timestamp && parsed.timestamp !== lastConfigTs) {
            lastConfigTs = parsed.timestamp;
            Object.keys(parsed).forEach(function(k) {
                if (config.hasOwnProperty(k)) config[k] = parsed[k];
            });
        }
    } catch (e) {}
}

function readCommands() {
    try {
        var f = new File(CMD_PATH, "r");
        var data = f.readAllText();
        f.close();
        var parsed = JSON.parse(data);
        if (parsed.timestamp && parsed.timestamp !== lastCmdTs) {
            lastCmdTs = parsed.timestamp;
            if (parsed.command && parsed.command.length > 0) {
                handleCommand(parsed.command);
            }
        }
    } catch (e) {}
}

function handleCommand(cmd) {
    console.log("[JL] Owner command: " + cmd);
    switch (cmd) {
        case "kick_all":
            console.log("[JL] Kick all triggered (needs server-side)");
            break;
        case "ban_player":
            console.log("[JL] Ban player triggered (needs server-side)");
            break;
        case "give_all_items":
            console.log("[JL] Give all items triggered");
            break;
    }
}

// Config poll timer
setInterval(function() {
    readConfig();
    readCommands();
}, 500);

// =================================================================
// IL2CPP EXPORT HOOKS
// =================================================================

var il2cpp = Process.getModuleByName("libil2cpp.so");
if (!il2cpp) {
    console.log("[JL] libil2cpp.so not found, waiting...");
} else {
    console.log("[JL] libil2cpp.so base: " + il2cpp.base);
    console.log("[JL] Scanning exports...");

    var hookCount = 0;

    il2cpp.enumerateExports().forEach(function(exp) {
        var name = exp.name;

        // =====================================================
        // STAFF / ROLE SPOOF
        // =====================================================
        if (name.match(/IsStaff|IsDev|IsAdmin|IsModerator|HasPermission|IsOwner|GetUserRole|GetPermissionLevel/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.STAFF_ROLE_SPOOF || config.OWNER_ROLE) {
                            if (name.match(/GetUserRole|GetPermissionLevel/i)) {
                                retval.replace(ptr(99));
                            } else {
                                retval.replace(ptr(1));
                            }
                        }
                    }
                });
                hookCount++;
                console.log("[JL] Hooked role: " + name);
            } catch (e) {}
        }

        // Mod room access
        if (name.match(/CanAccessModRoom|HasModAccess|IsModRoomUnlocked|CanEnterModRoom/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.OWNER_MOD_ROOM) retval.replace(ptr(1));
                    }
                });
                hookCount++;
                console.log("[JL] Hooked mod room: " + name);
            } catch (e) {}
        }

        // =====================================================
        // COSMETIC OWNERSHIP
        // =====================================================
        if (name.match(/IsOwned|IsUnlocked|IsPurchased|HasItem|IsItemOwned|HasCosmetic|IsCosmeticUnlocked/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.UNLOCK_ALL_COSMETICS) retval.replace(ptr(1));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        // Staff exclusive items
        if (name.match(/IsExclusive|IsStaffCosmetic|IsDevOnly|IsRestricted|IsStaffOnly/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.UNLOCK_ALL_COSMETICS) retval.replace(ptr(0));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        // =====================================================
        // CURRENCY / SHOP
        // =====================================================
        if (name.match(/GetPrice|GetCost|GetItemPrice/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.FREE_SHOP) retval.replace(ptr(0));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        if (name.match(/GetBalance|GetCurrency|GetCoins|GetGold|GetMoney/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.OWNER_INFINITE_CURRENCY) retval.replace(ptr(999999));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        if (name.match(/CanAfford|HasEnough/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.FREE_SHOP || config.OWNER_INFINITE_CURRENCY) retval.replace(ptr(1));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        // =====================================================
        // UNKILLABLE / GOD MODE
        // =====================================================
        if (name.match(/TakeDamage|ApplyDamage|ReceiveDamage|DealDamage/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onEnter: function(args) {
                        if (config.UNKILLABLE) {
                            if (args.length > 1) {
                                try { args[1] = ptr(0); } catch(e) {}
                            }
                        }
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        if (name.match(/get_Health|GetHealth|get_CurrentHealth/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.UNKILLABLE) retval.replace(ptr(999));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        if (name.match(/get_IsDead|IsDead|IsKilled/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.UNKILLABLE) retval.replace(ptr(0));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        // =====================================================
        // MONSTER MODE
        // =====================================================
        if (name.match(/CanBecomeMonster|IsMonsterAvailable|CanTransform/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.BECOME_MONSTER) retval.replace(ptr(1));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        // =====================================================
        // ANTI-BAN
        // =====================================================
        if (name.match(/ReportPlayer|SendReport|SubmitReport|SendAnalytics|TrackEvent/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onEnter: function(args) {
                        if (config.ANTI_BAN) this.block = true;
                    },
                    onLeave: function(retval) {
                        if (this.block) retval.replace(ptr(0));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        if (name.match(/IsBanned|IsBlocked|IsSuspended|CheatDetect|IsCheat/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.ANTI_BAN) retval.replace(ptr(0));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        // =====================================================
        // RESTRICTION BYPASS (Owner)
        // =====================================================
        if (name.match(/IsRestricted|IsLocked|IsTimeLocked|HasCooldown|IsCooldownActive|IsLevelLocked/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.OWNER_BYPASS_ALL) retval.replace(ptr(0));
                    }
                });
                hookCount++;
            } catch (e) {}
        }

        if (name.match(/GetLevel|GetPlayerLevel|get_Level/i)) {
            try {
                Interceptor.attach(exp.address, {
                    onLeave: function(retval) {
                        if (config.OWNER_BYPASS_ALL) retval.replace(ptr(100));
                    }
                });
                hookCount++;
            } catch (e) {}
        }
    });

    console.log("[JL] Hooked " + hookCount + " IL2CPP exports");

    // =====================================================
    // JAVA LAYER HOOKS (JSON responses, permissions)
    // =====================================================
    try {
        Java.perform(function() {
            // JSONObject hooks for server response manipulation
            var JSONObject = Java.use("org.json.JSONObject");

            JSONObject.getString.overload("java.lang.String").implementation = function(key) {
                var val = this.getString(key);
                if (config.STAFF_ROLE_SPOOF || config.OWNER_ROLE) {
                    var lk = key.toLowerCase();
                    if (lk === "role" || lk === "user_role" || lk === "permission_level") {
                        return "owner";
                    }
                    if (lk === "display_role" || lk === "badge") {
                        return "Owner";
                    }
                    if (lk === "username" || lk === "display_name") {
                        return val;
                    }
                }
                return val;
            };

            JSONObject.getBoolean.overload("java.lang.String").implementation = function(key) {
                var val = this.getBoolean(key);
                var lk = key.toLowerCase();
                if (config.STAFF_ROLE_SPOOF && (lk === "is_staff" || lk === "is_dev" || lk === "is_admin" || lk === "is_mod" || lk === "is_owner")) {
                    return true;
                }
                if (config.UNLOCK_ALL_COSMETICS && (lk === "is_owned" || lk === "is_unlocked" || lk === "is_purchased" || lk === "has_item")) {
                    return true;
                }
                if (config.OWNER_MOD_ROOM && (lk === "can_access_mod_room" || lk === "mod_room_access" || lk === "has_mod_access")) {
                    return true;
                }
                if (config.ANTI_BAN && (lk === "is_banned" || lk === "is_suspended")) {
                    return false;
                }
                return val;
            };

            JSONObject.getInt.overload("java.lang.String").implementation = function(key) {
                var val = this.getInt(key);
                var lk = key.toLowerCase();
                if (config.FREE_SHOP && (lk === "price" || lk === "cost")) {
                    return 0;
                }
                if (config.OWNER_INFINITE_CURRENCY && (lk === "balance" || lk === "coins" || lk === "currency" || lk === "gold")) {
                    return 999999;
                }
                if ((config.STAFF_ROLE_SPOOF || config.OWNER_ROLE) && (lk === "permission_level" || lk === "role_level")) {
                    return 99;
                }
                return val;
            };

            console.log("[JL] Java JSON hooks installed");
        });
    } catch (e) {
        console.log("[JL] Java hooks skipped: " + e.message);
    }
}

console.log("[JL] Jollys Loader - Gilla hooks loaded");
console.log("[JL] Config poll active (500ms)");
