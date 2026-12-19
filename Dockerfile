# Opsis + ComfyUI image for Vast.ai.
# Built on GitHub Actions (free, no GPU) and pulled by the Vast.ai template.
# Contains software only: no keys, no passwords, no personal data.
ARG BASE_IMAGE=vastai/comfy:v0.48.0-cuda-13.2-py312
FROM ${BASE_IMAGE}

ARG OPSIS_REPO=https://github.com/sanchezrobertodev/opsis.git
ARG OPSIS_SHA
ARG PG_MAJOR=18
ARG NODE_MAJOR=22

ENV DEBIAN_FRONTEND=noninteractive \
    PG_MAJOR=${PG_MAJOR} \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0

USER root

# System packages: git, ffmpeg, Postgres (same major as Opsis's compose file), Node.
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl gnupg lsb-release git ffmpeg unzip procps \
 && install -d /usr/share/postgresql-common/pgdg \
 && curl -fsSL -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc https://www.postgresql.org/media/keys/ACCC4CF8.asc \
 && echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" > /etc/apt/sources.list.d/pgdg.list \
 && curl -fsSL https://deb.nodesource.com/setup_${NODE_MAJOR}.x | bash - \
 && apt-get update \
 && apt-get install -y --no-install-recommends postgresql-${PG_MAJOR} postgresql-client-${PG_MAJOR} nodejs \
 && rm -rf /var/lib/apt/lists/*

# rclone (Google Drive backup) and uv (Python package manager used by Opsis).
RUN curl -fsSL https://rclone.org/install.sh | bash \
 && curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin UV_NO_MODIFY_PATH=1 sh \
 && corepack enable

# Opsis source, pinned to one exact commit, with dependencies installed.
RUN test -n "${OPSIS_SHA}" || (echo "OPSIS_SHA build-arg is required" && exit 1)
RUN git clone "${OPSIS_REPO}" /opt/opsis \
 && cd /opt/opsis \
 && git checkout "${OPSIS_SHA}"
WORKDIR /opt/opsis
RUN env -u VIRTUAL_ENV uv sync --frozen || env -u VIRTUAL_ENV uv sync
RUN pnpm install --frozen-lockfile || pnpm install

# Our helper commands (opsis-boot, opsis-backup, opsis-finish, ...).
COPY kit/ /opt/opsis-kit/
RUN chmod +x /opt/opsis-kit/opsis-* \
 && for f in /opt/opsis-kit/opsis-*; do ln -sf "$f" "/usr/local/bin/$(basename "$f")"; done

LABEL org.opencontainers.image.description="Opsis + ComfyUI for Vast.ai" \
      opsis.commit="${OPSIS_SHA}"

WORKDIR /workspace
