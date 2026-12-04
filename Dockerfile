FROM --platform=${BUILDPLATFORM} alpine/curl AS download

ARG CALIBRE_RELEASE="9.20.0"
ARG CALIBRE_RELEASE_SHA256_X86_64="7627722d7357a35fa5bf5524ea5f9ae2f11a08b46a9ec58d3120aa6412fa700e"
ARG CALIBRE_RELEASE_SHA256_ARM64="6c4edc6946a2582281a8759e40b156ae22cf53de357acfc5d8c989205a98661b"
ARG CALIBRE_RELEASE_SHA512_X86_64="0768f5651f00e47d5531cbc8d3365194d95a39dbc1d07e319610c9d9ed45d6383b8c179a4e8aec79c03b7b0ed5eff6ca0d456eeecf4faffa9e27e8661224f197"
ARG CALIBRE_RELEASE_SHA512_ARM64="81e0171e17b1804624ad3dbab9f512b370c1d559f821c4a8289e63e60b1cd90079f16fb8687cff945d382089d5eef9710e084bbdd47e8ec32c5164bff088dfb7"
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

