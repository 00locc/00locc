#!/usr/bin/env bash
# tv-debloat.sh: remove ads and bloat from Android TV, Google TV and Fire TV over ADB,
# and make it feel faster. Apps and settings it changes are logged and can be undone with
# `restore`. Compiling apps and clearing caches (boost, speed) can't be undone that way.
#
# Usage:  ./tv-debloat.sh <command> [options]
# Run    ./tv-debloat.sh help    for the full list.

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LISTS_DIR="$SCRIPT_DIR/lists"
BACKUP_DIR="$SCRIPT_DIR/backups"
TARGET_FILE="$SCRIPT_DIR/.tv_target"
ADB="${ADB:-adb}"

# Packages that are never touched, even if a list names them. Disabling these
# can leave the TV without a home screen, settings, keyboard or app store.
NEVER_TOUCH="
android
com.android.systemui
com.android.settings
com.android.tv.settings
com.android.providers.settings
com.android.providers.media
com.android.packageinstaller
com.android.vending
com.android.webview
com.google.android.webview
com.google.android.gms
com.google.android.gsf
com.google.android.tvlauncher
com.google.android.leanbacklauncher
com.google.android.apps.tv.launcherx
com.google.android.tungsten.setupwraith
com.google.android.leanback.ime
com.google.android.inputmethod.latin
com.google.android.tv.remote.service
com.amazon.tv.launcher
com.amazon.tv.settings
com.amazon.tv.settings.v2
com.amazon.tv.ime
com.amazon.tv.oobe
com.amazon.webview
com.amazon.wifilocker
com.amazon.device.sync
"

# ---------- output helpers ----------
if [ -t 1 ]; then
  B=$'\033[1m'; G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; D=$'\033[2m'; N=$'\033[0m'
else
  B=""; G=""; Y=""; R=""; D=""; N=""
fi
say()  { printf '%s\n' "$*"; }
ok()   { printf '%s✔%s %s\n' "$G" "$N" "$*"; }
warn() { printf '%s!%s %s\n' "$Y" "$N" "$*"; }
die()  { printf '%s✘ %s%s\n' "$R" "$*" "$N" >&2; exit 1; }

# ---------- adb helpers ----------
serial() { [ -f "$TARGET_FILE" ] && cat "$TARGET_FILE" || true; }

a() {
  local s; s="$(serial)"
  if [ -n "$s" ]; then "$ADB" -s "$s" "$@"; else "$ADB" "$@"; fi
}

# Run a shell command on the TV; strips Windows-style line endings.
tv() { a shell "$@" </dev/null 2>&1 | tr -d '\r'; }

need_adb() {
  command -v "$ADB" >/dev/null 2>&1 || die "adb not found. Install Android platform-tools first (see README.md)."
}

need_device() {
  need_adb
  local state
  state="$(a get-state 2>/dev/null | tr -d '\r')"
  case "$state" in
    device) return 0 ;;
    *)
      if a devices 2>/dev/null | grep -q unauthorized; then
        die "The TV is refusing the connection. Look at the TV screen, tick 'Always allow' and press OK, then try again."
      fi
      die "No TV connected. Run: ./tv-debloat.sh connect <tv-ip-address>"
      ;;
  esac
}

is_fire_tv() {
  local man; man="$(tv getprop ro.product.manufacturer)"
  case "$man" in *[Aa]mazon*) return 0 ;; esac
  return 1
}

device_label() {
  local model; model="$(tv getprop ro.product.model | tr ' /' '__')"
  [ -n "$model" ] || model="tv"
  printf '%s' "$model"
}

state_dir() {
  local d="$BACKUP_DIR/$(device_label)"
  mkdir -p "$d"
  printf '%s' "$d"
}

# Read a list file: first word of each non-comment line.
read_list() {
  [ -f "$1" ] || return 0
  sed -e 's/#.*//' "$1" | awk 'NF { print $1 }'
}

list_desc() {
  # Prints the comment for a package in a list file.
  grep -E "^[[:space:]]*$2([[:space:]]|$)" "$1" 2>/dev/null | head -n1 | sed -n 's/.*#[[:space:]]*//p'
}

is_protected() { printf '%s\n' "$NEVER_TOUCH" | grep -qx "$1"; }

