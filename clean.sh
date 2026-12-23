#!/bin/bash
# Backend Clean My Omarchy. Output scan/apps dibatasi "|" agar mudah dibaca QML.
export LC_ALL=C
# Sengaja bukan XDG_CACHE_HOME: nilai yang terlalu luas bisa menghapus data lain
CACHE="$(realpath -- "$HOME")/.cache"
TRASH="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/cleanmyomarchy"
GAMING="$STATE/gaming"

# Folder asli milik sendiri, bukan mount dan tanpa mount di dalamnya (-xdev tidak mengenali bind mount)
cache_ok() {
  local mounts
  [[ -d $CACHE && ! -L $CACHE && -O $CACHE ]] || return 1
  mounts=$(findmnt -lno TARGET) || return 1
  [[ $'\n'$mounts$'\n' != *$'\n'"$CACHE"[/$'\n']* ]]
}
# File cache yang tidak dibaca/diubah 7 hari; yay dihitung terpisah
old_cache() { cache_ok && find "$CACHE" -xdev -type f ! -path "$CACHE/yay/*" -atime +7 -mtime +7 "$@"; }
dir_bytes() { [[ -d $1 ]] && du -sb "$1" 2>/dev/null | cut -f1 || echo 0; }
to_bytes() { numfmt --from=iec "${1:-0}" 2>/dev/null || echo 0; }

scan() {
  local n s orphans
  echo "cache|$(old_cache -printf '%s\n' 2>/dev/null | awk '{s+=$1} END {printf "%.0f", s}')|"
  echo "trash|$(dir_bytes "$TRASH/files")|"
  echo "yay|$(dir_bytes "$CACHE/yay")|"
  s=$(paccache -dk2 2>/dev/null | sed -n 's/.*disk space saved: \([0-9.]*\) \([KMGT]\)\?i\?B.*/\1\2/p')
  echo "pacman|$(to_bytes "$s")|"
  s=$(to_bytes "$(journalctl --disk-usage 2>/dev/null | grep -o '[0-9.]*[KMGT]' | head -1)")
  n=$((s - 100 * 1024 * 1024))
  echo "journal|$((n > 0 ? n : 0))|"
  orphans=$(pacman -Qtdq 2>/dev/null)
  if [[ -n $orphans ]]; then
    s=$(pacman -Qi $orphans | awk -F': ' '/^Installed Size/ {split($2,a," "); m=a[2]~/^K/?1024:a[2]~/^M/?1048576:a[2]~/^G/?1073741824:1; t+=a[1]*m} END {printf "%.0f", t}')
    echo "orphans|$s|$(echo $orphans)"
  else
    echo "orphans|0|"
  fi
  local t=()
  read -r -a t <<<"$(free -b | awk '/^Mem:/ {print $2, $7}')"
  echo "ram|${t[0]}|${t[1]}"
  read -r -a t <<<"$(df -B1 --output=size,avail / | tail -1)"
  echo "disk|${t[0]}|${t[1]}"
  echo "profile|$(powerprofilesctl get 2>/dev/null)|"
  echo "gaming|$(gaming_on && echo 1 || echo 0)|"
}

clean() {
  local id failed=0 orphans
  for id in "$@"; do
    case $id in
      cache) cache_ok || failed=1; old_cache -delete 2>/dev/null ;;
      trash) gio trash --empty || failed=1 ;;
      yay) [[ -d $CACHE/yay ]] && { cache_ok && find "$CACHE/yay" -xdev -mindepth 1 -delete || failed=1; } ;;
      pacman) pkexec paccache -rk2 || failed=1 ;;
      journal) pkexec journalctl --vacuum-size=100M || failed=1 ;;
      orphans)
        orphans=$(pacman -Qtdq)
        [[ -z $orphans ]] || pkexec pacman -Rns --noconfirm $orphans || failed=1 ;;
      *) echo "unknown: $id" >&2; failed=1 ;;
    esac
  done
  return $failed
}

# Aplikasi yang dipasang sendiri: nama|byte|sumber, terbesar dulu
apps() {
  {
    pacman -Qqe | xargs -r pacman -Qi | awk -F': ' '
      /^Name / {n=$2}
      /^Installed Size/ {split($2,a," "); m=a[2]~/^K/?1024:a[2]~/^M/?1048576:a[2]~/^G/?1073741824:1; printf "%s|%.0f|pacman\n", n, a[1]*m}'
    flatpak list --app --columns=application,size 2>/dev/null | while IFS=$'\t' read -r n s; do
      s=${s//[^0-9.kMGB]/}; s=${s%B}
      echo "$n|$(numfmt --from=si "${s^^}" 2>/dev/null || echo 0)|flatpak"
    done
  } | sort -t'|' -k2 -nr
}

# Konfirmasi tetap dilakukan pengguna di terminal
remove() {
  [[ $2 =~ ^[A-Za-z0-9@_+][A-Za-z0-9@._+-]*$ ]] || { echo "invalid name" >&2; return 1; }
  case $1 in
    pacman) omarchy-launch-floating-terminal-with-presentation "sudo pacman -Rns $2" ;;
    flatpak) omarchy-launch-floating-terminal-with-presentation "flatpak uninstall $2" ;;
    *) return 1 ;;
  esac
}

dnd() { omarchy-shell notifications isDnd 2>/dev/null; }

# Hanya berkas biasa milik sendiri; tautan, FIFO, dll. diabaikan
gaming_on() { [[ -f $GAMING && ! -L $GAMING && -O $GAMING ]]; }

gaming() {
  local tmp profile="" was_dnd="" was_awake=""
  if [[ $1 == on ]]; then
    gaming_on && return 0 # jangan timpa keadaan asli
    mkdir -p "$STATE" && [[ ! -L $STATE && -O $STATE ]] && tmp=$(mktemp "$STATE/.gaming.XXXXXX") || return 1
    profile=$(powerprofilesctl get 2>/dev/null)
    was_dnd=$(dnd)
    [[ -f $HOME/.local/state/omarchy/indicators/stay-awake ]] && was_awake=1
    printf '%s\n' "$profile" "$was_dnd" "$was_awake" >"$tmp"
    # ln gagal bila nama itu sudah ada dalam bentuk apa pun, dan tidak mengikuti tautan
    ln -T -- "$tmp" "$GAMING" || { rm -f -- "$tmp"; return 1; }
    rm -f -- "$tmp"
    powerprofilesctl set performance 2>/dev/null
    hyprctl eval 'hl.config({ animations = { enabled = false }, decoration = { blur = { enabled = false }, shadow = { enabled = false } } })' >/dev/null
    [[ $was_dnd == off ]] && omarchy-toggle-notification-silencing
    omarchy-toggle-idle stay-awake >/dev/null
  else
    gaming_on || return 0
    { read -r profile; read -r was_dnd; read -r was_awake; } <"$GAMING"
    [[ -n $profile ]] && powerprofilesctl set "$profile"
    hyprctl reload >/dev/null
    [[ $was_dnd == off && $(dnd) == on ]] && omarchy-toggle-notification-silencing
    [[ -n $was_awake ]] || omarchy-toggle-idle allow-idle >/dev/null
    rm -f -- "$GAMING"
  fi
}

case $1 in
  scan | apps) "$1" ;;
  clean | remove | gaming) "$@" ;;
  *) echo "usage: clean.sh scan|apps|clean ID..|remove SRC NAME|gaming on|off" >&2; exit 1 ;;
esac
