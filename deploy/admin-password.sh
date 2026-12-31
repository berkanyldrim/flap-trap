#!/usr/bin/env bash
# Sets the admin panel's password (docs/DEPLOY.md). Run it by hand on the
# server: it asks for one, or makes a long one and shows it once. The game
# server restarts, so matches being played end.
set -euo pipefail
cd "$(dirname "$0")"

read -rsp "Panel şifresi (yazarken görünmez; boş bırakırsan ben üretirim): " password
echo
if [ -z "$password" ]; then
  password=$(openssl rand -base64 32 | tr '+/' '-_')
  echo "Şifren: $password"
fi
if ! [[ $password =~ ^[A-Za-z0-9_=-]{16,}$ ]]; then
  echo "Olmadı, hiçbir şey değişmedi: en az 16 karakter; yalnız İngilizce harf, rakam, _ - =" >&2
  exit 1
fi
umask 077
grep -v '^ORDEK_ADMIN_PASSWORD=' .env > .env.new
printf '\nORDEK_ADMIN_PASSWORD=%s\n' "$password" >> .env.new
mv .env.new .env
docker compose up -d --no-build --no-deps --wait noobducky-api
echo "Tamam. https://flaptrap.site/admin/ adresine admin kullanıcı adı ve bu şifreyle gir."
