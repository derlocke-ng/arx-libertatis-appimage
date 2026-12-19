FROM debian:12-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        desktop-file-utils \
        file \
        gnupg \
        jq \
        shellcheck \
        squashfs-tools \
        xz-utils \
        zsync \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /opt/appimagetool.AppImage \
        https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage \
    && printf '%s  %s\n' \
        ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0 \
        /opt/appimagetool.AppImage | sha256sum -c - \
    && chmod 0755 /opt/appimagetool.AppImage \
    && cd /opt \
    && ./appimagetool.AppImage --appimage-extract \
    && mv squashfs-root appimagetool \
    && rm appimagetool.AppImage

RUN curl -fsSL -o /opt/runtime-x86_64 \
        https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64 \
    && printf '%s  %s\n' \
        2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d \
        /opt/runtime-x86_64 | sha256sum -c - \
    && chmod 0644 /opt/runtime-x86_64
