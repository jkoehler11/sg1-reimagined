# What the setup app is built in: Ubuntu 22.04, so that the AppImage and the .deb also run on older systems, with the parts to build the .exe from Linux.
#   docker build -t sg1-setup installer
FROM ubuntu:22.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential ca-certificates curl file git patchelf pkg-config python3 xz-utils xdg-utils \
    libwebkit2gtk-4.1-dev libgtk-3-dev librsvg2-dev libssl-dev \
    clang lld llvm && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://nodejs.org/dist/v24.12.0/node-v24.12.0-linux-x64.tar.xz | tar xJ -C /usr/local --strip-components=1
ENV RUSTUP_HOME=/opt/rustup CARGO_HOME=/opt/cargo PATH=/opt/cargo/bin:$PATH
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal -c clippy -c rustfmt -t x86_64-pc-windows-msvc && cargo install --locked cargo-xwin && rm -rf /opt/cargo/registry && chmod -R a+rwX /opt/cargo /opt/rustup
