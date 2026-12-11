# Helm Chart for Plausible Analytics
 
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](https://opensource.org/licenses/Apache-2.0) ![version](https://img.shields.io/github/tag/IMIO/helm-plausible-analytics.svg?label=release) ![test](https://github.com/IMIO/helm-plausible-analytics/actions/workflows/test.yaml/badge.svg) ![release](https://github.com/IMIO/helm-plausible-analytics/actions/workflows/release.yaml/badge.svg) [![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/imio)](https://artifacthub.io/packages/search?repo=imio)

## Introduction

This [Helm](https://helm.sh/) chart installs `Plausible Analytics` in a [Kubernetes](https://kubernetes.io/) cluster. 

## Prerequisites

> [!NOTE]
> For production environments, it is recommended to use [CloudNativePG](https://github.com/cloudnative-pg/cloudnative-pg) for PostgreSQL and the [ClickHouse Operator](https://github.com/Altinity/clickhouse-operator) for ClickHouse instead of the dependent Helm charts included here. The bundled charts are primarily intended for testing and development purposes. Be also aware of the upcoming changes to the bitnami catalog described in this [issue](https://github.com/bitnami/containers/issues/83267).

- Kubernetes cluster 1.12+
- Helm 3.0.0+
- PV provisioner support in the underlying infrastructure (Optional)
- Postgres DB (Optional, installed by this helm chart)
- ClickHouse (Optional, installed by this helm chart)

## Installation

### Add Helm repository

```bash
helm repo add imio https://imio.github.io/helm-charts
helm repo update
```

### Configure the chart

The following items can be set via `--set` flag during installation or configured by editing the `values.yaml` directly (need to download the chart first).

Feel free to modify the options in the [values.yaml file](values.yaml) before installation.

You will need to set the sensitive values in the values.yaml file before installing the chart. (Passwords and URL of the databases).

### Install the chart

```bash
helm install [RELEASE_NAME] imio/plausible-analytics
```

Pre-release versions (e.g. `1.0.0-alpha`) are only installed when asked for explicitly, with `--version 1.0.0-alpha` or `--devel`.

or by cloning this repository:

```bash
git clone https://github.com/imio/helm-plausible-analytics.git
cd helm-plausible-analytics
helm dep up
helm install plausible-analytics . -f values.yaml --namespace plausible-analytics --create-namespace
```

## Configuration

The following table lists the main configurable parameters of the plausible-analytics chart and their default values.
See the [values.yaml](values.yaml) file for all of them, and the [Plausible CE configuration](https://github.com/plausible/community-edition/wiki/configuration) for the meaning of each environment variable.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `baseURL` | Public URL of the instance (`BASE_URL`) | `http://plausible-analytics.local` |
| `listenIP` | IP address Plausible listens on (`LISTEN_IP`) | `0.0.0.0` |
| `httpPort` | Port Plausible listens on (`HTTP_PORT`), also used as the container port | `8000` |
| `secretKeyBase` | `SECRET_KEY_BASE`. When empty, generated on install and kept on upgrade (see below) | `""` |
| `totpVaultKey` | `TOTP_VAULT_KEY`, Base64 encoded 32 bytes (`openssl rand -base64 32`). When empty, the key already in the secret is kept, otherwise Plausible derives it from `SECRET_KEY_BASE` | `""` |
| `disableRegistration` | `DISABLE_REGISTRATION` (`true`, `false` or `invite_only`) | `false` |
| `logFailedLoginAttempts` | `LOG_FAILED_LOGIN_ATTEMPTS` | `false` |
| `databaseURL` | PostgreSQL connection string (`DATABASE_URL`) | bundled PostgreSQL |
| `databaseCA` | CA certificate (PEM) for the PostgreSQL connection (`DATABASE_CACERTFILE`) | `null` |
| `clickhouseDatabaseURL` | ClickHouse connection string (`CLICKHOUSE_DATABASE_URL`) | bundled ClickHouse |
| `clickhouseFlushIntervalMS` | `CLICKHOUSE_FLUSH_INTERVAL_MS`, Plausible default when empty | `""` |
| `clickhouseMaxBufferSizeBytes` | `CLICKHOUSE_MAX_BUFFER_SIZE_BYTES`, Plausible default when empty | `""` |
| `plausibleInitContainers.enabled` | Wait for PostgreSQL and ClickHouse before starting | `true` |
| `secret.create` | Create the secret from the values above | `true` |
| `secret.existingSecret` | Name of an existing secret to use instead (see below) | `""` |
| `mailer.enabled` | Send transactional emails | `false` |
| `mailer.adapter` | `Bamboo.Mua`, `Bamboo.SMTPAdapter`, `Bamboo.PostmarkAdapter`, `Bamboo.MailgunAdapter`, `Bamboo.MandrillAdapter` or `Bamboo.SendGridAdapter` | `""` |
| `mailer.smtp.*` | SMTP settings (`SMTP_*`), used by `Bamboo.Mua` and `Bamboo.SMTPAdapter` | |
| `image.repository` | Plausible image | `ghcr.io/plausible/community-edition` |
| `image.tag` | Image tag, defaults to the chart `appVersion` | `""` |
| `extraEnv` | Extra environment variables | `[]` |
| `extraVolumes` / `extraVolumeMounts` | Extra volumes and their mounts | `[]` |

### Generated keys

With `secret.create: true`, the chart reads its own secret back (Helm `lookup`) to keep `SECRET_KEY_BASE` and `TOTP_VAULT_KEY` from one release to the next.
Changing `SECRET_KEY_BASE` logs every user out and, when `TOTP_VAULT_KEY` is derived from it, makes the stored two-factor secrets unreadable.
`lookup` needs access to the cluster: with `helm template`, `--dry-run` or Argo CD, a new `SECRET_KEY_BASE` is generated on every render, so set `secretKeyBase` (and optionally `totpVaultKey`) or use an existing secret.

### Existing secret

With `secret.create: false`, the secret named by `secret.existingSecret` must contain `SECRET_KEY_BASE`, `DATABASE_URL` and `CLICKHOUSE_DATABASE_URL`.
`TOTP_VAULT_KEY` is optional. Depending on the features enabled, it must also contain `DATABASE_CA`, `SMTP_USER_PWD`, `POSTMARK_API_KEY`, `MAILGUN_API_KEY`, `MANDRILL_API_KEY`, `SENDGRID_API_KEY`, `MAXMIND_LICENSE_KEY`, `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`.

### Database migrations

Database creation and migrations (`db createdb` then `db migrate`) run in the `migrate` init container, with the same environment as Plausible and without probes, so a long ClickHouse migration is not interrupted.
The Plausible container only starts once they are done.

## Upgrading

### To 1.0.0

- The default image is `ghcr.io/plausible/community-edition` (the `plausible/analytics` image on Docker Hub stops at v2.0.0) and `image.tag` is empty: the deployed version follows the chart `appVersion` (v3.2.2). Remove any `image.tag` or `image.repository` override, and read the [Plausible release notes](https://github.com/plausible/analytics/releases) for the versions you skip.
- Migrations moved from the Plausible container command to the `migrate` init container.
- `totpVaultKey` no longer has a default value. With `helm upgrade`, the `TOTP_VAULT_KEY` already stored in the chart's secret is kept. When rendering without cluster access (`helm template`, Argo CD), set `totpVaultKey` to the key used so far if users enabled two-factor authentication, otherwise their 2FA secrets can no longer be decrypted.
- `clickhouseMaxBufferSize` is renamed `clickhouseMaxBufferSizeBytes` (`CLICKHOUSE_MAX_BUFFER_SIZE` is deprecated by Plausible). It was not applied before, nor was `clickhouseFlushIntervalMS`.
- `listenIP` is now applied, it was read from a misspelled key.
- `mailer.smtp.*` is now applied with `Bamboo.SMTPAdapter`, not only with `Bamboo.Mua`.
- `extra_geolocation.geonamesSourceFile` is now applied on its own, it used to depend on `extra_geolocation.geolite2CountryDB`.

## Credits

Initially inspired by 
* [https://github.com/8gears/plausible-analytics-helm-chart](https://github.com/8gears/plausible-analytics-helm-chart).
* [Plausible Analytics Repository](https://github.com/plausible/analytics).

## Contributing

Feel free to contribute by making a [pull request](https://github.com/imio/helm-plausible-analytics/pull/new/master).

Please read the official [Helm Contribution Guide](https://github.com/helm/charts/blob/master/CONTRIBUTING.md) from Helm for more information on how you can contribute to this Chart.

## License

[Apache License 2.0](/LICENSE)
