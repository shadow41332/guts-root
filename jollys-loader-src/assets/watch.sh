#!/system/bin/sh
# Jollys Loader - Watcher Daemon
# Monitors for Gilla process and auto-injects hooks
# Based on TruffleLoader's watch.sh architecture

GILLA_PKG="com.playgilla.gilla"
SAFETY_PKG="com.oculus.appsafety"
BASE_DIR="/data/adb/gilla"
SCRIPTS_DIR="$BASE_DIR/scripts"
FRIDA_INJECT="$BASE_DIR/frida-inject"
BUNDLE="$BASE_DIR/jl_bundle.js"
CONFIG="$BASE_DIR/jl_config.json"
LOGFILE="$BASE_DIR/jl_watcher.log"
PIDFILE="$BASE_DIR/jl_watcher.pid"

log() {
    echo "[JL $(date +%H:%M:%S)] $1" >> "$LOGFILE" 2>/dev/null
    echo "[JL] $1"
}

# Write our PID
echo $$ > "$PIDFILE"

log "Jollys Loader watcher starting"
log "Monitoring for $GILLA_PKG"

build_bundle() {
    log "Building hook bundle..."
    > "$BUNDLE"

    echo "// Jollys Loader - Auto-generated bundle" >> "$BUNDLE"
    echo "// Built: $(date)" >> "$BUNDLE"
    echo "" >> "$BUNDLE"

    # Add root_hide first
    if [ -f "$BASE_DIR/root_hide.js" ]; then
        echo "// === ROOT HIDE ===" >> "$BUNDLE"
        cat "$BASE_DIR/root_hide.js" >> "$BUNDLE"
        echo "" >> "$BUNDLE"
    fi

    # Add main hooks
    if [ -f "$BASE_DIR/gilla_hooks.js" ]; then
        echo "// === GILLA HOOKS ===" >> "$BUNDLE"
        cat "$BASE_DIR/gilla_hooks.js" >> "$BUNDLE"
        echo "" >> "$BUNDLE"
    fi

    # Add any extra scripts from scripts/ directory
    if [ -d "$SCRIPTS_DIR" ]; then
        for script in "$SCRIPTS_DIR"/*.js; do
            if [ -f "$script" ]; then
                echo "// === $(basename $script) ===" >> "$BUNDLE"
                cat "$script" >> "$BUNDLE"
                echo "" >> "$BUNDLE"
            fi
        done
    fi

    chmod 644 "$BUNDLE"
    log "Bundle built: $(wc -c < "$BUNDLE") bytes"
}

hook_appsafety() {
    local spid=$(pidof "$SAFETY_PKG" 2>/dev/null)
    if [ -n "$spid" ] && [ -f "$BASE_DIR/appsafety.js" ]; then
        log "Hooking appsafety (PID $spid)..."
        "$FRIDA_INJECT" -p "$spid" -s "$BASE_DIR/appsafety.js" --eternalize &
        sleep 1
        log "Appsafety hooked"
    fi
}

wait_for_lib() {
    local pid="$1"
    local lib="$2"
    local timeout=30
    local count=0

    while [ $count -lt $timeout ]; do
        if cat "/proc/$pid/maps" 2>/dev/null | grep -q "$lib"; then
            return 0
        fi
        sleep 1
        count=$((count + 1))
    done
    return 1
}

inject_gilla() {
    local pid="$1"
    log "Injecting into Gilla PID $pid..."

    # Build fresh bundle
    build_bundle

    # Wait for libil2cpp.so
    log "Waiting for libil2cpp.so..."
    if wait_for_lib "$pid" "libil2cpp"; then
        log "libil2cpp.so loaded, waiting 2s for init..."
        sleep 2
    else
        log "WARNING: libil2cpp.so not found after 30s, injecting anyway"
    fi

    # Inject with V8 runtime
    "$FRIDA_INJECT" -p "$pid" -s "$BUNDLE" -R v8 --eternalize &
    sleep 2

    # Verify injection
    if kill -0 $! 2>/dev/null; then
        log "Injection SUCCESS"
    else
        log "Injection may have failed, check Gilla"
    fi
}

# Check frida-inject exists
if [ ! -f "$FRIDA_INJECT" ]; then
    log "ERROR: frida-inject not found at $FRIDA_INJECT"
    log "Copy frida-inject-arm64 to $FRIDA_INJECT"
    exit 1
fi
chmod 755 "$FRIDA_INJECT"

# Hook appsafety on start
hook_appsafety

# Main watch loop
LAST_GILLA_PID=""

while true; do
    GILLA_PID=$(pidof "$GILLA_PKG" 2>/dev/null | awk '{print $1}')

    if [ -n "$GILLA_PID" ] && [ "$GILLA_PID" != "$LAST_GILLA_PID" ]; then
        log "Gilla detected! PID: $GILLA_PID"
        LAST_GILLA_PID="$GILLA_PID"

        # Hook appsafety if not done
        hook_appsafety

        # Inject
        inject_gilla "$GILLA_PID"
    fi

    # If Gilla died, reset so we re-inject on next launch
    if [ -z "$GILLA_PID" ] && [ -n "$LAST_GILLA_PID" ]; then
        log "Gilla closed, ready for next launch"
        LAST_GILLA_PID=""
    fi

    sleep 2
done
