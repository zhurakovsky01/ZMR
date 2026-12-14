#!/bin/bash
# Zecnero (ZMR) для HiveOS: ставит xmrig-zecnero в слот xmrig-new 6.25.0.
# Запуск: sudo bash zmr.sh
# Порядок не важен: можно сначала применить полётник ZMR (xmrig-new, Ver 6.25.0),
# можно сначала запустить скрипт — он дождётся, пока HiveOS скачает 6.25.0.

VER_DIR=/hive/miners/xmrig-new/xmrig/6.25.0
BIN=$VER_DIR/xmrig
URL=https://downloads.zecnero.org/mainnet-v1.0.0
PKG=xmrig-zecnero-linux-x86_64.tar.xz
WORK=/tmp/zecnero
WAIT_MAX=900
MINER=$(command -v miner || echo /hive/bin/miner)

say() { echo -e "\e[1;32m[ZMR]\e[0m $*"; }
die() { echo -e "\e[1;31m[ZMR] ОШИБКА:\e[0m $*"; exit 1; }

[ "$(id -u)" -eq 0 ] || die "запусти через sudo: sudo bash $0"

# 1. Скачать и проверить xmrig-zecnero
rm -rf "$WORK" && mkdir -p "$WORK" && cd "$WORK" || die "не удалось создать $WORK"
say "Скачиваю xmrig-zecnero..."
wget -q -O "$PKG" "$URL/$PKG" || die "не скачался $PKG"
wget -q -O SHA256SUMS "$URL/SHA256SUMS" || die "не скачался SHA256SUMS"
sha256sum -c SHA256SUMS --ignore-missing 2>/dev/null | grep -q "$PKG: OK" || die "контрольная сумма не совпала"
tar -xJf "$PKG" -C "$WORK" || die "архив не распаковался"
[ -x "$WORK/xmrig-zecnero" ] || die "в архиве нет xmrig-zecnero"
"$WORK/xmrig-zecnero" --version 2>/dev/null | grep -q -- '-zmr' || die "xmrig-zecnero не запускается на этой системе"
say "Проверен: $("$WORK/xmrig-zecnero" --version | head -1)"

# 2. Дождаться, пока HiveOS скачает xmrig-new 6.25.0
n=0
while [ ! -e "$BIN" ] && [ ! -e "$BIN.hive" ]; do
  [ $n -eq 0 ] && say "Жду xmrig-new 6.25.0 — примени полётник ZMR в HiveOS (xmrig-new, Ver 6.25.0)..."
  sleep 5
  n=$((n + 5))
  [ $n -ge $WAIT_MAX ] && die "за 15 минут $VER_DIR не появилась — полётник ZMR не применён?"
done
sleep 10

# 3. Уже стоит?
if "$BIN" --version 2>/dev/null | grep -q -- '-zmr'; then
  say "В xmrig-new 6.25.0 уже стоит xmrig-zecnero, ничего не меняю"
  rm -rf "$WORK"
  exit 0
fi

# 4. Подмена (оригинал сохраняется как xmrig.hive)
say "Останавливаю майнер..."
$MINER stop >/dev/null 2>&1
sleep 3
if ! dpkg-divert --list "$BIN" | grep -q "$BIN.hive"; then
  dpkg-divert --local --rename --divert "$BIN.hive" --add "$BIN" >/dev/null || die "dpkg-divert не сработал"
fi
cp -f "$WORK/xmrig-zecnero" "$BIN" && chmod +x "$BIN" || die "не удалось скопировать бинарник"
"$BIN" --version 2>/dev/null | grep -q -- '-zmr' || die "подмена не удалась"
rm -rf "$WORK"

say "Готово: $("$BIN" --version | head -1)"
$MINER start >/dev/null 2>&1
say "Майнер запущен. Лог: miner  (выйти: Ctrl+A, затем D)"
