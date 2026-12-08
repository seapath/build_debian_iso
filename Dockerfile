ARG DEBIAN_BASE_IMAGE=debian:trixie
FROM ${DEBIAN_BASE_IMAGE}
ARG DEBIAN_SNAPSHOT
COPY etc_fai/apt/keys/fai-project.gpg /etc/apt/trusted.gpg.d/
# The bootstrap image has no CA certificates yet. APT still verifies the Debian signatures.
# In snapshot mode, fai-mirror must also stop if any pinned index cannot be fetched.
RUN if [ -n "$DEBIAN_SNAPSHOT" ]; then \
        sed -i -e "s|^URIs: http://deb.debian.org/debian\(.*\)$|URIs: http://snapshot.debian.org/archive/debian\1/$DEBIAN_SNAPSHOT/|" \
               -e '/^URIs: http:\/\/snapshot.debian.org\//a Check-Valid-Until: no' /etc/apt/sources.list.d/debian.sources && \
        echo 'APT::Update::Error-Mode "any";' > /etc/apt/apt.conf.d/99seapath-snapshot; \
    fi && \
    echo "deb http://fai-project.org/download trixie koeln" > /etc/apt/sources.list.d/fai.list && \
    apt-get update && \
    apt-get -y upgrade && \
    apt-get -y install fai-server fai-doc fai-setup-storage && \
    apt-get -y install lftp curl whiptail patch && \
    apt-get -y install qemu-utils && \
    apt-get -y install reprepro xorriso squashfs-tools vim udev xz-utils && \
    if [ -n "$DEBIAN_SNAPSHOT" ]; then \
        sed -i '/^[[:space:]]*apt-get .* update >\/dev\/null$/s/$/ || exit 1/' /usr/bin/fai-mirror; \
    fi

# Disable udev synchronization for device-mapper/LVM: in privileged containers
# sharing the host's /dev, udev may not create /dev/<vgname>/<lvname> symlinks
# in time for mkfs to find them after lvcreate (race condition). This makes
# libdevmapper create the device nodes itself instead of waiting for udev.
ENV DM_DISABLE_UDEV=1

# Mirror sanity check, run by build_iso.sh between fai-mirror and fai-cd
COPY scripts/check_mirror.sh /usr/local/bin/check_mirror.sh

# Syft is a tool for SBOM generation
# Pin version to avoid querying GitHub's releases API at build time
ARG SYFT_VERSION=v1.18.1
RUN curl -sSfL https://get.anchore.io/syft | sh -s -- -b /usr/local/bin ${SYFT_VERSION}
