#!/usr/bin/env bash

set -euo pipefail

# Ищем USB-накопители
mapfile -t devices < <(
    lsblk -dnpo NAME,TRAN,TYPE |
    awk '$2 == "usb" && $3 == "disk" {print $1}'
)

# Проверяем количество устройств
if (( ${#devices[@]} != 1 )); then
    echo "Error: expected exactly one USB drive" >&2
    exit 1
fi

USB="${devices[0]}"

echo "USB drive: $USB" >&2

# Размонтируем все смонтированные разделы
while read -r partition; do
    if findmnt -rn -S "$partition" > /dev/null; then
        echo "Unmounting $partition..." >&2
        sudo umount --all-targets "$partition"
    fi
done < <(lsblk -lnpo NAME "$USB" | tac)

echo "USB drive is ready" >&2

# Возвращаем путь к устройству
echo "$USB"
