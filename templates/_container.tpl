{{/*
Environment and volume mounts shared by the "migrate" init container and the
main Plausible container: both load the same runtime configuration.
*/}}

{{- define "plausible-analytics.env" -}}
{{- if .Values.baseURL }}
- name: BASE_URL
  value: {{ .Values.baseURL | toString | quote }}
{{- end }}
{{- if .Values.listenIP }}
- name: LISTEN_IP
  value: {{ .Values.listenIP | toString | quote }}
{{- end }}
- name: HTTP_PORT
  value: {{ .Values.httpPort | toString | quote }}
- name: SECRET_KEY_BASE
  valueFrom:
    secretKeyRef:
      key: SECRET_KEY_BASE
      name: {{ include "plausible-analytics.secretName" . }}
- name: TOTP_VAULT_KEY
  valueFrom:
    secretKeyRef:
      key: TOTP_VAULT_KEY
      name: {{ include "plausible-analytics.secretName" . }}
      optional: true
{{- if not (kindIs "invalid" .Values.disableRegistration) }}{{/* null: Plausible's own default */}}
- name: DISABLE_REGISTRATION
  value: {{ .Values.disableRegistration | toString | quote }}
{{- end }}
{{- if .Values.logFailedLoginAttempts }}
- name: LOG_FAILED_LOGIN_ATTEMPTS
  value: {{ .Values.logFailedLoginAttempts | toString | quote }}
{{- end }}
- name: DATABASE_URL
  valueFrom:
    secretKeyRef:
      key: DATABASE_URL
      name: {{ include "plausible-analytics.secretName" . }}
{{- if .Values.databaseCA }}
- name: DATABASE_CACERTFILE
  value: /etc/ssl/certs/plausible/database-ca.pem
{{- end }}
- name: CLICKHOUSE_DATABASE_URL
  valueFrom:
    secretKeyRef:
      key: CLICKHOUSE_DATABASE_URL
      name: {{ include "plausible-analytics.secretName" . }}
{{- if .Values.clickhouseFlushIntervalMS }}
- name: CLICKHOUSE_FLUSH_INTERVAL_MS
  value: {{ .Values.clickhouseFlushIntervalMS | int64 | toString | quote }}
{{- end }}
{{- if .Values.clickhouseMaxBufferSizeBytes }}
- name: CLICKHOUSE_MAX_BUFFER_SIZE_BYTES
  value: {{ .Values.clickhouseMaxBufferSizeBytes | int64 | toString | quote }}
{{- end }}
{{- if .Values.mailer.enabled }}
{{- if .Values.mailer.email }}
- name: MAILER_EMAIL
  value: {{ .Values.mailer.email | toString | quote }}
{{- end }}
{{- if .Values.mailer.adapter }}
- name: MAILER_ADAPTER
  value: {{ .Values.mailer.adapter | toString | quote }}
{{- end }}
{{- if has .Values.mailer.adapter (list "Bamboo.Mua" "Bamboo.SMTPAdapter") }}
{{- if .Values.mailer.smtp.host }}
- name: SMTP_HOST_ADDR
  value: {{ .Values.mailer.smtp.host | toString | quote }}
{{- end }}
{{- if .Values.mailer.smtp.port }}
- name: SMTP_HOST_PORT
  value: {{ .Values.mailer.smtp.port | toString | quote }}
{{- end }}
{{- if .Values.mailer.smtp.auth }}
{{- if .Values.mailer.smtp.username }}
- name: SMTP_USER_NAME
  value: {{ .Values.mailer.smtp.username | toString | quote }}
{{- end }}
- name: SMTP_USER_PWD
  valueFrom:
    secretKeyRef:
      key: SMTP_USER_PWD
      name: {{ include "plausible-analytics.secretName" . }}
{{- end }}
{{- if .Values.mailer.smtp.ssl }}
- name: SMTP_HOST_SSL_ENABLED
  value: {{ .Values.mailer.smtp.ssl | toString | quote }}
{{- end }}
{{- if .Values.mailer.smtp.retries }}
- name: SMTP_RETRIES
  value: {{ .Values.mailer.smtp.retries | toString | quote }}
{{- end }}
{{- end }}
{{- if eq .Values.mailer.adapter "Bamboo.PostmarkAdapter" }}
- name: POSTMARK_API_KEY
  valueFrom:
    secretKeyRef:
      key: POSTMARK_API_KEY
      name: {{ include "plausible-analytics.secretName" . }}
{{- end }}
{{- if eq .Values.mailer.adapter "Bamboo.MailgunAdapter" }}
- name: MAILGUN_API_KEY
  valueFrom:
    secretKeyRef:
      key: MAILGUN_API_KEY
      name: {{ include "plausible-analytics.secretName" . }}
{{- if .Values.mailer.mailgun.domain }}
- name: MAILGUN_DOMAIN
  value: {{ .Values.mailer.mailgun.domain | toString | quote }}
{{- end }}
{{- if .Values.mailer.mailgun.baseURI }}
- name: MAILGUN_BASE_URI
  value: {{ .Values.mailer.mailgun.baseURI | toString | quote }}
{{- end }}
{{- end }}
{{- if eq .Values.mailer.adapter "Bamboo.MandrillAdapter" }}
- name: MANDRILL_API_KEY
  valueFrom:
    secretKeyRef:
      key: MANDRILL_API_KEY
      name: {{ include "plausible-analytics.secretName" . }}
{{- end }}
{{- if eq .Values.mailer.adapter "Bamboo.SendGridAdapter" }}
- name: SENDGRID_API_KEY
  valueFrom:
    secretKeyRef:
      key: SENDGRID_API_KEY
      name: {{ include "plausible-analytics.secretName" . }}
{{- end }}
{{- end }}
{{- if .Values.geolocation.enabled }}
- name: MAXMIND_LICENSE_KEY
  valueFrom:
    secretKeyRef:
      key: MAXMIND_LICENSE_KEY
      name: {{ include "plausible-analytics.secretName" . }}
{{- if .Values.geolocation.maxmind.edition }}
- name: MAXMIND_EDITION
  value: {{ .Values.geolocation.maxmind.edition | toString | quote }}
{{- end }}
{{- if .Values.geolocation.geolite2CountryDB }}
- name: GEOLITE2_COUNTRY_DB
  value: {{ .Values.geolocation.geolite2CountryDB | toString | quote }}
{{- end }}
{{- if .Values.geolocation.geonamesSourceFile }}
- name: GEONAMES_SOURCE_FILE
  value: {{ .Values.geolocation.geonamesSourceFile | toString | quote }}
{{- end }}
{{- end }}
{{- if .Values.google.enabled }}
- name: GOOGLE_CLIENT_ID
  valueFrom:
    secretKeyRef:
      key: GOOGLE_CLIENT_ID
      name: {{ include "plausible-analytics.secretName" . }}
- name: GOOGLE_CLIENT_SECRET
  valueFrom:
    secretKeyRef:
      key: GOOGLE_CLIENT_SECRET
      name: {{ include "plausible-analytics.secretName" . }}
{{- end }}
{{- with .Values.extraEnv }}
{{ toYaml . }}
{{- end }}
{{- end -}}

{{- define "plausible-analytics.volumeMounts" -}}
{{- if .Values.databaseCA }}
- name: database-ca
  mountPath: /etc/ssl/certs/plausible/
  readOnly: true
{{- end }}
{{- with .Values.extraVolumeMounts }}
{{ toYaml . }}
{{- end }}
{{- end -}}
