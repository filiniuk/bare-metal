rm -rf disk
rm -f BOOTX64.EFI

nasm -f bin ./src/boot.asm -o BOOTX64.EFI

mkdir -p disk/EFI/BOOT
cp BOOTX64.EFI disk/EFI/BOOT/

truncate -s 0 uefi.img
truncate -s 128M uefi.img

sgdisk -o \
    -n 1:2048:0 \
    -t 1:EF00 \
    -c 1:EFI \
    uefi.img

truncate -s 0 esp.img

SECTORS=$(sgdisk -i 1 uefi.img | awk '/Partition size:/ {print $3}')

truncate -s $((SECTORS * 512)) esp.img
mkfs.fat -F 32 esp.img

mmd -i esp.img ::/EFI
mmd -i esp.img ::/EFI/BOOT

mcopy -i esp.img BOOTX64.EFI ::/EFI/BOOT/

dd if=esp.img of=uefi.img bs=512 seek=2048 conv=notrunc
