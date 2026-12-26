# The rescue ISO: the live system of the dms profile (iso/Dockerfile.system),
# with the tools for a PC that does not start and a desktop for when there is
# no 3D. scripts/iso.sh makes it with RESCUE=1.
ARG BASE
FROM ${BASE}
# The repositories' fingerprint, as in rootfs/Dockerfile: the newest packages.
ARG APT_STAMP=
COPY packages.list /tmp/rescue/packages.list
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      $(grep -Ev '^[[:space:]]*(#|$)' /tmp/rescue/packages.list) \
 && apt-get clean && rm -rf /var/lib/apt/lists/*
COPY . /tmp/rescue/
RUN sh /tmp/rescue/setup.sh && rm -rf /tmp/rescue
