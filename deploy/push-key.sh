#!/usr/bin/env bash
# Puts a key for notices (docs/PUSH.md) or for selling pearls (docs/STORE.md)
# into .env, read in base64 from the input, so that nobody else has to see it:
#   push-key.sh fcm            Firebase's service account file
#   push-key.sh apns <key ID>  Apple's .p8 file
#   push-key.sh play           Google's service account file that may see orders
#   push-key.sh iap <key ID> <issuer ID>  Apple's In-App Purchase .p8 file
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
  play) names='ORDEK_GOOGLE_PLAY_PACKAGE|ORDEK_GOOGLE_PLAY_KEY' expected='"private_key"'
    lines="ORDEK_GOOGLE_PLAY_PACKAGE=com.berkanyldrim.flaptrap"$'\n'"ORDEK_GOOGLE_PLAY_KEY=$key" ;;
  iap)
    [[ ${2:-} =~ ^[A-Z0-9]{10}$ && ${3:-} =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ ]] || { echo "Olmadı: Key ID (10 harf) ya da Issuer ID eksik." >&2; exit 1; }
    names='ORDEK_APPLE_BUNDLE_ID|ORDEK_APPLE_ISSUER_ID|ORDEK_APPLE_PURCHASE_KEY_ID|ORDEK_APPLE_PURCHASE_KEY' expected='BEGIN PRIVATE KEY'
    printf -v lines '%s\n' ORDEK_APPLE_BUNDLE_ID=com.berkanyldrim.flaptrap "ORDEK_APPLE_ISSUER_ID=$3" "ORDEK_APPLE_PURCHASE_KEY_ID=$2" "ORDEK_APPLE_PURCHASE_KEY=$key" ;;
  *) echo "Kullanım: push-key.sh fcm | apns <kimlik> | play | iap <Key ID> <Issuer ID>" >&2; exit 1 ;;
esac
if ! base64 -d <<< "$key" 2>/dev/null | grep -c -- "$expected" >/dev/null; then
  echo "Olmadı, hiçbir şey değişmedi: bu dosya beklenen anahtar değil." >&2
  exit 1
fi

start() { docker compose up -d --no-build --no-deps --wait flaptrap-api; }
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
