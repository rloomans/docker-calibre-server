FROM --platform=${BUILDPLATFORM} alpine/curl AS download

ARG CALIBRE_RELEASE="9.21.0"
ARG CALIBRE_RELEASE_SHA256_X86_64="170e9d92f522a9fa0f9d4f66598d0431ebf5fed81c4874131117d132f2d470de"
ARG CALIBRE_RELEASE_SHA256_ARM64="903d7b97ae6eadb3a052139f12aac5747a2f20a28a0cf5a4c1eb106a1a46c4ba"
ARG CALIBRE_RELEASE_SHA512_X86_64="392525a7a29c96c58e81ba427fe005f92ed31d43012f98ea2005d6b9f963e2d99c88543300ae1cfb48b33bcdc0fbd080fa9fa3c0205f8c7f9dd3de060b318ffe"
ARG CALIBRE_RELEASE_SHA512_ARM64="8e8a822bebe5e4e8a6a52a310d651f741bfb07b6a8c90f9fcddd109216c9bcaa85c7375a2d84e5cea6fdb50c86c9c32aa3b52e0c4c6b78374156829deb9abbff"
ARG TARGETPLATFORM

RUN --mount=type=cache,target=/cache \
    if [ "${TARGETPLATFORM}" = "linux/amd64" ]; then \
        ARCH=x86_64; SHA256_CHECKSUM="${CALIBRE_RELEASE_SHA256_X86_64}"; SHA512_CHECKSUM="${CALIBRE_RELEASE_SHA512_X86_64}"; \
    elif [ "${TARGETPLATFORM}" = "linux/arm64" ]; then \
        ARCH=arm64; SHA256_CHECKSUM="${CALIBRE_RELEASE_SHA256_ARM64}"; SHA512_CHECKSUM="${CALIBRE_RELEASE_SHA512_ARM64}"; \
    else echo "Unsupported target platform: ${TARGETPLATFORM}"; false; fi \
    && URL="https://github.com/kovidgoyal/calibre/releases/download/v${CALIBRE_RELEASE}/calibre-${CALIBRE_RELEASE}-${ARCH}.txz" \
    && TARBALL="/cache/calibre-${CALIBRE_RELEASE}-${ARCH}.txz" \
    && verify() { \
        printf '%s  %s\n' "$SHA256_CHECKSUM" "$TARBALL" | sha256sum -c - \
        && printf '%s  %s\n' "$SHA512_CHECKSUM" "$TARBALL" | sha512sum -c -; \
    } \
    && if [ -f "$TARBALL" ] && verify; then \
        echo "using cached $TARBALL"; \
    else \
        rm -f "$TARBALL" \
        && echo "fetching $URL" \
        && curl -fL -o "$TARBALL.part" "$URL" \
        && mv "$TARBALL.part" "$TARBALL" \
        && verify; \
    fi \
    && mkdir -p /opt/calibre \
    && tar xvf "$TARBALL" -C /opt/calibre

FROM debian:trixie-slim AS runtime

LABEL name="Calibre Server"
LABEL maintainer="Robert Loomans <robert@loomans.org>"
LABEL description="A minimal Calibre docker image that runs calibre-server"
LABEL url="https://github.com/rloomans/docker-calibre-server"
LABEL source="https://github.com/rloomans/docker-calibre-server.git"
LABEL org.opencontainers.image.title="Calibre Server"
LABEL org.opencontainers.image.authors="Robert Loomans <robert@loomans.org>"
LABEL org.opencontainers.image.source="https://github.com/rloomans/docker-calibre-server"
LABEL org.opencontainers.image.description="A minimal Calibre docker image that runs calibre-server"

ARG APT_HTTP_PROXY

RUN export DEBIAN_FRONTEND="noninteractive" \
    && if [ -n "$APT_HTTP_PROXY" ]; then \
        printf 'Acquire::http::Proxy "%s";\n' "${APT_HTTP_PROXY}" > /etc/apt/apt.conf.d/apt-proxy.conf; \
    fi \
    && apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        hicolor-icon-theme \
        iproute2 \
        libasound2 \
        libdeflate0 \
        libegl1 \
        libfontconfig \
        libglx0 \
        libnss3 \
        libopengl0 \
        libxcomposite1 \
        libxdamage1 \
        libxfixes3 \
        libxkbcommon0 \
        libxkbfile1 \
        libxrandr2 \
        libxrandr2 \
        libxtst6 \
        xdg-utils \
    && apt-get clean \
    && rm -rf /tmp/* /var/tmp/* /var/lib/apt/lists/* /etc/apt/apt.conf.d/apt-proxy.conf

RUN ln -s /bin/true /usr/local/bin/xdg-desktop-menu \
    && ln -s /bin/true /usr/local/bin/xdg-mime

RUN groupadd -g 1234 appgroup && \
    useradd -m -u 1234 -g appgroup --home-dir /app appuser

RUN mkdir /library \
    && touch /library/metadata.db \
    && mkdir /config \
    && touch /config/server-users.sqlite \
    && chown -R appuser:appgroup /config

VOLUME /library
VOLUME /config

COPY --from=download /opt/calibre /opt/calibre

RUN /opt/calibre/calibre_postinstall --make-errors-fatal

COPY start-calibre-server.sh /

EXPOSE 8080

WORKDIR /app

USER appuser:appgroup

CMD [ "/start-calibre-server.sh" ]

