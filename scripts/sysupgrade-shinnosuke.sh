#!/bin/bash

set -e

./scripts/verify-image.sh

_target=$( grep '^CONFIG_TARGET_[a-z0-9]\+=y' .config | sed -e 's:^CONFIG_TARGET_\([a-z0-9]\+\)=y:\1:' )
_bindir=$( ls -d bin/targets/$_target/* )
#_arch=$( echo $_bindir | cut -d'/' -f3- | tr '/' '-' )

_image_path=$( ls -t $_bindir/openwrt-*-x86-64-asus-rog-strix-z690-i-gaming-wifi-squashfs-combined-efi.img.gz | head -1 )
_image_name=$(basename $_image_path)

if [ -z "$_image_path" ]; then
    echo "Usage: no suitable image found"
    exit 1
fi

echo "Upggrading with image $(ls -al $_image_path)"

scp $_image_path root@shinnosuke:/tmp/

# sysupgrade runs the first reboot in PATH once the reboot is confirmed:
# this one spins up the rotational disks first, as a disk in standby at
# the reboot stalls the next boot while it spins up. Each read is direct,
# at a random offset, so no cache answers it in place of the platters.
ssh root@shinnosuke 'mkdir -p /tmp/sysupgrade-wake && cat > /tmp/sysupgrade-wake/reboot && chmod 755 /tmp/sysupgrade-wake/reboot' <<'EOF'
#!/bin/sh
for d in /sys/block/sd*; do
	[ "$(cat $d/queue/rotational 2>/dev/null)" = 1 ] || continue
	blocks=$(( $(cat $d/size) / 8 ))
	[ $blocks -gt 0 ] || continue
	echo "Spinning up /dev/${d##*/}..."
	dd if=/dev/${d##*/} of=/dev/null bs=4096 count=1 iflag=direct \
		skip=$(( ((RANDOM << 15) | RANDOM) % blocks )) 2>/dev/null &
done
wait
exec /sbin/reboot "$@"
EOF
ssh root@shinnosuke "PATH=/tmp/sysupgrade-wake:\$PATH sysupgrade -i -n -v /tmp/$_image_name"

exit 0