lists_for() {
  # $1 = tier (safe|extra). Prints the list files that apply to this TV.
  local tier="$1" plat
  if is_fire_tv; then plat="fire-tv"; else plat="android-tv"; fi
  printf '%s\n' "$LISTS_DIR/$plat-safe.txt"
  [ "$tier" = "extra" ] && printf '%s\n' "$LISTS_DIR/$plat-extra.txt"
  printf '%s\n' "$LISTS_DIR/custom.txt"
}

# ---------- commands ----------
cmd_connect() {
  need_adb
  local ip="${1:-}"
  [ -n "$ip" ] || die "Give the TV's IP address, e.g. ./tv-debloat.sh connect 192.168.1.42"
  case "$ip" in *:*) ;; *) ip="$ip:5555" ;; esac
  say "Connecting to $ip ..."
  say "${D}If a prompt appears on the TV, tick 'Always allow from this computer' and press OK.${N}"
  "$ADB" connect "$ip" | tr -d '\r'
  printf '%s' "$ip" > "$TARGET_FILE"
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    if [ "$(a get-state 2>/dev/null | tr -d '\r')" = "device" ]; then
      ok "Connected to $(tv getprop ro.product.manufacturer) $(tv getprop ro.product.model)"
      return 0
    fi
    sleep 2
  done
  die "Couldn't connect. Check that the TV is on, on the same Wi-Fi, and has network/USB debugging turned on, and approve the prompt on the TV."
}

cmd_info() {
  need_device
  local plat="Android TV / Google TV"
  is_fire_tv && plat="Fire TV"
  say "${B}TV:${N}       $(tv getprop ro.product.manufacturer) $(tv getprop ro.product.model)"
  say "${B}Platform:${N} $plat"
  say "${B}Android:${N}  $(tv getprop ro.build.version.release) (SDK $(tv getprop ro.build.version.sdk))"
  local fos; fos="$(tv getprop ro.build.version.name)"
  [ -n "$fos" ] && say "${B}Build:${N}    $fos"
  say "${B}Apps:${N}     $(tv pm list packages | grep -c '^package:') installed, $(tv pm list packages -d | grep -c '^package:') disabled"
  say "${B}Free RAM:${N} $(tv cat /proc/meminfo | awk '/MemAvailable/ { printf "%d MB", $2/1024 }')"
}

cmd_backup() {
  need_device
  local d; d="$(state_dir)/backup-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$d"
  tv pm list packages -f   > "$d/packages-all.txt"
  tv pm list packages -d   > "$d/packages-disabled.txt"
  tv pm list packages -3   > "$d/packages-user-installed.txt"
  {
    for k in window_animation_scale transition_animation_scale animator_duration_scale private_dns_mode private_dns_specifier; do
      printf '%s=%s\n' "$k" "$(tv settings get global "$k")"
    done
  } > "$d/settings.txt"
  ok "Backup saved to ${d#$SCRIPT_DIR/}"
}

cmd_scan() {
  need_device
  local installed enabled tier f p mark desc
  installed="$(tv pm list packages | sed 's/^package://')"
  enabled="$(tv pm list packages -e | sed 's/^package://')"
  for tier in safe extra; do
    say ""
    if [ "$tier" = safe ]; then say "${B}Safe to remove${N} ${D}(ads, tracking, unused extras)${N}"
    else say "${B}Optional${N} ${D}(features some people use: check before removing)${N}"; fi
    local found=0
    for f in $(lists_for "$tier"); do
      case "$tier:${f##*/}" in extra:*-safe.txt|extra:custom.txt) continue ;; esac
      for p in $(read_list "$f"); do
        printf '%s\n' "$installed" | grep -qx "$p" || continue
        found=1
        if printf '%s\n' "$enabled" | grep -qx "$p"; then mark="${Y}active${N}  "; else mark="${G}disabled${N}"; fi
        desc="$(list_desc "$f" "$p")"
        printf '  %s  %-48s %s%s%s\n' "$mark" "$p" "$D" "$desc" "$N"
      done
    done
    [ "$found" = 1 ] || say "  ${D}(none found on this TV)${N}"
  done

  say ""
  say "${B}Other suspicious-looking apps${N} ${D}(not in any list; review and add to lists/custom.txt if you want them gone)${N}"
  local known; known="$(for f in "$LISTS_DIR"/*.txt; do read_list "$f"; done)"
  local hits
  hits="$(printf '%s\n' "$enabled" | grep -Ei 'ads?($|\.)|advert|promo|sponsor|recommend|analytic|telemetry|tracking|metrics|feedback|crash|survey|offer|store\.demo|retail|demo' || true)"
  local shown=0
  for p in $hits; do
    printf '%s\n' "$known" | grep -qx "$p" && continue
    is_protected "$p" && continue
    printf '  %-56s\n' "$p"; shown=1
  done
  [ "$shown" = 1 ] || say "  ${D}(nothing obvious)${N}"
  say ""
  say "Next: ${B}./tv-debloat.sh clean${N}  (or ${B}clean --extra${N} to include the optional list)"
}

