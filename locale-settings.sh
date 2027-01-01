# locale-settings: the tablet's time zone and keyboard layout.
#
# - The time zone is /etc/localtime (and /etc/timezone), on the root
#   filesystem so that it survives a reboot, and through the /etc overlay
#   with timedatectl, so that it applies now. An OS update replaces the root
#   filesystem: the zone chosen is kept in the state folder, and status
#   tells when it's no longer the system's.
# - The keyboard layout is xochitl's InputLocale setting, in
#   ~/.config/remarkable/xochitl.conf: the layout of the keyboards xochitl
#   reads (USB, Bluetooth, the Type Folio), one of the nine xochitl has.
#   Without it, xochitl takes the Type Folio's language, or US. It applies
#   the next time a keyboard connects.
#
# A setting declared in the config file (timezone=..., keyboard=..., from
# reNix's remarkable.localeSettings) is the only value this sets it to.
#
# Usage: locale-settings status|zones|timezone ZONE|keyboard LOCALE|auto
# The first line (the shebang) and @runtimePath@ are filled in by CMake.
set -eu
PATH=@runtimePath@:/usr/bin:/bin:/usr/sbin:/sbin
. "${0%/*}/lib.sh"

ZONEINFO=/usr/share/zoneinfo
STATE=/home/root/.local/state/locale-settings
XOCHITL_CONF=/home/root/.config/remarkable/xochitl.conf
CONFIG=/home/root/.config/locale-settings/config

# xochitl's keyboard layouts: InputLocale values, and their names
KEYBOARDS="en_US:English (US)
en_UK:English (UK)
fr_FR:French
de_DE:German
it_IT:Italian
es_ES:Spanish
no_DK:Danish
no_NO:Norwegian
no_SV:Swedish and Finnish"

# The system's zone: /etc/localtime's target, below zoneinfo/
current_zone() {
    target=$(readlink /etc/localtime 2>/dev/null) || { echo UTC; return; }
    echo "${target#*zoneinfo/}"
}

# The zones to choose from: zone.tab's (at least one per country, so that
# Amsterdam or Stockholm are there, which zone1970.tab merges with
# Brussels or Berlin), sorted, and UTC
zones() {
    echo UTC
    grep -v '^#' "$ZONEINFO/zone.tab" | cut -f3 | sort
}

# A setting the config file declares (timezone, keyboard), or nothing
declared() {
    [ -f "$CONFIG" ] || return 0
    sed -n "s/^$1=//p" "$CONFIG" | tail -n 1
}

# A zone the tablet has: a TZif file below zoneinfo
valid_zone() {
    case $1 in ''|/*|*..*) return 1 ;; esac
    [ -f "$ZONEINFO/$1" ] && [ "$(dd if="$ZONEINFO/$1" bs=4 count=1 2>/dev/null)" = TZif ]
}

json_string() {
    printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"
}

# xochitl.conf's [General] InputLocale, or nothing
current_keyboard() {
    [ -f "$XOCHITL_CONF" ] || return 0
    awk -F= '/^\[/ { general = ($0 == "[General]") }
             general && $1 == "InputLocale" { print substr($0, 13) }' "$XOCHITL_CONF"
}

status() {
    zone=$(current_zone)
    # The zone to have: the declared one, else the last one set here
    declared_zone=$(declared timezone)
    chosen=${declared_zone:-$(cat "$STATE/timezone" 2>/dev/null || true)}
    printf '{"timezone":%s,"chosen":%s,"declaredTimezone":%s,"keyboard":%s,"declaredKeyboard":%s,"keyboards":[' \
        "$(json_string "$zone")" "$(json_string "$chosen")" "$(json_string "$declared_zone")" \
        "$(json_string "$(current_keyboard)")" "$(json_string "$(declared keyboard)")"
    sep=
    printf '%s\n' "$KEYBOARDS" | while IFS=: read -r id name; do
        printf '%s{"id":%s,"name":%s}' "$sep" "$(json_string "$id")" "$(json_string "$name")"
        sep=,
    done
    printf ']}\n'
}

set_timezone() {
    zone=$1
    valid_zone "$zone" || die "unknown time zone: $zone"
    want=$(declared timezone)
    [ -z "$want" ] || [ "$want" = "$zone" ] \
        || die "your configuration sets the time zone to $want (remarkable.localeSettings.timezone)"
    mkdir -p "$STATE"
    echo "$zone" > "$STATE/timezone"
    log "Setting the time zone to $zone"
    rootfs_open
    ln -sfn "../usr/share/zoneinfo/$zone" "$ROOTFS/etc/localtime.new"
    mv -f "$ROOTFS/etc/localtime.new" "$ROOTFS/etc/localtime"
    echo "$zone" > "$ROOTFS/etc/timezone"
    rootfs_close
    # The overlay keeps showing what it has cached: set it there too, which
    # also tells running programs (systemd-timedated's signal)
    timedatectl set-timezone "$zone"
    echo "$zone" > /etc/timezone
}

set_keyboard() {
    locale=$1
    if [ "$locale" != auto ]; then
        printf '%s\n' "$KEYBOARDS" | cut -d: -f1 | grep -qxF "$locale" \
            || die "unknown keyboard layout: $locale"
    fi
    want=$(declared keyboard)
    [ -z "$want" ] || [ "$want" = "$locale" ] \
        || die "your configuration sets the keyboard layout to $want (remarkable.localeSettings.keyboardLayout)"
    [ -f "$XOCHITL_CONF" ] || die "$XOCHITL_CONF is missing"
    current=$(current_keyboard)
    [ "${current:-auto}" != "$locale" ] || return 0
    log "Setting the keyboard layout to $locale"
    # xochitl saves its settings the same way (a new file, renamed), and
    # reads them again when the file changes
    # (the key goes at the end of [General], before its blank lines)
    awk -v locale="$locale" '
        function add() { if (!done && locale != "auto") print "InputLocale=" locale; done = 1 }
        /^\[/ { if (general) add(); printf "%s", blanks; blanks = ""
                general = ($0 == "[General]"); seen = seen || general }
        general && /^InputLocale=/ { next }
        general && /^$/ { blanks = blanks "\n"; next }
        { printf "%s", blanks; blanks = ""; print }
        END { if (general) add(); else if (!seen && locale != "auto") { print "[General]"; add() }
              printf "%s", blanks }
    ' "$XOCHITL_CONF" > "$XOCHITL_CONF.locale-settings"
    mv -f "$XOCHITL_CONF.locale-settings" "$XOCHITL_CONF"
}

check_tablet
case "${1:-}" in
    status) status ;;
    zones) zones ;;
    timezone) [ $# -eq 2 ] || die "usage: $0 timezone ZONE"; set_timezone "$2" ;;
    keyboard) [ $# -eq 2 ] || die "usage: $0 keyboard LOCALE|auto"; set_keyboard "$2" ;;
    *) die "usage: $0 status|zones|timezone ZONE|keyboard LOCALE|auto" ;;
esac
