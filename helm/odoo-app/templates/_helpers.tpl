{{/*
Expand the name of the chart.
*/}}
{{- define "odoo-app.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "odoo-app.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "odoo-app.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: {{ include "odoo-app.name" . }}
{{- end }}

{{/*
Odoo selector labels
*/}}
{{- define "odoo-app.odooSelectorLabels" -}}
app.kubernetes.io/name: {{ include "odoo-app.name" . }}-odoo
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
PostgreSQL selector labels
*/}}
{{- define "odoo-app.postgresSelectorLabels" -}}
app.kubernetes.io/name: {{ include "odoo-app.name" . }}-postgresql
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
ServiceAccount name
*/}}
{{- define "odoo-app.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "odoo-app.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Resolve StorageClass for Odoo
*/}}
{{- define "odoo-app.odooStorageClass" -}}
{{- default .Values.global.storageClass .Values.odoo.persistence.storageClass -}}
{{- end }}

{{/*
Resolve StorageClass for PostgreSQL
*/}}
{{- define "odoo-app.postgresStorageClass" -}}
{{- default .Values.global.storageClass .Values.postgresql.persistence.storageClass -}}
{{- end }}