disable_pkg() {
  local p="$1" log="$2" out
  out="$(tv pm disable-user --user 0 "$p")"
  if printf '%s' "$out" | grep -q "disabled-user"; then
    printf 'disabled %s\n' "$p" >> "$log"; ok "Disabled  $p"; return 0
  fi
  # Some TVs (notably Fire TV) block disabling system apps. Removing the app for
  # the current user keeps it on the system partition, so it can be brought back.
  out="$(tv pm uninstall -k --user 0 "$p")"
  if printf '%s' "$out" | grep -q "Success"; then
    printf 'uninstalled %s\n' "$p" >> "$log"; ok "Removed   $p"; return 0
  fi
  warn "Skipped   $p ${D}(TV refused: $(printf '%s' "$out" | head -n1))${N}"
  return 1
}

cmd_clean() {
  need_device
  local tier=safe yes=0 dry=0 arg
  for arg in "$@"; do
    case "$arg" in
      --extra) tier=extra ;;
      --yes|-y) yes=1 ;;
      --dry-run|-n) dry=1 ;;
      *) die "Unknown option for clean: $arg" ;;
    esac
  done

  local enabled f p todo=""
  enabled="$(tv pm list packages -e | sed 's/^package://')"
  for f in $(lists_for "$tier"); do
    for p in $(read_list "$f"); do
      if is_protected "$p"; then warn "Not touching $p: it's essential to the TV"; continue; fi
      printf '%s\n' "$enabled" | grep -qx "$p" || continue
      case " $todo " in *" $p "*) continue ;; esac
      todo="$todo $p"
    done
  done

  if [ -z "${todo// /}" ]; then ok "Nothing to remove: this TV is already clean for the '$tier' list."; return 0; fi

  say "${B}These will be turned off:${N}"
  for p in $todo; do say "  - $p"; done
  if [ "$dry" = 1 ]; then say "${D}(dry run: nothing changed)${N}"; return 0; fi
  if [ "$yes" != 1 ]; then
    printf 'Continue? Everything can be undone with ./tv-debloat.sh restore  [y/N] '
    read -r ans; case "$ans" in y|Y|yes|YES) ;; *) say "Cancelled."; return 0 ;; esac
  fi

  cmd_backup >/dev/null
  local log; log="$(state_dir)/changes.log"
  local n=0
  for p in $todo; do disable_pkg "$p" "$log" && n=$((n + 1)); done
  say ""
  ok "$n apps turned off. Changes logged to ${log#$SCRIPT_DIR/}"
  say "${D}Restart the TV to free up memory: ./tv-debloat.sh reboot${N}"
}

cmd_speed() {
  need_device
  local scale="0.5"
  [ "${1:-}" = "--off" ] && scale="0"
  [ "${1:-}" = "--reset" ] && scale="1"
  local log; log="$(state_dir)/changes.log"
  if ! grep -q '^setting window_animation_scale' "$log" 2>/dev/null; then
    for k in window_animation_scale transition_animation_scale animator_duration_scale; do
      printf 'setting %s %s\n' "$k" "$(tv settings get global "$k")" >> "$log"
    done
  fi
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do
    tv settings put global "$k" "$scale" >/dev/null
  done
  ok "Animation speed set to ${scale}x ${D}(menus feel snappier)${N}"
  if [ "$scale" != 1 ]; then
    tv pm trim-caches 999G >/dev/null && ok "Cleared app caches"
    say "${D}Optimising apps in the background (can take a few minutes, the TV stays usable)...${N}"
    tv cmd package bg-dexopt-job >/dev/null 2>&1 && ok "Apps optimised" || warn "App optimisation not supported on this TV, skipped"
  fi
}

free_ram() { tv cat /proc/meminfo | awk '/MemAvailable/ { printf "%d", $2/1024 }'; }

