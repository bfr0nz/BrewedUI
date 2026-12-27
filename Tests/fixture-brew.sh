#!/bin/bash
# Only available to the temporary integration build. Never delegate to Homebrew.
set -eu
cd "$(dirname "$0")"
test -f .fixture || exit 60
test "$HOMEBREW_NO_AUTO_UPDATE" = 1 && test "$HOMEBREW_NO_ANALYTICS" = 1 || exit 61
echo "$*" >> calls
case "$1" in
config)
  if [[ -f hang ]]; then
    sleep 30
    exit 0
  fi
  if [[ -f flood ]]; then
    head -c 200000 /dev/zero >&2
    head -c 200000 /dev/zero
    exit 0
  fi
  echo 'HOMEBREW_VERSION: 7.0.22' ;;
info)
  if [[ "$*" == *--installed* ]]; then
    if [[ -f malformed ]]; then echo 'invalid'; exit 0; fi
    if [[ ! -f managed ]]; then echo '{"casks":[]}'; exit 0; fi
    version=$(cat managed)
    pinned=false
    if [[ -f pinned ]]; then pinned=true; fi
    sed "s/\"installed\":null/\"installed\":\"$version\",\"pinned\":$pinned/" catalog
  else
    cat catalog
  fi ;;
outdated)
  if [[ -f offline ]]; then echo 'Warning: Download failed. Using cached data.' >&2; fi
  if [[ -f managed && $(cat managed) = 1 ]]; then echo '{"casks":[{"name":"sample-app"}]}'; else echo '{"casks":[]}'; fi ;;
install)
  test "$HOMEBREW_NO_INSTALL_UPGRADE" = 1 && test "$HOMEBREW_NO_INSTALL_CLEANUP" = 1 || exit 62
  if [[ "$*" == *--dry-run* ]]; then
    echo '==> Would install 1 cask:'
    echo sample-app
    if [[ -f changed ]]; then echo 'Additional dependency'; fi
  else
    if [[ -f fail ]]; then echo 'Installer refused' >&2; exit 1; fi
    if [[ -f unconfirmed ]]; then exit 0; fi
    if [[ "$*" == *--adopt* ]]; then test -f Applications/Sample.app/Contents/Info.plist; fi
    echo 1 > managed
  fi ;;
pin) touch pinned ;;
unpin) unlink pinned ;;
reinstall)
  test "$HOMEBREW_NO_INSTALL_UPGRADE" = 1 && test "$HOMEBREW_NO_INSTALL_CLEANUP" = 1 || exit 65
  touch reinstalled
  echo 2 > managed ;;
uninstall)
  test "$HOMEBREW_NO_AUTOREMOVE" = 1 || exit 66
  if [[ "$*" == *--zap* ]]; then touch zapped; fi
  rm -f managed ;;
bundle)
  test "$2" = dump && test "$3" = --cask && test "$4" = --file=- || exit 67
  echo 'Warning: harmless stderr note' >&2
  echo 'cask "sample-app"' ;;
tap-info)
  echo '[{"name":"example/tap","official":false,"trusted":false,"remote":"https://github.com/example/tap","cask_tokens":["example/tap/sample-app"],"formula_names":[]}]' ;;
upgrade) test ! -f pinned; echo 2 > managed ;;
update) touch updated ;;
cleanup)
  test "$HOMEBREW_NO_AUTOREMOVE" = 1 || exit 63
  if [[ "$*" == *--dry-run* ]]; then echo 'This operation would free approximately 5MB of disk space.'; else touch cleaned; fi ;;
doctor) echo 'Warning: test advisory' >&2; exit 1 ;;
missing) echo 'missing test package' >&2; exit 1 ;;
autoremove) test "$2" = --dry-run; echo 'Would autoremove example' ;;
--cache) pwd ;;
*) exit 64 ;;
esac
