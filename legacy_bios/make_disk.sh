sudo dd if=disk.img of=/dev/sda bs=4M status=progress conv=fsync
sync

sudo cmp -n 67108864 disk.img /dev/sda