# How Android currently runs an app: speed, speed-profile, verify, run-from-apk, ...
compile_state() { tv dumpsys package "$1" | sed -n 's/.*\[status=\([^]]*\)\].*/\1/p' | head -n1; }

# Pre-compile streaming apps to native code. A freshly installed or updated app
# starts out half-interpreted and only gets optimised when the TV is idle, which
# on a Fire Stick can take days: that's the lag a new app has that an old one doesn't.
#
# Uses speed-profile (only the code you actually use) and no -f. Compiling everything
# (-m speed -f) can hit the TV's 9.5 minute limit on slow TVs, and that failure can leave
# the app with no compiled code at all, slower than before.
cmd_boost() {
  need_device
  local pkgs="" p out n=0 found=0 t0 t1 installed
  if [ $# -gt 0 ]; then pkgs="$*"; else pkgs="$(read_list "$LISTS_DIR/boost.txt")"; fi
  installed="$(tv pm list packages | sed 's/^package://')"
  say "${B}Compiling streaming apps for speed${N} ${D}(a few minutes per app; the TV may be slow meanwhile, so don't run this while watching)${N}"
  for p in $pkgs; do
    if ! printf '%s\n' "$installed" | grep -qx "$p"; then
      [ $# -gt 0 ] && warn "Not installed: $p"
      continue
    fi
    found=1
    if [ "$(compile_state "$p")" = speed ]; then ok "Already fast $p"; n=$((n + 1)); continue; fi
    t0=$(date +%s)
    out="$(tv cmd package compile -m speed-profile "$p")"
    t1=$(date +%s)
    if printf '%s' "$out" | grep -q "Success"; then
      ok "Boosted  $p ${D}($((t1 - t0))s, now: $(compile_state "$p"))${N}"; n=$((n + 1))
    else
      warn "Couldn't boost $p ${D}($(printf '%s' "$out" | head -n1); now: $(compile_state "$p"))${N}"
    fi
  done
  [ "$found" = 1 ] || { warn "None of the apps in lists/boost.txt are installed. Add your app's package name there, or run: ./tv-debloat.sh boost <package>"; return 1; }
  [ "$n" -gt 0 ] || { warn "No apps could be boosted"; return 1; }
  local before; before="$(free_ram)"
  tv am kill-all >/dev/null
  ok "Closed apps running in the background ${D}(free memory ${before} MB → $(free_ram) MB)${N}"
  say "${D}New app? Use it for a few minutes before boosting, so the TV knows which parts to compile.${N}"
  say "${D}Run boost again after an app updates: updates throw the compiled code away.${N}"
}

# Show what's using memory. On a Fire Stick, apps that keep running in the background are the main cause of lag.
cmd_memory() {
  need_device
  say "${B}Free memory:${N} $(free_ram) MB"
  say ""
  say "${B}Biggest memory users right now${N}"
  tv dumpsys meminfo | awk '
    /Total PSS by process:|Total RSS by process:/ { on = 1; next }
    on && /^$/ { exit }
    on {
      sub(/^[ \t]+/, "")
      kb = $1; gsub(/[,K:]/, "", kb)
      name = $2
      if (kb + 0 > 0) printf "  %6d MB  %s\n", kb / 1024, name
    }' | head -n 12
  say ""
  say "${D}Anything near the top that you don't use? Add it to lists/custom.txt and run: ./tv-debloat.sh clean${N}"
}

cmd_adblock() {
  need_device
  local sdk; sdk="$(tv getprop ro.build.version.sdk)"
  [ "${sdk:-0}" -ge 28 ] 2>/dev/null || die "Private DNS needs Android 9 or newer; this TV is SDK $sdk. Use router-level DNS instead (see README.md)."
  local host
  case "${1:-adguard}" in
    adguard)   host="dns.adguard-dns.com" ;;
    mullvad)   host="adblock.dns.mullvad.net" ;;
    nextdns)   [ -n "${2:-}" ] || die "Usage: adblock nextdns <your-config-id>"; host="$2.dns.nextdns.io" ;;
    off)
      tv settings put global private_dns_mode opportunistic >/dev/null
      tv settings delete global private_dns_specifier >/dev/null
      ok "Ad-blocking DNS turned off"; return 0 ;;
    *) die "Unknown provider '${1}'. Use: adguard, mullvad, nextdns <id>, or off" ;;
  esac
  local log; log="$(state_dir)/changes.log"
  if ! grep -q '^setting private_dns_mode' "$log" 2>/dev/null; then
    printf 'setting private_dns_mode %s\n' "$(tv settings get global private_dns_mode)" >> "$log"
    printf 'setting private_dns_specifier %s\n' "$(tv settings get global private_dns_specifier)" >> "$log"
  fi
  tv settings put global private_dns_specifier "$host" >/dev/null
  tv settings put global private_dns_mode hostname >/dev/null
  ok "Ad-blocking DNS on: $host"
  say "${D}This blocks ad and tracking servers for every app on the TV. If an app stops loading, run: ./tv-debloat.sh adblock off${N}"
}

