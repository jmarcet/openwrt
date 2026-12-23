#!/bin/bash

set -e

LINUX=/home/jmarcet/src/openwrt/linux
OWRT=/home/jmarcet/src/openwrt/openwrt-master-x64
# The kernel version the build tree's .config builds, e.g. 7.3
VER=$(sed -n 's/^CONFIG_LINUX_\([0-9]*\)_\([0-9]*\)=y$/\1.\2/p' ${OWRT}/.config)
[ -n "${VER}" ] || { echo "no CONFIG_LINUX_<version> in ${OWRT}/.config" >&2; exit 1; }

[ "$( pwd )" == "${LINUX}" ] || cd ${LINUX}

mv config-${VER}*-shinnosuke-1.1 /tmp/ || true
git reset --hard HEAD
git clean -df
mv /tmp/config-${VER}*-shinnosuke-1.1 . || true

for dir in generic/backport generic/pending generic/hack x86/patches; do
    [ -d "${OWRT}/target/linux/${dir}-${VER}" ] && git am ${OWRT}/target/linux/${dir}-${VER}/*
done

#for i in `ls ${OWRT}/target/linux/x86/patches-5.15`; do patch -p1 < ${OWRT}/target/linux/x86/patches-5.15/$i; git add * || true; git status;  git commit -s -m "x86-5.15/$i"; done

git am ~/src/openwrt/kernel-patches/${VER}/*

# Built-in CPU microcode, from the newest intel-microcode release in dl/
ucode=$(ls -v ${OWRT}/dl/microcode-*.tar.gz 2>/dev/null | tail -1)
if [ -z "$ucode" ]; then
	make -C ${OWRT} package/firmware/intel-microcode/download
	ucode=$(ls -v ${OWRT}/dl/microcode-*.tar.gz | tail -1)
fi
mkdir -p firmware/intel-ucode
tar -xzOf "$ucode" --wildcards '*/intel-ucode/06-97-05' > firmware/intel-ucode/06-97-05.new
mv firmware/intel-ucode/06-97-05.new firmware/intel-ucode/06-97-05
