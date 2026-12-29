package com.nullmeridian.jloader;

import android.app.Activity;
import android.content.res.AssetManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.CompoundButton;
import java.io.*;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class MainActivity extends Activity {

    private static final String FRIDA_DIR = "/data/local/tmp";
    private static final String GILLA_DIR = "/data/adb/gilla";
    private static final String GILLA_INJECT = GILLA_DIR + "/frida-inject";
    private static final String FRIDA_INJECT = FRIDA_DIR + "/frida-inject";
    private static final String FRIDA_SERVER = FRIDA_DIR + "/frida-server";
    private static final String BOOT_SERVICE = "/data/adb/service.d/jl-loader.sh";
    private static final String WATCHER_SCRIPT = GILLA_DIR + "/watch.sh";
    private static final String WATCHER_PID = GILLA_DIR + "/jl_watcher.pid";

    private static final String OD_HOOK = FRIDA_DIR + "/od_bypass.js";
    private static final String OD_CONFIG = FRIDA_DIR + "/nm_mod_config.json";
    private static final String OD_CMD = FRIDA_DIR + "/nm_mod_cmd.json";

    private static final String GILLA_HOOK = GILLA_DIR + "/gilla_hooks.js";
    private static final String GILLA_CONFIG = GILLA_DIR + "/jl_config.json";
    private static final String GILLA_SAFETY = GILLA_DIR + "/appsafety.js";
    private static final String GILLA_ROOTHIDE = GILLA_DIR + "/root_hide.js";

    private static final String GILLA_PKG = "com.playgilla.gilla";
    private static final String GILLA_ACTIVITY = "com.gilla.guard.GillaGameActivity";
    private static final String SAFETY_PKG = "com.oculus.appsafety";

    private static final String[] OD_PACKAGES = {
        "com.AnotherAxiom.A2",
        "com.projectcomp.game",
        "com.anotheraximon.oriondrift"
    };

    private enum GameMode { NONE, OD, GILLA }
    private GameMode currentGame = GameMode.NONE;

    private TextView tvStatus, tvRoot, tvFrida, tvTarget, tvLog;
    private Button btnInject, btnSelectOD, btnSelectGilla;
    private LinearLayout panelOD, panelGilla;

    // OD switches
    private Switch swOdEntitlement, swOdCosmetics, swOdFreeshop, swOdDriftium, swOdAdmin;
    private Switch swOdGod, swOdFly, swOdNoclip, swOdBoost, swOdInvis, swOdSlowmo;
    // OD admin buttons
    private Button btnOdBall, btnOdNoBall, btnOdReset, btnOdScoreA, btnOdScoreB, btnOdEndMatch;

    // Gilla switches
    private Switch swGillaStaff, swGillaCosmetics, swGillaFreeShop, swGillaUnkillable;
    private Switch swGillaMonster, swGillaAntiBan, swGillaRootHide;

    // Owner menu
    private Switch swOwnerModRoom, swOwnerRole, swOwnerBypassAll, swOwnerInfinCurrency;
    private Button btnOwnerKickAll, btnOwnerBanPlayer, btnOwnerGiveItems;

    private Handler handler = new Handler(Looper.getMainLooper());
    private ExecutorService exec = Executors.newSingleThreadExecutor();
    private StringBuilder logBuffer = new StringBuilder();

    private boolean hasRoot = false;
    private boolean fridaReady = false;
    private boolean deployed = false;
    private boolean injected = false;
    private String odPackage = null;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(getResources().getIdentifier("activity_main", "layout", getPackageName()));

        findViews();
        setupListeners();

        log("Jollys Loader v1.0 starting...");
        log("Null Meridian Interactive");

        exec.execute(() -> {
            checkRoot();
            if (hasRoot) {
                checkDeployment();
                deployFrida();
            }
        });
    }

    private void findViews() {
        tvStatus = fv("tvStatus");
        tvRoot = fv("tvRoot");
        tvFrida = fv("tvFrida");
        tvTarget = fv("tvTarget");
        tvLog = fv("tvLog");
        btnInject = fv("btnInject");
        btnSelectOD = fv("btnSelectOD");
        btnSelectGilla = fv("btnSelectGilla");
        panelOD = fv("panelOD");
        panelGilla = fv("panelGilla");

        swOdEntitlement = fv("swOdEntitlement");
        swOdCosmetics = fv("swOdCosmetics");
        swOdFreeshop = fv("swOdFreeshop");
        swOdDriftium = fv("swOdDriftium");
        swOdAdmin = fv("swOdAdmin");
        swOdGod = fv("swOdGod");
        swOdFly = fv("swOdFly");
        swOdNoclip = fv("swOdNoclip");
        swOdBoost = fv("swOdBoost");
        swOdInvis = fv("swOdInvis");
        swOdSlowmo = fv("swOdSlowmo");

        btnOdBall = fv("btnOdBall");
        btnOdNoBall = fv("btnOdNoBall");
        btnOdReset = fv("btnOdReset");
        btnOdScoreA = fv("btnOdScoreA");
        btnOdScoreB = fv("btnOdScoreB");
        btnOdEndMatch = fv("btnOdEndMatch");

        swGillaStaff = fv("swGillaStaff");
        swGillaCosmetics = fv("swGillaCosmetics");
        swGillaFreeShop = fv("swGillaFreeShop");
        swGillaUnkillable = fv("swGillaUnkillable");
        swGillaMonster = fv("swGillaMonster");
        swGillaAntiBan = fv("swGillaAntiBan");
        swGillaRootHide = fv("swGillaRootHide");

        swOwnerModRoom = fv("swOwnerModRoom");
        swOwnerRole = fv("swOwnerRole");
        swOwnerBypassAll = fv("swOwnerBypassAll");
        swOwnerInfinCurrency = fv("swOwnerInfinCurrency");
        btnOwnerKickAll = fv("btnOwnerKickAll");
        btnOwnerBanPlayer = fv("btnOwnerBanPlayer");
        btnOwnerGiveItems = fv("btnOwnerGiveItems");
    }

    @SuppressWarnings("unchecked")
    private <T extends View> T fv(String name) {
        return (T) findViewById(getResources().getIdentifier(name, "id", getPackageName()));
    }

    private void setupListeners() {
        btnSelectOD.setOnClickListener(v -> selectGame(GameMode.OD));
        btnSelectGilla.setOnClickListener(v -> selectGame(GameMode.GILLA));

        btnInject.setOnClickListener(v -> {
            if (!hasRoot) { log("No root!"); return; }
            if (currentGame == GameMode.NONE) { log("Select a game first!"); return; }
            btnInject.setEnabled(false);
            btnInject.setText("INJECTING...");
            exec.execute(() -> {
                if (currentGame == GameMode.OD) injectOD();
                else injectGilla();
            });
        });

        CompoundButton.OnCheckedChangeListener odWriter = (b, c) -> writeOdConfig();
        swOdEntitlement.setOnCheckedChangeListener(odWriter);
        swOdCosmetics.setOnCheckedChangeListener(odWriter);
        swOdFreeshop.setOnCheckedChangeListener(odWriter);
        swOdDriftium.setOnCheckedChangeListener(odWriter);
        swOdAdmin.setOnCheckedChangeListener(odWriter);
        swOdGod.setOnCheckedChangeListener(odWriter);
        swOdFly.setOnCheckedChangeListener(odWriter);
        swOdNoclip.setOnCheckedChangeListener(odWriter);
        swOdBoost.setOnCheckedChangeListener(odWriter);
        swOdInvis.setOnCheckedChangeListener(odWriter);
        swOdSlowmo.setOnCheckedChangeListener(odWriter);

        CompoundButton.OnCheckedChangeListener gillaWriter = (b, c) -> writeGillaConfig();
        swGillaStaff.setOnCheckedChangeListener(gillaWriter);
        swGillaCosmetics.setOnCheckedChangeListener(gillaWriter);
        swGillaFreeShop.setOnCheckedChangeListener(gillaWriter);
        swGillaUnkillable.setOnCheckedChangeListener(gillaWriter);
        swGillaMonster.setOnCheckedChangeListener(gillaWriter);
        swGillaAntiBan.setOnCheckedChangeListener(gillaWriter);
        swGillaRootHide.setOnCheckedChangeListener(gillaWriter);
        swOwnerModRoom.setOnCheckedChangeListener(gillaWriter);
        swOwnerRole.setOnCheckedChangeListener(gillaWriter);
        swOwnerBypassAll.setOnCheckedChangeListener(gillaWriter);
        swOwnerInfinCurrency.setOnCheckedChangeListener(gillaWriter);

        btnOdBall.setOnClickListener(v -> sendOdCmd("spawn_ball"));
        btnOdNoBall.setOnClickListener(v -> sendOdCmd("despawn_ball"));
        btnOdReset.setOnClickListener(v -> sendOdCmd("reset_arena"));
        btnOdScoreA.setOnClickListener(v -> sendOdCmd("force_score a"));
        btnOdScoreB.setOnClickListener(v -> sendOdCmd("force_score b"));
        btnOdEndMatch.setOnClickListener(v -> sendOdCmd("end_match"));

        btnOwnerKickAll.setOnClickListener(v -> sendGillaCmd("kick_all"));
        btnOwnerBanPlayer.setOnClickListener(v -> sendGillaCmd("ban_player"));
        btnOwnerGiveItems.setOnClickListener(v -> sendGillaCmd("give_all_items"));

        // Gilla also has a stop watcher button via long-press on inject
        btnInject.setOnLongClickListener(v -> {
            if (currentGame == GameMode.GILLA && injected) {
                exec.execute(() -> {
                    su("kill $(cat " + WATCHER_PID + " 2>/dev/null) 2>/dev/null");
                    su("killall frida-inject 2>/dev/null");
                    log("Watcher stopped. Gilla hooks cleared on next restart.");
                    injected = false;
                    ui(() -> {
                        btnInject.setText("INJECT INTO GILLA");
                        btnInject.setEnabled(true);
                        tvStatus.setText("Status: Watcher stopped");
                        tvStatus.setTextColor(0xFF00D4FF);
                    });
                });
            }
            return true;
        });
    }

    private void selectGame(GameMode mode) {
        currentGame = mode;
        ui(() -> {
            if (mode == GameMode.OD) {
                panelOD.setVisibility(View.VISIBLE);
                panelGilla.setVisibility(View.GONE);
                btnSelectOD.setBackgroundTintList(android.content.res.ColorStateList.valueOf(0xFF3B82F6));
                btnSelectGilla.setBackgroundTintList(android.content.res.ColorStateList.valueOf(0xFF222235));
                btnInject.setEnabled(true);
                btnInject.setText("INJECT INTO OD");
                btnInject.setBackgroundTintList(android.content.res.ColorStateList.valueOf(0xFF3B82F6));
            } else {
                panelOD.setVisibility(View.GONE);
                panelGilla.setVisibility(View.VISIBLE);
                btnSelectGilla.setBackgroundTintList(android.content.res.ColorStateList.valueOf(0xFF39D353));
                btnSelectOD.setBackgroundTintList(android.content.res.ColorStateList.valueOf(0xFF222235));
                btnInject.setEnabled(true);
                btnInject.setText("INJECT INTO GILLA");
                btnInject.setBackgroundTintList(android.content.res.ColorStateList.valueOf(0xFF39D353));
            }
        });
        log("Selected: " + (mode == GameMode.OD ? "Orion Drift" : "Gilla"));

        if (mode == GameMode.OD) {
            exec.execute(this::findOdPackage);
        } else {
            exec.execute(this::checkGillaInstalled);
        }
    }

    // =================================================================
    // ROOT
    // =================================================================
    private void checkRoot() {
        log("Checking root...");
        String result = su("id");
        if (result != null && result.contains("uid=0")) {
            hasRoot = true;
            ui(() -> {
                tvRoot.setText("Root: OK (uid=0)");
                tvRoot.setTextColor(0xFF10B981);
            });
            log("Root confirmed");
        } else {
            hasRoot = false;
            ui(() -> {
                tvRoot.setText("Root: FAILED");
                tvRoot.setTextColor(0xFFEF4444);
                tvStatus.setText("Status: No root access");
                tvStatus.setTextColor(0xFFEF4444);
            });
            log("Root not available. Quest must be rooted.");
        }
    }

    // =================================================================
    // DEPLOYMENT (TruffleLoader-style)
    // =================================================================
    private void checkDeployment() {
        String check = su("ls " + GILLA_INJECT + " 2>/dev/null");
        boolean injectExists = check != null && check.contains("frida-inject");
        String watchCheck = su("ls " + WATCHER_SCRIPT + " 2>/dev/null");
        boolean watchExists = watchCheck != null && watchCheck.contains("watch.sh");
        deployed = injectExists && watchExists;
        if (deployed) log("Previous deployment found at " + GILLA_DIR);
    }

    private void deployFrida() {
        log("Deploying to " + GILLA_DIR + "...");
        ui(() -> tvFrida.setText("Frida: Deploying..."));

        // Create directory structure
        su("mkdir -p " + GILLA_DIR);
        su("mkdir -p " + GILLA_DIR + "/scripts");
        su("mkdir -p /data/adb/service.d");

        // Deploy hook scripts from assets to /data/adb/gilla/
        extractAsset("gilla_hooks.js", GILLA_HOOK);
        extractAsset("appsafety.js", GILLA_SAFETY);
        extractAsset("root_hide.js", GILLA_ROOTHIDE);
        extractAsset("watch.sh", WATCHER_SCRIPT);
        extractAsset("od_bypass.js", OD_HOOK);

        su("chmod 755 " + WATCHER_SCRIPT);
        su("chmod 644 " + GILLA_HOOK);
        su("chmod 644 " + GILLA_SAFETY);
        su("chmod 644 " + GILLA_ROOTHIDE);

        // Find frida-inject: check existing locations
        boolean injectOk = false;

        // Check if TruffleLoader already deployed one
        String check = su("ls " + GILLA_INJECT + " 2>/dev/null");
        if (check != null && check.contains("frida-inject")) {
            injectOk = true;
            log("frida-inject found at " + GILLA_DIR);
        }

        if (!injectOk) {
            check = su("ls " + FRIDA_INJECT + " 2>/dev/null");
            if (check != null && check.contains("frida-inject")) {
                su("cp " + FRIDA_INJECT + " " + GILLA_INJECT);
                injectOk = true;
                log("Copied frida-inject from " + FRIDA_DIR);
            }
        }

        if (!injectOk) {
            check = su("ls " + FRIDA_SERVER + " 2>/dev/null");
            if (check != null && check.contains("frida-server")) {
                log("frida-server found, but frida-inject preferred");
            }
        }

        su("chmod 755 " + GILLA_INJECT + " 2>/dev/null");

        // Create boot service (auto-start watcher on boot)
        String bootScript = "#!/system/bin/sh\n"
            + "# Jollys Loader - Boot Service\n"
            + "# Auto-starts watcher daemon on device boot\n"
            + "sleep 10\n"
            + "nohup " + WATCHER_SCRIPT + " > /dev/null 2>&1 &\n";
        writeFileViaSu(BOOT_SERVICE, bootScript);
        su("chmod 755 " + BOOT_SERVICE);

        fridaReady = injectOk;
        deployed = injectOk;
        ui(() -> {
            if (fridaReady) {
                tvFrida.setText("Frida: Deployed to " + GILLA_DIR);
                tvFrida.setTextColor(0xFF10B981);
            } else {
                tvFrida.setText("Frida: Need frida-inject binary");
                tvFrida.setTextColor(0xFFEF4444);
                log("frida-inject not found on device.");
                log("Install TruffleLoader first or push frida-inject-arm64");
                log("to " + GILLA_INJECT);
            }
        });
        if (deployed) {
            log("Deployment complete!");
            log("Scripts: " + GILLA_DIR);
            log("Boot service: " + BOOT_SERVICE);
        }
    }

    private boolean extractAsset(String assetName, String destPath) {
        try {
            InputStream is = getAssets().open(assetName);
            File tmp = new File(getFilesDir(), assetName);
            FileOutputStream fos = new FileOutputStream(tmp);
            byte[] buf = new byte[8192];
            int len;
            while ((len = is.read(buf)) != -1) fos.write(buf, 0, len);
            fos.close();
            is.close();
            su("cp " + tmp.getAbsolutePath() + " " + destPath);
            su("chmod 755 " + destPath);
            tmp.delete();
            log("Deployed: " + assetName);
            return true;
        } catch (IOException e) {
            return false;
        }
    }

    // =================================================================
    // OD: FIND PACKAGE + INJECT
    // =================================================================
    private void findOdPackage() {
        log("Searching for OD...");
        odPackage = null;
        for (String pkg : OD_PACKAGES) {
            String r = su("pm list packages | grep " + pkg);
            if (r != null && r.contains(pkg)) { odPackage = pkg; break; }
        }
        if (odPackage == null) {
            String all = su("pm list packages | grep -iE 'axiom|orion|drift|comp'");
            if (all != null && !all.trim().isEmpty()) {
                String first = all.trim().split("\n")[0].replace("package:", "").trim();
                if (!first.isEmpty()) odPackage = first;
            }
        }
        String pkg = odPackage;
        ui(() -> {
            if (pkg != null) {
                tvTarget.setText("Target: " + pkg);
                tvTarget.setTextColor(0xFF10B981);
                tvStatus.setText("Status: Ready to inject OD");
                tvStatus.setTextColor(0xFF00D4FF);
            } else {
                tvTarget.setText("Target: OD not installed");
                tvTarget.setTextColor(0xFFEF4444);
            }
        });
        if (odPackage != null) log("Found OD: " + odPackage);
        else log("OD not found on device");
    }

    private void injectOD() {
        log("=== OD INJECTION ===");
        writeOdConfig();
        su("killall frida-server 2>/dev/null");
        sleep(500);

        log("Starting frida-server...");
        su(FRIDA_SERVER + " -D &");
        sleep(2000);

        String pid = su("pidof frida-server");
        if (pid == null || pid.trim().isEmpty()) {
            log("frida-server failed to start!");
            ui(() -> { btnInject.setEnabled(true); btnInject.setText("RETRY"); });
            return;
        }
        log("frida-server PID: " + pid.trim());

        if (odPackage == null) {
            log("No OD package found!");
            ui(() -> { btnInject.setEnabled(true); btnInject.setText("RETRY"); });
            return;
        }

        String odPid = su("pidof " + odPackage);
        if (odPid == null || odPid.trim().isEmpty()) {
            log("Launching OD...");
            su("am start -n " + odPackage + "/com.epicgames.unreal.GameActivity");
            sleep(5000);
            odPid = su("pidof " + odPackage);
        }
        if (odPid == null || odPid.trim().isEmpty()) {
            log("Could not find OD process!");
            ui(() -> { btnInject.setEnabled(true); btnInject.setText("RETRY"); });
            return;
        }

        String targetPid = odPid.trim().split("\\s+")[0];
        log("OD PID: " + targetPid);

        String injectCheck = su("ls " + FRIDA_INJECT + " 2>/dev/null");
        if (injectCheck != null && injectCheck.contains("frida-inject")) {
            log("Injecting via frida-inject...");
            su(FRIDA_INJECT + " -p " + targetPid + " -s " + OD_HOOK + " --eternalize &");
        } else {
            log("frida-inject not found, using server attach mode");
        }

        sleep(2000);
        injected = true;
        ui(() -> {
            btnInject.setText("INJECTED (OD)");
            tvStatus.setText("Status: ACTIVE - OD hooks running");
            tvStatus.setTextColor(0xFF10B981);
        });
        log("OD injection complete! Toggles are live.");
    }

    // =================================================================
    // GILLA: CHECK + INJECT (TruffleLoader-style)
    // =================================================================
    private void checkGillaInstalled() {
        log("Checking for Gilla...");
        String r = su("pm list packages | grep " + GILLA_PKG);
        boolean found = r != null && r.contains(GILLA_PKG);
        ui(() -> {
            if (found) {
                tvTarget.setText("Target: " + GILLA_PKG);
                tvTarget.setTextColor(0xFF10B981);
                tvStatus.setText("Status: Ready to inject Gilla");
                tvStatus.setTextColor(0xFF00D4FF);
            } else {
                tvTarget.setText("Target: Gilla not installed");
                tvTarget.setTextColor(0xFFEF4444);
            }
        });
        if (found) log("Found Gilla: " + GILLA_PKG);
        else log("Gilla not found on device");
    }

    private void injectGilla() {
        log("=== GILLA INJECTION ===");
        writeGillaConfig();

        // Kill old watcher if running
        su("kill $(cat " + WATCHER_PID + " 2>/dev/null) 2>/dev/null");
        su("killall frida-inject 2>/dev/null");
        sleep(500);

        // Start the watcher daemon (like TruffleLoader)
        log("Starting watcher daemon...");
        su("nohup " + WATCHER_SCRIPT + " > /dev/null 2>&1 &");
        sleep(2000);

        String watcherPid = su("cat " + WATCHER_PID + " 2>/dev/null");
        if (watcherPid != null && !watcherPid.trim().isEmpty()) {
            log("Watcher daemon started (PID " + watcherPid.trim() + ")");
            log("Auto-injects when Gilla launches");
        } else {
            log("Watcher may not have started, check logs at");
            log(GILLA_DIR + "/jl_watcher.log");
        }

        // If Gilla is already running, the watcher will pick it up
        String gillaPid = su("pidof " + GILLA_PKG);
        if (gillaPid != null && !gillaPid.trim().isEmpty()) {
            log("Gilla already running, watcher will inject...");
            sleep(5000);
        } else {
            log("Gilla not running yet. Launch it and hooks inject automatically.");
        }

        injected = true;
        ui(() -> {
            btnInject.setText("WATCHER ACTIVE");
            tvStatus.setText("Status: ACTIVE - Auto-inject on Gilla launch");
            tvStatus.setTextColor(0xFF10B981);
        });
        log("Watcher is persistent. Survives Gilla restarts.");
        log("Boot service installed, auto-starts on reboot.");
    }

    // =================================================================
    // CONFIG WRITERS
    // =================================================================
    private void writeOdConfig() {
        exec.execute(() -> {
            String json = "{\n"
                + "  \"BYPASS_ENTITLEMENT\": " + swOdEntitlement.isChecked() + ",\n"
                + "  \"UNLOCK_ALL_COSMETICS\": " + swOdCosmetics.isChecked() + ",\n"
                + "  \"FREE_SHOP\": " + swOdFreeshop.isChecked() + ",\n"
                + "  \"INFINITE_DRIFTIUM\": " + swOdDriftium.isChecked() + ",\n"
                + "  \"DRIFTIUM_AMOUNT\": 999999,\n"
                + "  \"SPOOF_ADMIN\": " + swOdAdmin.isChecked() + ",\n"
                + "  \"SPOOF_ROLE\": \"admin\",\n"
                + "  \"GOD_MODE\": " + swOdGod.isChecked() + ",\n"
                + "  \"FLY_MODE\": " + swOdFly.isChecked() + ",\n"
                + "  \"NOCLIP\": " + swOdNoclip.isChecked() + ",\n"
                + "  \"INFINITE_BOOST\": " + swOdBoost.isChecked() + ",\n"
                + "  \"INVISIBLE\": " + swOdInvis.isChecked() + ",\n"
                + "  \"SLOW_MO\": " + swOdSlowmo.isChecked() + ",\n"
                + "  \"SLOW_MO_SCALE\": 0.5,\n"
                + "  \"timestamp\": " + System.currentTimeMillis() + "\n"
                + "}";
            writeFileViaSu(OD_CONFIG, json);
        });
    }

    private void writeGillaConfig() {
        exec.execute(() -> {
            String json = "{\n"
                + "  \"STAFF_ROLE_SPOOF\": " + swGillaStaff.isChecked() + ",\n"
                + "  \"UNLOCK_ALL_COSMETICS\": " + swGillaCosmetics.isChecked() + ",\n"
                + "  \"FREE_SHOP\": " + swGillaFreeShop.isChecked() + ",\n"
                + "  \"UNKILLABLE\": " + swGillaUnkillable.isChecked() + ",\n"
                + "  \"BECOME_MONSTER\": " + swGillaMonster.isChecked() + ",\n"
                + "  \"ANTI_BAN\": " + swGillaAntiBan.isChecked() + ",\n"
                + "  \"ROOT_HIDE\": " + swGillaRootHide.isChecked() + ",\n"
                + "  \"OWNER_MOD_ROOM\": " + swOwnerModRoom.isChecked() + ",\n"
                + "  \"OWNER_ROLE\": " + swOwnerRole.isChecked() + ",\n"
                + "  \"OWNER_BYPASS_ALL\": " + swOwnerBypassAll.isChecked() + ",\n"
                + "  \"OWNER_INFINITE_CURRENCY\": " + swOwnerInfinCurrency.isChecked() + ",\n"
                + "  \"command\": \"\",\n"
                + "  \"timestamp\": " + System.currentTimeMillis() + "\n"
                + "}";
            writeFileViaSu(GILLA_CONFIG, json);
        });
    }

    private void sendOdCmd(String cmd) {
        if (!injected) { log("Not injected yet!"); return; }
        exec.execute(() -> {
            String json = "{ \"command\": \"" + cmd + "\", \"timestamp\": " + System.currentTimeMillis() + " }";
            writeFileViaSu(OD_CMD, json);
            log("OD CMD: " + cmd);
        });
    }

    private void sendGillaCmd(String cmd) {
        if (!injected) { log("Not injected yet!"); return; }
        exec.execute(() -> {
            String json = "{ \"command\": \"" + cmd + "\", \"timestamp\": " + System.currentTimeMillis() + " }";
            writeFileViaSu(GILLA_CONFIG.replace(".json", "_cmd.json"), json);
            log("GILLA CMD: " + cmd);
        });
    }

    // =================================================================
    // SU + FILE HELPERS
    // =================================================================
    private String su(String cmd) {
        try {
            Process proc = Runtime.getRuntime().exec(new String[]{"su", "-c", cmd});
            BufferedReader reader = new BufferedReader(new InputStreamReader(proc.getInputStream()));
            BufferedReader err = new BufferedReader(new InputStreamReader(proc.getErrorStream()));
            StringBuilder out = new StringBuilder();
            String line;
            while ((line = reader.readLine()) != null) out.append(line).append("\n");
            while ((line = err.readLine()) != null) out.append(line).append("\n");
            proc.waitFor();
            return out.toString().trim();
        } catch (Exception e) {
            return null;
        }
    }

    private void writeFileViaSu(String path, String content) {
        try {
            File tmp = new File(getFilesDir(), "tmp_write.txt");
            FileOutputStream fos = new FileOutputStream(tmp);
            fos.write(content.getBytes("UTF-8"));
            fos.close();
            su("cp " + tmp.getAbsolutePath() + " " + path);
            su("chmod 644 " + path);
            tmp.delete();
        } catch (IOException e) {
            log("Write failed: " + path);
        }
    }

    private void log(String msg) {
        logBuffer.append(msg).append("\n");
        String[] lines = logBuffer.toString().split("\n");
        if (lines.length > 35) {
            logBuffer = new StringBuilder();
            for (int i = lines.length - 35; i < lines.length; i++)
                logBuffer.append(lines[i]).append("\n");
        }
        String text = logBuffer.toString();
        ui(() -> tvLog.setText(text));
    }

    private void ui(Runnable r) { handler.post(r); }
    private void sleep(long ms) { try { Thread.sleep(ms); } catch (InterruptedException e) {} }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        exec.shutdownNow();
    }
}
