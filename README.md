# edge-docker-php

## Provided Software
* FrankenPHP (PHP + Caddy)
* Composer

## Configuration Options
Most configuration can be done with environment variables. Here are some of the available non-standard options:

| Environment       | Default | Description |
| -------------     | ------- | --- |
| PHP_DISPLAY_ERRORS | Off    | Display PHP errors in the browser, *not* recommended for production |
| PHP_OPCACHE_VALIDATE | Off   | Forces OPcache to check for updates on every request, turn Off for production |
| PHP_TIMEZONE      | Europe/London | Specify the PHP date.timezone |
| PHP_MEMORY_LIMIT  | 2G       | Specify the PHP memory limit |
| WEB_ROOT          | /var/www | Set's the web server root directory |
| WEB_PUBLIC        | -       | A suffix to the WEB_ROOT to only serve files from this location |
| SMTP_HOST         | smtp.mailtrap.io | Set SMTP hostname (uses MSMTP for sendmail) |
| SMTP_PORT         | 2525    | Set SMTP port |
| SMTP_USER         | -       | Set SMTP username |
| SMTP_FROM         | -       | Set SMTP envelope-from header |
| SMTP_PASS         | -       | Set SMTP password |
| SMTP_TLS          | On      | Enable TLS support, by default STARTTLS is enabled on port 587 |
| SMTP_CHECK_CERTS  | On      | Specifying *Off* will disable SMTP TLS certificate checks |

## FrankenPHP Configuration

