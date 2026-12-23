#!/bin/sh
# Carga inicial de PocketBase. Se corre una sola vez, antes de levantar el sitio.
# Cada servidor arranca con su propio admin y sus propias claves de sesión.
set -eu

SRC=/seed
DST=/pb/pb_data

[ -f "$SRC/data.db" ] || { echo "No encuentro data.db en la carpeta de origen." >&2; exit 1; }
if [ -e "$DST/data.db" ]; then
  echo "Ya hay datos cargados: no toco nada. Para empezar de cero, mové data/pb_data a otro lado." >&2
  exit 1
fi

printf 'Email del nuevo admin: '
read -r email
trap 'stty echo 2>/dev/null || true' EXIT
stty -echo 2>/dev/null || true
printf 'Contraseña (mínimo 10 caracteres): '
read -r pass; echo
printf 'Repetila: '
read -r pass2; echo
stty echo 2>/dev/null || true
[ "$pass" = "$pass2" ] || { echo "Las contraseñas no coinciden." >&2; exit 1; }
[ "${#pass}" -ge 10 ] || { echo "La contraseña es muy corta." >&2; exit 1; }

# Se arma en una carpeta temporal: si algo falla, no queda una base a medias.
TMP="$DST/.init"
rm -rf "$TMP"
mkdir -p "$TMP"
cp "$SRC/data.db" "$TMP/data.db"
[ ! -f "$SRC/data.db-wal" ] || cp "$SRC/data.db-wal" "$TMP/data.db-wal"
[ ! -d "$SRC/storage" ] || cp -r "$SRC/storage" "$TMP/storage"

sqlite3 "$TMP/data.db" "DELETE FROM _admins;"
for key in adminAuthToken adminPasswordResetToken adminFileToken \
           recordAuthToken recordPasswordResetToken recordEmailChangeToken \
           recordVerificationToken recordFileToken; do
  sqlite3 "$TMP/data.db" "UPDATE _params SET value = json_set(value, '\$.$key.secret', '$(openssl rand -hex 32)') WHERE key = 'settings';"
done
# Backup diario a las 4:00 UTC; conserva los últimos 7.
sqlite3 "$TMP/data.db" "UPDATE _params SET value = json_set(value, '\$.backups.cron', '0 4 * * *', '\$.backups.cronMaxKeep', 7) WHERE key = 'settings';"

/pb/pocketbase admin create "$email" "$pass" --dir "$TMP"
# PocketBase sale con código 0 aunque falle. Sin admin, cualquiera podría crear uno desde el panel.
if [ "$(sqlite3 "$TMP/data.db" 'SELECT count(*) FROM _admins;')" != 1 ]; then
  rm -rf "$TMP"
  echo "No se pudo crear el admin: no se cargó nada. Revisá el email y volvé a intentar." >&2
  exit 1
fi

[ ! -d "$TMP/storage" ] || mv "$TMP/storage" "$DST/storage"
for f in "$TMP"/*; do mv "$f" "$DST/"; done
rm -rf "$TMP"
echo "Listo: datos cargados y claves nuevas."
