# A LaraKube workspace: a language toolchain, git, a terminal editor (Fresh, GPL-3.0) and the
# runtime's language server. One recipe for every runtime; images.json says which base and
# options each image gets, and pins every version and checksum used here.
ARG BASE_IMAGE
FROM ${BASE_IMAGE}

ARG RUNTIME
ARG FRESH_VERSION
ARG FRESH_SHA256_AMD64
ARG FRESH_SHA256_ARM64
ARG PHPACTOR_VERSION
ARG PHPACTOR_SHA256
ARG TYPESCRIPT_LANGUAGE_SERVER_VERSION
ARG TYPESCRIPT_VERSION
ARG INSTALL_NODE=0
ARG PHP_EXTENSIONS=

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends git openssh-client curl ca-certificates unzip sudo procps \
    && if [ "$INSTALL_NODE" = "1" ]; then \
         curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
         && apt-get install -y --no-install-recommends nodejs; \
       fi \
    && rm -rf /var/lib/apt/lists/*

# Fresh: the static build from its own releases, checked against the checksum pinned in images.json.
RUN case "$(dpkg --print-architecture)" in \
      amd64) target=x86_64; sum="$FRESH_SHA256_AMD64" ;; \
      arm64) target=aarch64; sum="$FRESH_SHA256_ARM64" ;; \
      *) echo "unsupported architecture" >&2; exit 1 ;; \
    esac \
    && file="fresh-editor-${target}-unknown-linux-musl.tar.gz" \
    && curl -fsSL -o "/tmp/${file}" "https://github.com/sinelaw/fresh/releases/download/v${FRESH_VERSION}/${file}" \
    && echo "${sum}  /tmp/${file}" | sha256sum -c - \
    && mkdir -p /opt/fresh \
    && tar -xzf "/tmp/${file}" -C /opt/fresh --strip-components=1 \
    && ln -s /opt/fresh/fresh /usr/local/bin/fresh \
    && rm -f "/tmp/${file}"

# Language servers. Every image has Node, so every image gets the TypeScript one; PHP adds Phpactor (MIT).
RUN npm install -g --no-fund --no-audit "typescript-language-server@${TYPESCRIPT_LANGUAGE_SERVER_VERSION}" "typescript@${TYPESCRIPT_VERSION}" \
    && npm cache clean --force \
    && if [ "$RUNTIME" = "php" ]; then \
         curl -fsSL -o /usr/local/bin/phpactor "https://github.com/phpactor/phpactor/releases/download/${PHPACTOR_VERSION}/phpactor.phar" \
         && echo "${PHPACTOR_SHA256}  /usr/local/bin/phpactor" | sha256sum -c - \
         && chmod 755 /usr/local/bin/phpactor; \
       fi

# Extra PHP extensions on top of the Server Side Up base, which already carries the common ones.
RUN if [ -n "$PHP_EXTENSIONS" ]; then install-php-extensions $PHP_EXTENSIONS; fi

COPY fresh/config.json /usr/local/share/larakube/fresh/config.json
COPY scripts/workspace-editor-setup /usr/local/bin/workspace-editor-setup
RUN chmod 755 /usr/local/bin/workspace-editor-setup

# One home and one user id for every runtime, whatever the base already has at 1000.
RUN if id -u 1000 >/dev/null 2>&1; then userdel -r "$(id -un 1000)" 2>/dev/null || true; fi \
    && useradd -m -u 1000 -s /bin/bash coder
USER coder
WORKDIR /home/coder
ENV SHELL=/bin/bash TERM=xterm-256color COLORTERM=truecolor
# The workspace has no server of its own: people reach it through a terminal and start the editor there.
CMD ["/bin/bash", "-c", "workspace-editor-setup && exec sleep infinity"]
