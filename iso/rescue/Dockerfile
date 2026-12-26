# The rescue ISO: the live system of the dms profile (iso/Dockerfile.system),
# with the tools for a PC that does not start and a desktop for when there is
# no 3D. scripts/iso.sh makes it with RESCUE=1.
ARG BASE

# Its window, built and tested here, on a virtual screen, in both languages.
FROM debian:13 AS gui
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      gcc libc6-dev pkg-config libgtk-3-dev librsvg2-common adwaita-icon-theme xvfb xauth locales \
 && printf '%s\n' 'it_IT.UTF-8 UTF-8' 'en_US.UTF-8 UTF-8' > /etc/locale.gen && locale-gen \
 && rm -rf /var/lib/apt/lists/*
COPY tools.tsv distro-rescue.svg gui/ /gui/
RUN cd /gui && sh ./run-tests.sh

FROM ${BASE}
# The repositories' fingerprint, as in rootfs/Dockerfile: the newest packages.
ARG APT_STAMP=
COPY packages.list /tmp/rescue/packages.list
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      $(grep -Ev '^[[:space:]]*(#|$)' /tmp/rescue/packages.list) \
 && apt-get clean && rm -rf /var/lib/apt/lists/*
COPY --from=gui /gui/distro-rescue-gtk /usr/local/bin/distro-rescue-gtk
COPY . /tmp/rescue/
RUN sh /tmp/rescue/setup.sh && rm -rf /tmp/rescue
