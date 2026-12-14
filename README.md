# Helm Chart for Plausible Analytics
 
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](https://opensource.org/licenses/Apache-2.0) ![version](https://img.shields.io/github/tag/IMIO/helm-plausible-analytics.svg?label=release) ![test](https://github.com/IMIO/helm-plausible-analytics/actions/workflows/test.yaml/badge.svg) ![release](https://github.com/IMIO/helm-plausible-analytics/actions/workflows/release.yaml/badge.svg) [![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/imio)](https://artifacthub.io/packages/search?repo=imio)

## Introduction

This [Helm](https://helm.sh/) chart installs `Plausible Analytics` in a [Kubernetes](https://kubernetes.io/) cluster. 

## Prerequisites

> [!NOTE]
> The bundled PostgreSQL and ClickHouse are meant for development and testing. For production environments, it is recommended to use [CloudNativePG](https://github.com/cloudnative-pg/cloudnative-pg) for PostgreSQL and the [Altinity Kubernetes Operator for ClickHouse](https://github.com/Altinity/clickhouse-operator) for ClickHouse, and to point the chart to them (see [External databases](#external-databases)).

- Kubernetes cluster 1.25+
- Helm 3.8.0+
- PV provisioner support in the underlying infrastructure (Optional)
- PostgreSQL (Optional, installed by this chart with the [CloudPirates `postgres`](https://github.com/CloudPirates-io/helm-charts/tree/main/charts/postgres) chart and the official PostgreSQL 17 image)
- ClickHouse (Optional, installed by this chart from the official `clickhouse/clickhouse-server` image, with the [Plausible CE configuration](https://github.com/plausible/community-edition/tree/main/clickhouse))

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

Pre-release versions (e.g. `1.0.0-beta`) are only installed when asked for explicitly, with `--version 1.0.0-beta` or `--devel`.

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
| `plausibleInitContainers.enabled` | Wait for PostgreSQL (`pg_isready`) and ClickHouse (`curl` on `/ping`) before starting | `true` |
| `postgresql.enabled` | Install the bundled PostgreSQL (development and testing) | `true` |
| `postgresql.auth.username` / `.password` / `.database` | Bundled PostgreSQL superuser and database, must match `databaseURL` | `postgres` / `postgres` / `plausible_db` |
| `postgresql.persistence.enabled` | Keep the bundled PostgreSQL data in a PVC | `false` |
| `clickhouse.enabled` | Install the bundled ClickHouse (development and testing) | `true` |
| `clickhouse.auth.username` / `.password` / `.database` | Bundled ClickHouse user and database, must match `clickhouseDatabaseURL` | `clickhouse` / `password` / `plausible_events_db` |
| `clickhouse.image.tag` | Bundled ClickHouse version | `24.12.6.70-alpine` |
| `clickhouse.persistence.enabled` | Keep the bundled ClickHouse data in a PVC (`clickhouse.persistence.size`, `clickhouse.persistence.storageClass`) | `false` |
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

### Bundled databases

The bundled PostgreSQL and ClickHouse keep no data by default (`postgresql.persistence.enabled` and `clickhouse.persistence.enabled` are `false`): their data is lost when their pods are recreated.

`databaseURL` and `clickhouseDatabaseURL` are not derived from the bundled databases. Their defaults match the release name `plausible-analytics` and the default credentials: with another release name or other credentials, update them (hosts `<release>-postgresql:5432` and `<release>-clickhouse:8123`).

### External databases

Set `postgresql.enabled: false` and `clickhouse.enabled: false`, then point `databaseURL` and `clickhouseDatabaseURL` (or the existing secret) to your databases.

## Upgrading

### To 1.0.0

- The default image is `ghcr.io/plausible/community-edition` (the `plausible/analytics` image on Docker Hub stops at v2.0.0) and `image.tag` is empty: the deployed version follows the chart `appVersion` (v3.2.2). Remove any `image.tag` or `image.repository` override, and read the [Plausible release notes](https://github.com/plausible/analytics/releases) for the versions you skip.
- Migrations moved from the Plausible container command to the `migrate` init container.
- `totpVaultKey` no longer has a default value. With `helm upgrade`, the `TOTP_VAULT_KEY` already stored in the chart's secret is kept. When rendering without cluster access (`helm template`, Argo CD), set `totpVaultKey` to the key used so far if users enabled two-factor authentication, otherwise their 2FA secrets can no longer be decrypted.
- `clickhouseMaxBufferSize` is renamed `clickhouseMaxBufferSizeBytes` (`CLICKHOUSE_MAX_BUFFER_SIZE` is deprecated by Plausible). It was not applied before, nor was `clickhouseFlushIntervalMS`.
- `listenIP` is now applied, it was read from a misspelled key.
- `mailer.smtp.*` is now applied with `Bamboo.SMTPAdapter`, not only with `Bamboo.Mua`.
- `extra_geolocation.geonamesSourceFile` is now applied on its own, it used to depend on `extra_geolocation.geolite2CountryDB`.
- The bundled databases no longer come from Bitnami, whose images stopped receiving updates ([#33](https://github.com/IMIO/helm-plausible-analytics/issues/33)). PostgreSQL comes from the CloudPirates `postgres` chart (official image, PostgreSQL 17) and ClickHouse runs from the official image in this chart. The resource names (`<release>-postgresql`, `<release>-clickhouse`) and the `postgresql.auth.*` / `clickhouse.auth.*` keys are unchanged.
- With the bundled databases, the upgrade needs manual steps, see below.
- The Bitnami-only keys under `postgresql` and `clickhouse` are removed (`global`, `image.repository`, `port`, `replication`, `metrics`, `primary`, `volumePermissions`, `initdbScripts`, `initContainers`, `shards`, `replicaCount`, `zookeeper`). PostgreSQL persistence is now `postgresql.persistence.enabled` (was `postgresql.primary.persistence.enabled`).
- `plausibleInitContainers.clickhouse` and `plausibleInitContainers.curl.enabled` are removed: ClickHouse readiness is checked with `curl` on `/ping`, at the host and port of `clickhouseDatabaseURL`.

#### Upgrading the bundled databases

Kubernetes cannot update the PostgreSQL StatefulSet in place (its selector and service name change), so `helm upgrade` fails on it.

Without persistence (the default), delete it, then upgrade. The databases start empty, as after any restart of their pods. If an upgrade already failed on this StatefulSet, do the same.

```bash
kubectl -n <namespace> delete statefulset <release>-postgresql
helm upgrade <release> imio/plausible-analytics --version 1.0.0-beta -n <namespace> -f values.yaml
```

The old ClickHouse StatefulSet (`<release>-clickhouse-shard0`) is removed by the upgrade.

With persistence, the official images do not reuse the data written by the Bitnami images: stop Plausible, export the data, delete the old StatefulSets and volumes, upgrade, then restore the data.
Both releases must run the same Plausible version: upgrade to 1.0.0-alpha first if you run an older chart.
Change the passwords below if you do not use the defaults, then run it as a bash script: it stops at the first error, so nothing is deleted if an export fails.
If it stops, fix the cause and run it again from the step that failed.

```bash
set -euo pipefail
NS=<namespace> R=<release>
CH="clickhouse-client --user clickhouse --password password"
PLAUSIBLE=app.kubernetes.io/instance=$R,app.kubernetes.io/name=plausible-analytics

# 1. Stop Plausible, then export
kubectl -n $NS scale deployment -l $PLAUSIBLE --replicas=0
kubectl -n $NS wait --for=delete pod -l $PLAUSIBLE --timeout=5m
kubectl -n $NS exec $R-postgresql-0 -- env PGPASSWORD=postgres pg_dump -h 127.0.0.1 -U postgres -Fc plausible_db > plausible_db.dump
tables=$(kubectl -n $NS exec $R-clickhouse-shard0-0 -- $CH -q "SELECT name FROM system.tables WHERE database = 'plausible_events_db' AND engine LIKE '%MergeTree' AND name != 'schema_migrations'")
test -s plausible_db.dump
test -n "$tables"
for t in $tables; do
  kubectl -n $NS exec $R-clickhouse-shard0-0 -- $CH -q "SELECT * FROM plausible_events_db.$t FORMAT Native" > "$t.native"
done

# 2. Delete the old StatefulSets and their volumes
kubectl -n $NS delete statefulset $R-postgresql $R-clickhouse-shard0
kubectl -n $NS delete pvc data-$R-postgresql-0 data-$R-clickhouse-shard0-0

# 3. Upgrade (Plausible migrations create the new schema), then stop Plausible again.
#    Until the restore, Plausible knows no site, so it records no event.
helm upgrade $R imio/plausible-analytics --version 1.0.0-beta -n $NS -f values.yaml \
  --set postgresql.persistence.enabled=true --set clickhouse.persistence.enabled=true --wait
kubectl -n $NS scale deployment -l $PLAUSIBLE --replicas=0
kubectl -n $NS wait --for=delete pod -l $PLAUSIBLE --timeout=5m

# 4. Restore, then start Plausible
kubectl -n $NS exec -i $R-postgresql-0 -- pg_restore -U postgres -d plausible_db --clean --if-exists < plausible_db.dump
for f in *.native; do
  [ -s "$f" ] || continue  # empty table
  kubectl -n $NS exec -i $R-clickhouse-0 -- $CH -q "INSERT INTO plausible_events_db.${f%.native} FORMAT Native" < "$f"
done
kubectl -n $NS scale deployment -l $PLAUSIBLE --replicas=1
```

## Credits

Initially inspired by 
* [https://github.com/8gears/plausible-analytics-helm-chart](https://github.com/8gears/plausible-analytics-helm-chart).
* [Plausible Analytics Repository](https://github.com/plausible/analytics).

## Contributing

Feel free to contribute by making a [pull request](https://github.com/imio/helm-plausible-analytics/pull/new/master).

Please read the official [Helm Contribution Guide](https://github.com/helm/charts/blob/master/CONTRIBUTING.md) from Helm for more information on how you can contribute to this Chart.

## License

[Apache License 2.0](/LICENSE)
