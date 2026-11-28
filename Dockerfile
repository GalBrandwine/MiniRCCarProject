# syntax=docker/dockerfile:1.7
# ============================================================
# Zephyr RTOS Development Environment — Workspace Application
# Base:        Ubuntu 24.04 LTS
# Zephyr:      v4.4.0
# Zephyr SDK:  1.0.1
#
# Build graph (BuildKit runs independent stages in parallel):
#
#   fetcher ──┬── sdk ───────────┐
#             └── openocd ───────┤
#   base ─────┬── ohmyzsh ───────┤
#             ├── workspace ─────┼──► final
#             └──────────────────┘
#
# Build:  docker buildx build -t zephyr-dev .
#
# West T2 topology:
#   /home/zephyr/workspace/          ← west workspace root
#   ├── .west/config
#   ├── zephyr/
#   ├── bootloader/
#   ├── modules/
#   └── app/                         ← YOUR application (bind-mount from host)
# ============================================================

ARG UBUNTU_VERSION=24.04
ARG USERNAME=zephyr
ARG USER_UID=1000
ARG USER_GID=1000
ARG ZEPHYR_SDK_VERSION=1.0.1
ARG OPENOCD_ESP32_VERSION=0.12.0-esp32-20251215

# ════════════════════════════════════════════════════════════
# fetcher — tiny image for downloads; starts while `base` is
# still running its big apt install.
# ════════════════════════════════════════════════════════════
FROM ubuntu:${UBUNTU_VERSION} AS fetcher
RUN rm -f /etc/apt/apt.conf.d/docker-clean
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked,id=apt-cache \
    --mount=type=cache,target=/var/lib/apt,sharing=locked,id=apt-lib \
    apt-get update && apt-get install -y --no-install-recommends \
        wget ca-certificates xz-utils file cmake

# ── Zephyr SDK (download + toolchains) ──
FROM fetcher AS sdk
ARG USERNAME
ARG ZEPHYR_SDK_VERSION
# Edit to add more targets, e.g. "-t arm-zephyr-eabi -t riscv64-zephyr-elf".
# Changing this only rebuilds this stage.
ARG ZEPHYR_SDK_TOOLCHAINS="-t xtensa-espressif_esp32_zephyr-elf"
WORKDIR /home/${USERNAME}
# Downloads are kept in a cache mount, so a rebuild never re-downloads.
RUN --mount=type=cache,target=/dl,id=zephyr-dl \
    f="zephyr-sdk-${ZEPHYR_SDK_VERSION}_linux-x86_64_gnu.tar.xz" \
    && [ -f "/dl/$f" ] || wget -q -O "/dl/$f.part" \
        "https://github.com/zephyrproject-rtos/sdk-ng/releases/download/v${ZEPHYR_SDK_VERSION}/$f" \
    && { [ ! -f "/dl/$f.part" ] || mv "/dl/$f.part" "/dl/$f"; } \
    && tar -xf "/dl/$f"
# -t only (toolchain install). The CMake package registration (-c)
# needs cmake and the final user home, so it runs in the final stage.
RUN cd zephyr-sdk-${ZEPHYR_SDK_VERSION} && ./setup.sh ${ZEPHYR_SDK_TOOLCHAINS}

# ── Espressif OpenOCD ──
# Espressif's fork: ESP32 patches + Zephyr thread awareness on Xtensa.
FROM fetcher AS openocd
ARG USERNAME
ARG OPENOCD_ESP32_VERSION
WORKDIR /home/${USERNAME}
RUN --mount=type=cache,target=/dl,id=zephyr-dl \
    f="openocd-esp32-linux-amd64-${OPENOCD_ESP32_VERSION}.tar.gz" \
    && [ -f "/dl/$f" ] || wget -q -O "/dl/$f.part" \
        "https://github.com/espressif/openocd-esp32/releases/download/v${OPENOCD_ESP32_VERSION}/$f" \
    && { [ ! -f "/dl/$f.part" ] || mv "/dl/$f.part" "/dl/$f"; } \
    && tar -xf "/dl/$f"

# ════════════════════════════════════════════════════════════
# base — system packages + user (shared by the remaining stages)
# ════════════════════════════════════════════════════════════
FROM ubuntu:${UBUNTU_VERSION} AS base
ARG USERNAME
ARG USER_UID
ARG USER_GID

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LANGUAGE=en_US:en \
    LC_ALL=en_US.UTF-8

# Keep downloaded .debs so the apt cache mount actually works
RUN rm -f /etc/apt/apt.conf.d/docker-clean \
    && echo 'Binary::apt::APT::Keep-Downloaded-Packages "true";' > /etc/apt/apt.conf.d/keep-cache

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked,id=apt-cache \
    --mount=type=cache,target=/var/lib/apt,sharing=locked,id=apt-lib \
    apt-get update && apt-get install -y --no-install-recommends \
        locales git cmake ninja-build gperf ccache dfu-util \
        device-tree-compiler wget xz-utils file make gcc \
        gcc-multilib g++-multilib libsdl2-dev \
        python3-dev python3-pip python3-setuptools python3-tk \
        python3-venv python3-wheel \
        openssh-client ca-certificates curl sudo zsh fonts-powerline vim \
        libxcb-render0 libxcb-render-util0 libxcb-shape0 libxcb-icccm4 \
        libxcb-keysyms1 libxcb-image0 libxkbcommon-x11-0 \
        libusb-1.0-0 \
    && locale-gen en_US.UTF-8

