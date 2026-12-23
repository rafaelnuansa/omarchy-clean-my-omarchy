#!/bin/bash
# Uji di HOME palsu dengan perintah sistem tiruan; tidak menyentuh data asli.
set -e
trap 'echo "GAGAL di baris $LINENO" >&2' ERR
clean=$(cd "$(dirname "$0")" && pwd)/clean.sh
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export HOME=$t/home XDG_CACHE_HOME=$t/luas XDG_DATA_HOME=$t/d XDG_STATE_HOME=$t/s
c=$HOME/.cache
old() { mkdir -p "$(dirname "$1")"; echo old >"$1"; touch -d '30 days ago' "$1"; }
mkdir -p "$t/bin"
for x in powerprofilesctl hyprctl omarchy-shell omarchy-toggle-idle omarchy-toggle-notification-silencing; do
  printf '#!/bin/bash\necho "%s $*" >>"%s/calls"\n[[ $1 == get ]] && echo balanced; exit 0\n' $x "$t" >"$t/bin/$x"
done
chmod +x "$t"/bin/*
export PATH=$t/bin:$PATH

# cache
old $c/app/old; old $c/yay/pkg; old $t/luas/penting
echo new >$c/app/new
"$clean" scan | grep -q '^cache|4|$'
"$clean" clean cache
[[ ! -e $c/app/old && -e $c/app/new && -e $c/yay/pkg ]]
"$clean" clean yay
[[ -d $c/yay && ! -e $c/yay/pkg ]]
[[ -e $t/luas/penting ]] # XDG_CACHE_HOME tidak pernah dipakai

# mount di dalam cache, atau di cache itu sendiri: tidak ada yang dihapus
if unshare -Urm true 2>/dev/null; then
  old $t/data/penting; old $c/app/old; old $c/yay/pkg; mkdir -p $c/mnt
  unshare -Urm bash -c 'mount --bind "$1" "$2" && ! "$3" clean cache && ! "$3" clean yay' _ $t/data $c/mnt "$clean"
  [[ -e $t/data/penting && -e $c/app/old && -e $c/yay/pkg ]]
  old $t/data/yay/pkg
  unshare -Urm bash -c 'mount --bind "$1" "$2" && ! "$3" clean cache && ! "$3" clean yay' _ $t/data $c "$clean"
  [[ -e $t/data/penting && -e $t/data/yay/pkg ]]
else
  echo "lewati uji mount: unshare tidak diizinkan"
fi

# ~/.cache berupa tautan: ditolak
mv $c $t/asli; ln -s $t/asli $c
[[ -e $t/asli/app/old ]] || old $t/asli/app/old
! "$clean" clean cache
[[ -e $t/asli/app/old ]]

# mode gaming
g=$t/s/cleanmyomarchy/gaming
"$clean" gaming on
[[ $(head -1 $g) == balanced ]]
"$clean" scan | grep -q '^gaming|1|$'
"$clean" gaming off
[[ ! -e $g && -z $(ls -A $t/s/cleanmyomarchy) ]]
# nama sudah dipakai tautan, tautan putus, atau FIFO: gagal cepat, tanpa menulis dan tanpa efek
echo aman >$t/korban
for jenis in tautan putus fifo; do
  case $jenis in
    tautan) ln -s $t/korban $g ;;
    putus) ln -s $t/baru $g ;;
    fifo) mkfifo $g ;;
  esac
  : >$t/calls
  rc=0; timeout 5 "$clean" gaming on 2>/dev/null || rc=$?
  [[ $rc == 1 ]]
  timeout 5 "$clean" gaming off
  [[ $(<$t/korban) == aman && ! -e $t/baru ]]
  ! grep -q 'set\|hyprctl\|toggle' $t/calls
  rm $g
done

! "$clean" clean bogus 2>/dev/null
! "$clean" remove pacman 'x; rm -rf /' 2>/dev/null
! "$clean" remove pacman '--noconfirm' 2>/dev/null
echo OK
