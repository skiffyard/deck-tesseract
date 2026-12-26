# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
#
# Tesseract with the English and German language packs, and ImageMagick with
# a font to render the test images, for tools/check-extra.sh. BASE
# debian:trixie-slim gives Tesseract 5.5, debian:bookworm-slim 5.3,
# debian:bullseye-slim 4.1.
ARG BASE=debian:trixie-slim
FROM ${BASE}
# bullseye left the mirrors for archive.debian.org when its LTS ended
RUN if grep -q bullseye /etc/os-release; then \
      echo 'deb http://archive.debian.org/debian bullseye main' > /etc/apt/sources.list; fi
RUN apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
      tesseract-ocr tesseract-ocr-eng tesseract-ocr-deu imagemagick fonts-dejavu-core >/dev/null \
    && rm -rf /var/lib/apt/lists/* \
    && useradd -m -s /bin/sh ada
USER ada
WORKDIR /home/ada