This repo publishes `outeredge/edge-docker-php:8.3-frankenphp` and `:8.4-frankenphp`. These variants run [FrankenPHP](https://frankenphp.dev/) (Caddy + PHP, single process) and are intended for **Google Cloud Run** and similar serverless container platforms.

There are also `-frankenphp-super` variants that use supervisor to run FrankenPHP alongside sidecars like Valkey and Google Cloud SQL Proxy.

| Environment | Default | Description |
| --- | --- | --- |
| `CADDY_ADMIN` | `off` | Caddy admin API socket (e.g. `localhost:2019` for live inspection) |
| `CADDY_AUTO_HTTPS` | `off` | TLS strategy: `on` for ACME certs, `off` for upstream termination (Cloud Run, etc.) |
| `CADDY_GLOBAL_OPTIONS` | - | Global escape hatch for `debug` or custom `order` directives |
| `CADDY_EXTRA_CONFIG` | - | Top-level escape hatch for named snippets or additional sites |
| `CADDY_SERVER_EXTRA_DIRECTIVES` | - | Extra directives/overrides (e.g. `header`, `basicauth`, `X-Robots-Tag`) |
| `CADDY_CONF` | `default` | App-specific config from `/etc/caddy/conf.d/${CADDY_CONF}.caddy` |
| `CADDY_ENCODINGS` | `zstd br gzip` | Space-separated list of compression encodings |
| `FRANKENPHP_CONFIG` | - | Runtime tuning, e.g. `num_threads 8` or `worker /var/www/public/index.php 4` |
| `MAX_REQUEST_SIZE` | `32MB` | Maximum inbound request body size (Cloud Run limit is 32MB) |
| `PORT` | `8080` | Note, services like Cloud Run set this automatically |
| `SERVER_NAME` | `:$PORT` | The domain or port to bind to (e.g. `app.example.com`) |

To add app-level Caddy rules, drop a file at `$WEB_ROOT/Caddyfile` - it is imported automatically.

### What's different

- Single process (standard variant): FrankenPHP runs as PID 1. No supervisord, no PHP-FPM, no cron, no SSH, no Valkey sidecar, no `sudo`.
- Supervisor variant (`-frankenphp-super`): Runs `supervisord` as PID 1 with Valkey and Cloud SQL Proxy included.
- Runs as non-root user `edge` with `CAP_NET_BIND_SERVICE` removed - cannot bind privileged ports.
- Read-only-rootfs friendly.
- Debian base image.

### Additional Site Blocks

To add entirely new site blocks (e.g. for an admin domain, metrics endpoint, or monitoring), drop `.caddyfile` files into `/etc/caddy/Caddyfile.d/`. These are imported at the top level, outside of the primary site block.

## Dev Images (`outeredge/edge-docker-php-dev`)

The `dev/` directory in this repo builds the development variants, published as `outeredge/edge-docker-php-dev`. They are built `FROM outeredge/edge-docker-php:{ver}-frankenphp-super` and add:

* Xdebug (toggleable at runtime)
* Node.js (20 on PHP 8.3, 24 on PHP 8.4. 26 on PHP 8.5) with Grunt, Gulp, agent-browser and Kilo CLI's
* code-server (VS Code in the browser)
* Magerun2, GitLab CLI (`glab`), GitHub CLI (`gh`), ImageMagick, jq, ripgrep, sass and other dev tooling
* `oe`, the outer/edge task handover CLI for Kilo
* A `/dev.sh` startup script that enables Xdebug based on `$XDEBUG_ENABLE` before handing off to the base image's `launch.sh`

The dev layer uses its own include file (`dev/Dockerfile.common-frankenphp-dev`). Dev builds use the `dev/` directory as their build context with a single shared `dev/.dockerignore`; the root `.dockerignore` excludes `dev/` so the prod images' blanket `COPY . /` never sees dev files.

The publish script builds dev images without Docker's cache so `glab` and `gh` are resolved to their latest releases and `oe` comes from the latest successful `build` artifacts on [`outeredge/cli` master](https://gitlab.com/outeredge/cli/-/pipelines?ref=master). No release tag is needed. The build checks the binary against the checksum from the same artifact archive. Production images don't include `oe` or need GitLab access.

Export `GITLAB_TOKEN` with access to read the private CLI project's job artifacts before running `publish.sh` for a dev image. For a direct dev build, use `--no-cache --secret id=oe_gitlab_token,env=GITLAB_TOKEN`. The token is passed as a BuildKit secret and isn't stored in the published image. The binary is public once included in the image.

| Environment       | Default | Description |
| -------------     | ------- | --- |
| XDEBUG_ENABLE     | Off     | Enables the Xdebug PHP extension |

You can also quickly enable or disable Xdebug on demand using the CLI:
```bash
xdebug on
xdebug off
```

### Dev image variants

| Tag                | Base                                       | Web server  | Process model            |
| ------------------ | ------------------------------------------ | ----------- | ------------------------ |
| `8.3-frankenphp` / `8.4-frankenphp` / `8.5-frankenphp` | `outeredge/edge-docker-php:8.x-frankenphp-super` | FrankenPHP/Caddy | supervisord (multi-proc, runs as `edge`) |
| `magento-<version>` | `outeredge/edge-docker-php-dev:<php>-frankenphp` | FrankenPHP/Caddy | supervisord (pre-installed Magento project) |

The `-frankenphp` variants ship Node. They include `valkey` and `cloud-sql-proxy` managed by a non-root supervisord. These variants run as the unprivileged `edge` user with no `sudo`, no nginx, and no php-fpm. Caddy listens on `${PORT}` (default `8080`).

Dev images idle by default so workspace tooling can check out the repository before starting services. In a meldit.io workspace, add `/dev.sh` to the project's `.devcontainer.json`:

```json
{
  "postStartCommand": {
    "supervisord": "/dev.sh"
  }
}
```

`/dev.sh` starts Supervisor with the project environment, including `$WEB_ROOT/.env` if present. If `postCreateCommand` generates `.env`, leave the task waiting for post-create setup (meldit's default).

### Dev invocation modes

| Invocation | What happens |
|------------|--------------|
| `docker run <image>` | `/launch.sh` runs `sleep infinity`. No application services start. |
| `docker run <image> /dev.sh` | `/dev.sh` runs dev setup and starts Supervisor (web server and sidecars). |
| `docker run <image> /dev.sh frankenphp run --config /etc/caddy/Caddyfile` | launch.sh execs `/dev.sh frankenphp …` → dev.sh setup → execs frankenphp directly (single-proc). |
| `docker run <image> /dev.sh bash` | launch.sh execs `/dev.sh bash` → dev.sh setup (xdebug toggle) → interactive shell. |
| `docker run <image> bash` | launch.sh execs `bash` directly — dev.sh is bypassed (CMD overridden), identical to upstream behaviour. |

## Publishing

Images are published manually with `publish.sh`. No arguments builds **all** images in dependency order (prod → dev → magento); a target argument builds that image **plus its full upstream chain**; the `--only` flag restricts the run to exactly the named target:

| Command | Builds |
|---------|--------|
| `./publish.sh` | Everything: prod 8.3/8.4/8.5 → dev images → all Magento images |
| `./publish.sh 8.4` | prod 8.4 (standard + super) → dev 8.4 → magento 2.4.9 |
| `./publish.sh dev 8.3` | prod 8.3 chain → dev 8.3 → magento 2.4.8-p5, 2.4.7-p10 |
| `./publish.sh magento 2.4.9` | prod + dev chain for 8.4 → magento-2.4.9 |
| `./publish.sh --only 8.4` | Only prod 8.4 (standard + super) |
| `./publish.sh --only dev 8.4` | Only dev 8.4 |
| `./publish.sh --only magento 2.4.9` | Only magento-2.4.9 |

Magento builds require `$MAGENTO_COMPOSER_AUTH` (repo.magento.com credentials); when unset, magento builds are skipped with a warning instead of failing the whole run. `DOCKER_USER`/`DOCKER_PASS` are used for an optional Docker Hub login.
