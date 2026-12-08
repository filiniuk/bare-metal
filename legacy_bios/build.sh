nasm -f bin ./src/boot.asm -o boot.bin
nasm -f bin ./src/stage2.asm -o stage2.bin

cat boot.bin stage2.bin > disk.img
truncate -s 64M disk.img

mkfs.fat -F 32 --offset=2048 disk.img
