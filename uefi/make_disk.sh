sudo sgdisk --zap-all /dev/sda
sudo wipefs -a /dev/sda

sudo dd if=uefi.img of=/dev/sda bs=4M status=progress conv=fsync

sudo sgdisk -e /dev/sda
sync
