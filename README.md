# LaraKube workspace images

Container images for LaraKube CLI workspaces: a language toolchain, git, a terminal editor
([Fresh](https://github.com/sinelaw/fresh), GPL-3.0) and the runtime's language server, run on a server you own.
There is no editor web page in the image: people open a terminal in the workspace and run `fresh`.

| Image | Frameworks |
| --- | --- |
| `ghcr.io/luchavez-technologies/larakube-workspace/php:<version>` | Laravel, Statamic, WordPress. Built on [Server Side Up](https://serversideup.net/open-source/docker-php/) `cli` |
| `.../node:<version>` | Next.js, NestJS, AdonisJS, Astro, Vite, Docusaurus |

Published today: `php` and `node`, plus builder images for `larakube new` (below). Python, Java, .NET, Go and Rust are added to `images.json` once tested.

Tags: `<version>` always points at the newest build; `<version>-r<YYYYMMDD>` is fixed.

## Builder images
`builder-php:<version>` (8.3, 8.4, 8.5) is what `larakube new` runs the Laravel installer in: the Server Side Up `cli-alpine` image with Node, npm and `laravel/installer` already installed, so a new project does not install them on every run. They are rebuilt when the base image, the Dockerfile or a new `laravel/installer` release changes, and each is tested by scaffolding a real app with it. The CLI falls back to the plain base image when a builder cannot be pulled.

## What is where
- `Dockerfile`: the one recipe for every workspace image. `Dockerfile.builder` is the recipe for the builder images. Build arguments pick the base image, whether to add Node, and extra PHP extensions. The Server Side Up base already carries `pdo_mysql`, `pdo_pgsql`, `zip`, `pcntl`, `redis` and the usual core ones; `images.json` lists only what is added on top (`intl`, `gd`, `bcmath`, `exif`, `mongodb`).
- `images.json`: the images that are published (runtime, version, base image, options) and the pinned versions and checksums of the editor and language servers. Add an entry here to publish a new runtime or version; the LaraKube CLI must also offer it.
- `fresh/config.json`: the editor settings a new workspace starts with (update check and telemetry off). `scripts/workspace-editor-setup` copies them into the home volume at start, unless the person already has settings.
- `scripts/smoke.sh`: starts a workspace image and checks the editor, its language server and the runtime's tools. `scripts/smoke-builder.sh` scaffolds a Laravel app in a builder image.

## How it works
- **When it rebuilds.** Daily, a job compares each base image's digest, and a hash of the Dockerfile plus that image's options, with the labels on the published image. A change in either rebuilds just that image. Run the workflow with *force* to rebuild everything.
- **What is checked.** Each image is built and started, then `scripts/smoke.sh` confirms the editor and language server are there, the user is uid 1000 and the runtime's tools exist. Only a passing image is pushed.
- **Both architectures.** amd64 and arm64 are built on native runners and joined into one multi-arch tag.
- **Fresh.** Pinned in `images.json` with a checksum per architecture; the workflow warns when a newer release is out.
- **Language servers.** TypeScript in every image; Phpactor (MIT) in the PHP ones. Pinned in `images.json`.
- **Staying in step with the CLI.** LaraKube CLI offers runtimes and versions in its forms and pulls these images by tag. A non-blocking job reports when the two lists differ.

## Try one locally
```bash
docker build -t workspace-php \
  --build-arg BASE_IMAGE=docker.io/serversideup/php:8.4-cli \
  --build-arg RUNTIME=php \
  --build-arg FRESH_VERSION=0.5.13 \
  --build-arg FRESH_SHA256_AMD64="$(jq -r .fresh.sha256.amd64 images.json)" \
  --build-arg FRESH_SHA256_ARM64="$(jq -r .fresh.sha256.arm64 images.json)" \
  --build-arg PHPACTOR_VERSION="$(jq -r .languageServers.phpactor.version images.json)" \
  --build-arg PHPACTOR_SHA256="$(jq -r .languageServers.phpactor.sha256 images.json)" \
  --build-arg TYPESCRIPT_LANGUAGE_SERVER_VERSION=6.1.0 \
  --build-arg TYPESCRIPT_VERSION=7.1.2 \
  --build-arg INSTALL_NODE=1 \
  --build-arg PHP_EXTENSIONS="intl gd bcmath exif mongodb" .
scripts/smoke.sh workspace-php php
```

## Setup (once)
After the first successful run, open each package on GitHub (Packages) and set its visibility to **public**, so servers can pull it without credentials.
