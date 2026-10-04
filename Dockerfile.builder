# A builder for `larakube new`: the same Server Side Up image the deployed app uses, with Node, npm
# and the Laravel installer already in place, so a new project does not install them on every run.
ARG BASE_IMAGE
FROM ${BASE_IMAGE}

ARG LARAVEL_INSTALLER_VERSION
ENV COMPOSER_ALLOW_SUPERUSER=1

USER root
RUN apk add --no-cache nodejs npm git unzip \
    && composer config -g bin-dir /usr/local/bin \
    && composer global require "laravel/installer:${LARAVEL_INSTALLER_VERSION}" \
    && composer clear-cache
