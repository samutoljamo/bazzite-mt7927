# Parameterize the base image so CI matrix / local builds can select any bazzite variant.
# Default keeps backward compatibility with the original single-image build.
ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite-nvidia-open:stable

# Allow build scripts to be referenced without being copied into the final image
FROM scratch AS ctx
COPY build_files /

# Stage 1: Build patched MT7927 kernel modules
FROM ${BASE_IMAGE} AS builder

# Deprecation notices are rendered at build time. The default is off; CI
# resolves the phase per image from .github/deprecation.json so one variant can
# be retired without touching its neighbours.
ARG DEPRECATION_PHASE=off
ARG DEPRECATION_DATE=
ARG DEPRECATION_URL=
ARG DEPRECATION_COMMAND=
ARG DEPRECATION_DIALOG=0

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    DEPRECATION_PHASE="${DEPRECATION_PHASE}" \
    DEPRECATION_DATE="${DEPRECATION_DATE}" \
    DEPRECATION_URL="${DEPRECATION_URL}" \
    DEPRECATION_COMMAND="${DEPRECATION_COMMAND}" \
    DEPRECATION_DIALOG="${DEPRECATION_DIALOG}" \
    /ctx/build.sh

# Stage 2: Install only the compiled artifacts into a clean base
FROM ${BASE_IMAGE}

COPY --from=builder /output/ /

RUN depmod -a "$(rpm -q kernel --queryformat '%{VERSION}-%{RELEASE}.%{ARCH}' | tail -1)"

RUN bootc container lint
