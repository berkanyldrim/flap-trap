#!/usr/bin/env bash
# Puts a key for notices on the phone into .env (docs/PUSH.md), read in base64
# from the input, so that nobody else has to see it:
#   push-key.sh fcm            Firebase's service account file
#   push-key.sh apns <key ID>  Apple's .p8 file
# The game server restarts, so matches being played end. If it does not start
# with the key, the old settings come back.
set -euo pipefail
cd "$(dirname "$0")"

key=$(tr -cd 'A-Za-z0-9+/=') # Windows adds line ends
case "${1:-}" in
  fcm) names='ORDEK_FCM_KEY' expected='"private_key"' lines="ORDEK_FCM_KEY=$key" ;;
  apns)
    [[ ${2:-} =~ ^[A-Z0-9]{10}$ ]] || { echo "Olmadı: anahtarın 10 harflik kimliği eksik." >&2; exit 1; }
    names='ORDEK_APNS_KEY|ORDEK_APNS_KEY_ID' expected='BEGIN PRIVATE KEY' lines="ORDEK_APNS_KEY=$key"$'\n'"ORDEK_APNS_KEY_ID=$2" ;;
  *) echo "Kullanım: push-key.sh fcm | apns <kimlik>" >&2; exit 1 ;;
esac
if ! base64 -d <<< "$key" 2>/dev/null | grep -c -- "$expected" >/dev/null; then
  echo "Olmadı, hiçbir şey değişmedi: bu dosya beklenen anahtar değil." >&2
  exit 1
fi

start() { docker compose up -d --no-build --no-deps --wait noobducky-api; }
umask 077
{ grep -vE "^($names)=" .env; printf '\n%s\n' "$lines"; } > .env.new
cp -p .env .env.old
mv .env.new .env
if ! start; then
  mv .env.old .env
  start
  echo "Olmadı: sunucu bu anahtarla açılmadı, eski ayarlara döndüm." >&2
  exit 1
fi
rm .env.old
echo "Tamam, anahtar sunucuda."
