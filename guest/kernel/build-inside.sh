#!/bin/sh
set -ex

ALPINE_VERSION="3.21"

# Build directories mounted by build_kernel.sh
#   /home/builder/cache/build  - host-visible source and compiled objects
#   /var/cache/distfiles       - downloaded source tarballs Docker volume
#   /var/cache/apk             - Alpine package downloads Docker volume
CACHE_BUILD="/home/builder/cache/build"
ARTIFACTS_DIR="/home/builder/artifacts"
SRCDEST="/var/cache/distfiles"

# Ensure Alpine repos are configured
cat > /etc/apk/repositories << EOF
https://dl-cdn.alpinelinux.org/alpine/v${ALPINE_VERSION}/main
https://dl-cdn.alpinelinux.org/alpine/v${ALPINE_VERSION}/community
EOF

apk update

# Install abuild toolchain + all kernel build dependencies upfront
# (avoids abuild -r trying to resolve deps from inside a su shell)
# The APK package cache is mounted from a Docker volume so subsequent
# runs skip the download step entirely.
apk add \
    alpine-sdk \
    perl \
    gmp-dev \
    mpc1-dev \
    mpfr-dev \
    elfutils-dev \
    bash \
    flex \
    bison \
    zstd \
    sed \
    installkernel \
    bc \
    linux-headers \
    linux-firmware-any \
    "openssl-dev>3" \
    mawk \
    diffutils \
    findutils \
    pahole \
    python3 \
    mkinitfs

# Create unprivileged build user (abuild refuses to run as root)
adduser -D -s /bin/sh builder
echo "builder ALL=(ALL) NOPASSWD: ALL" >> /etc/sudoers
addgroup builder abuild

cp -r /home/builder/linux-dhyve /home/builder/build
chown -R builder:builder /home/builder/build

# Generate a throwaway signing key for the local APK repo
# -n = don't attempt to install (avoids needing doas)
su builder -c "abuild-keygen -a -n"
# Install the public key into /etc/apk/keys/ ourselves (as root)
cp /home/builder/.abuild/*.pub /etc/apk/keys/

# Also copy the public key into the packages output directory so that
# build_live_image.sh can find it with: find /packages -name '*.pub'
cp /home/builder/.abuild/*.pub /home/builder/packages/

# Set up cache and output directory ownership
chown -R builder:builder "$CACHE_BUILD"
chown builder:builder /home/builder/packages
mkdir -p "$ARTIFACTS_DIR"
chown builder:builder "$ARTIFACTS_DIR"
chmod 777 /var/cache/distfiles

export MAKEFLAGS="-j$(($(nproc)-1))"

abuild_rc=0
su builder -c "
    set -ex
    cd /home/builder/build
    export REPODEST=/home/builder/packages
    export SRCDEST=${SRCDEST}
    export srcdir=${CACHE_BUILD}
    export ARTIFACTS_DIR=${ARTIFACTS_DIR}
    export MAKEFLAGS='${MAKEFLAGS}'
    abuild checksum
    abuild -K
" || abuild_rc=$?

if [ "$abuild_rc" -ne 0 ]; then
	if find /home/builder/packages -path '*/x86_64/linux-dhyve-*.apk' | \
	    grep -q .; then
		echo "WARNING: abuild exited with status $abuild_rc after creating APKs; continuing" >&2
	else
		exit "$abuild_rc"
	fi
fi
