#!/bin/bash
# Uji di HOME palsu; tidak menyentuh data asli.
set -e
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export HOME=$t XDG_CACHE_HOME=$t/c XDG_DATA_HOME=$t/d XDG_STATE_HOME=$t/s
mkdir -p $t/c/app $t/c/yay
echo old >$t/c/app/old; touch -d '30 days ago' $t/c/app/old
echo new >$t/c/app/new; echo pkg >$t/c/yay/pkg; touch -d '30 days ago' $t/c/yay/pkg
"$here/clean.sh" scan | grep -q '^cache|4|$'
"$here/clean.sh" clean cache
[[ ! -e $t/c/app/old && -e $t/c/app/new && -e $t/c/yay/pkg ]]
"$here/clean.sh" clean yay
[[ -d $t/c/yay && ! -e $t/c/yay/pkg ]]
! "$here/clean.sh" clean bogus 2>/dev/null
! "$here/clean.sh" remove pacman 'x; rm -rf /' 2>/dev/null
! "$here/clean.sh" remove pacman '--noconfirm' 2>/dev/null
echo OK