# Ubuntu 24.04 ships an 'ubuntu' user at UID/GID 1000 — remove it.
RUN userdel -r ubuntu 2>/dev/null || true \
    && groupdel ubuntu 2>/dev/null || true \
    && groupadd --gid ${USER_GID} ${USERNAME} \
    && useradd --uid ${USER_UID} --gid ${USER_GID} -m ${USERNAME} -s /bin/zsh \
    && echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME} \
    && chmod 0440 /etc/sudoers.d/${USERNAME}

USER ${USERNAME}
WORKDIR /home/${USERNAME}

ENV VIRTUAL_ENV=/home/${USERNAME}/.venv
ENV PATH="${VIRTUAL_ENV}/bin:${PATH}"

# ── Oh My Zsh + plugins (parallel with workspace) ──
FROM base AS ohmyzsh
RUN sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended \
    && git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions \
        ~/.oh-my-zsh/custom/plugins/zsh-autosuggestions \
    && git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting \
        ~/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting \
    && sed -i 's/ZSH_THEME="robbyrussell"/ZSH_THEME="agnoster"/' ~/.zshrc \
    && sed -i 's/plugins=(git)/plugins=(git zsh-autosuggestions zsh-syntax-highlighting)/' ~/.zshrc

# ── West workspace + Python venv (parallel with SDK/OpenOCD) ──
FROM base AS workspace
ARG USERNAME
ARG USER_UID
ARG USER_GID
ENV ZEPHYR_BASE=/home/${USERNAME}/workspace/zephyr

RUN --mount=type=cache,target=/home/${USERNAME}/.cache/pip,uid=${USER_UID},gid=${USER_GID} \
    python3 -m venv ${VIRTUAL_ENV} \
    && pip install --upgrade pip wheel \
    && pip install west

# Build the workspace from YOUR manifest (repo root west.yml).
# Its name-allowlist decides which modules are fetched, and the Zephyr
# version comes from it too — image and app can't drift apart.
# At runtime the bind mount replaces app/ with the real repo (same west.yml),
# so .west/config (manifest.path = app) stays valid. No first-time setup.
# Changing west.yml invalidates only this layer and the ones after it.
COPY --chown=${USER_UID}:${USER_GID} west.yml /home/${USERNAME}/workspace/app/west.yml
RUN cd ~/workspace \
    && west init -l app \
    && west update --narrow -o=--depth=1 \
    && west zephyr-export

RUN --mount=type=cache,target=/home/${USERNAME}/.cache/pip,uid=${USER_UID},gid=${USER_GID} \
    cd ~/workspace \
    && pip install -r ${ZEPHYR_BASE}/scripts/requirements.txt \
    && west packages pip --install

# Needs `requests`/`jsonschema` from requirements.txt, so it runs after pip.
# Separate layer: re-fetching blobs doesn't redo the clone or pip install.
RUN cd ~/workspace && west blobs fetch hal_espressif

# ════════════════════════════════════════════════════════════
# final — assemble everything
# ════════════════════════════════════════════════════════════
FROM base AS final
ARG USERNAME
ARG USER_UID
ARG USER_GID
ARG ZEPHYR_SDK_VERSION
ARG OPENOCD_ESP32_VERSION

ENV ZEPHYR_BASE=/home/${USERNAME}/workspace/zephyr \
    ZEPHYR_SDK_INSTALL_DIR=/home/${USERNAME}/zephyr-sdk-${ZEPHYR_SDK_VERSION} \
    ZEPHYR_TOOLCHAIN_VARIANT=zephyr \
    SHELL=/bin/zsh \
    CCACHE_DIR=/home/${USERNAME}/.cache/ccache \
    CCACHE_MAXSIZE=5G \
    PATH="/home/${USERNAME}/openocd-esp32/bin:${PATH}"

# --link makes these copies independent layers (no rebuild cascade)
COPY --link --from=ohmyzsh   --chown=${USER_UID}:${USER_GID} /home/${USERNAME}/.oh-my-zsh /home/${USERNAME}/.oh-my-zsh
COPY --link --from=ohmyzsh   --chown=${USER_UID}:${USER_GID} /home/${USERNAME}/.zshrc     /home/${USERNAME}/.zshrc
COPY --link --from=workspace --chown=${USER_UID}:${USER_GID} /home/${USERNAME}/.venv      /home/${USERNAME}/.venv
COPY --link --from=workspace --chown=${USER_UID}:${USER_GID} /home/${USERNAME}/.cmake     /home/${USERNAME}/.cmake
COPY --link --from=workspace --chown=${USER_UID}:${USER_GID} /home/${USERNAME}/workspace  /home/${USERNAME}/workspace
COPY --link --from=sdk       --chown=${USER_UID}:${USER_GID} /home/${USERNAME}/zephyr-sdk-${ZEPHYR_SDK_VERSION} /home/${USERNAME}/zephyr-sdk-${ZEPHYR_SDK_VERSION}
COPY --link --from=openocd   --chown=${USER_UID}:${USER_GID} /home/${USERNAME}/openocd-esp32 /home/${USERNAME}/openocd-esp32

# Register the SDK CMake package (instant; no downloads)
RUN cd ${ZEPHYR_SDK_INSTALL_DIR} && ./setup.sh -c \
    && mkdir -p ${CCACHE_DIR}

# ── Shell config ──
RUN cat >> ~/.zshrc <<'EOF'
export VIRTUAL_ENV_DISABLE_PROMPT=1
source /home/zephyr/.venv/bin/activate
source /home/zephyr/workspace/zephyr/zephyr-env.sh 2>/dev/null || true
echo ""
echo "  Zephyr workspace : /home/zephyr/workspace"
echo "  Your app         : /home/zephyr/workspace/app (bind-mount)"
echo "  Build example    : west build -b <board> /home/zephyr/workspace/app/app"
echo ""
EOF

WORKDIR /home/${USERNAME}/workspace
CMD ["/bin/zsh"]