cmd_restore() {
  need_device
  local log; log="$(state_dir)/changes.log"
  [ -f "$log" ] || die "No changes recorded for this TV, so there's nothing to restore."
  local only="${1:-}" kind p val n=0
  while read -r kind p val; do
    [ -n "$only" ] && [ "$p" != "$only" ] && continue
    case "$kind" in
      disabled)    tv pm enable "$p" >/dev/null && ok "Re-enabled  $p" && n=$((n + 1)) ;;
      uninstalled) { tv cmd package install-existing "$p" | grep -q -i "installed" || tv pm install-existing "$p" >/dev/null; } && ok "Reinstalled $p" && n=$((n + 1)) ;;
      setting)
        if [ -z "$val" ] || [ "$val" = "null" ]; then tv settings delete global "$p" >/dev/null
        else tv settings put global "$p" "$val" >/dev/null; fi
        ok "Restored setting $p" ;;
    esac
  done < "$log"
  if [ -z "$only" ]; then
    mv "$log" "$log.restored-$(date +%Y%m%d-%H%M%S)"
  else
    grep -v " $only\( \|\$\)" "$log" > "$log.tmp"; mv "$log.tmp" "$log"
  fi
  ok "Restore done ($n apps brought back). Restart the TV: ./tv-debloat.sh reboot"
}

cmd_all() {
  need_device
  cmd_info; say ""
  cmd_clean "$@" || return 1; say ""
  cmd_speed; say ""
  cmd_boost || true; say ""
  cmd_adblock adguard; say ""
  say "${B}All done.${N} Restart the TV to finish: ./tv-debloat.sh reboot"
}

cmd_help() {
  cat <<EOF
${B}tv-debloat${N}: remove ads and bloat from Android TV, Google TV and Fire TV, and make it faster.

${B}Getting started${N}
  connect <tv-ip>        Connect to the TV over Wi-Fi (turn on network debugging first, see README)
  info                   Show TV model, Android version, app count and free memory
  scan                   List bloat found on this TV without changing anything

${B}Clean up${N}
  clean [--extra] [--dry-run] [--yes]
                         Turn off ads, tracking and bloat apps. --extra also removes optional
                         features like voice assistant and Chromecast (scan shows which)
  speed [--off|--reset]  Faster animations (0.5x; --off = none), clear caches, optimise apps
  boost [package ...]    Pre-compile streaming apps (lists/boost.txt) so they stop lagging, then free memory
  memory                 Show free memory and which apps are using the most
  adblock [adguard|mullvad|nextdns <id>|off]
                         Block ad and tracking servers for the whole TV with private DNS
  all [--extra] [--yes]  clean + speed + boost + adblock in one go

${B}Safety${N}
  backup                 Save the current app list and settings
  restore [package]      Bring back apps and settings this script changed (or just one package).
                         Doesn't undo boost or cleared caches
  reboot                 Restart the TV

Your own additions go in lists/custom.txt, one package name per line.
EOF
}

main() {
  local c="${1:-help}"; [ $# -gt 0 ] && shift
  case "$c" in
    connect) cmd_connect "$@" ;;
    info)    cmd_info ;;
    scan)    cmd_scan ;;
    backup)  cmd_backup ;;
    clean)   cmd_clean "$@" ;;
    speed)   cmd_speed "$@" ;;
    boost)   cmd_boost "$@" ;;
    memory)  cmd_memory ;;
    adblock) cmd_adblock "$@" ;;
    all)     cmd_all "$@" ;;
    restore) cmd_restore "$@" ;;
    reboot)  need_device; a reboot; ok "TV is restarting" ;;
    help|-h|--help) cmd_help ;;
    *) die "Unknown command '$c'. Run ./tv-debloat.sh help" ;;
  esac
}

main "$@"
