{{- /* Gateway API entry (global.entry.mode=gateway): shared helpers. */}}

{{- define "teable-infra.gatewayName" -}}
{{- ((((.Values.global).entry).gateway).name) | default "public" -}}
{{- end }}

{{- /* Namespace of the Gateway, its policies and every route to an umbrella Service:
       the infra-service namespace, where the TLS secrets of the certificates live. */}}
{{- define "teable-infra.gatewayNamespace" -}}
{{- .Values.infraService.namespaceOverride | default .Release.Namespace -}}
{{- end }}

{{- /* The HTTPS listeners, one per public hostname, as a YAML list of
       {name, hostname, secretName}. Hostnames and TLS secret names are the ones the
       Ingress objects of the same components use, so the certificates already issued
       are picked up as they are. A component whose ingress.enabled flag is off gets no
       route, and a hostname no enabled component uses gets no listener.
       One certificate per listener: listeners that share a certificate lose HTTP/2
       (Envoy Gateway turns it off when certificates overlap), so several hostnames on
       one certificate (ingress.additionalHosts) are refused. */}}
{{- define "teable-infra.gatewaySites" -}}
{{- $server := index .Values "opensandbox-server" -}}
{{- $sites := list -}}
{{- $seen := dict -}}
{{- $infraHost := .Values.infraService.ingress.host | default (include "teable-infra.infraHost" .) -}}
{{- if or .Values.infraService.ingress.additionalHosts .Values.gitRegistry.ingress.additionalHosts $server.server.ingress.additionalHosts -}}
{{- fail "global.entry.mode=gateway does not support ingress.additionalHosts (several hostnames on one certificate): give each hostname its own certificate, or use global.entry.mode=ingress." -}}
{{- end -}}
{{- $tlsOff := list -}}
{{- if and .Values.infraService.enabled .Values.infraService.ingress.enabled (not .Values.infraService.ingress.tls.enabled) -}}{{- $tlsOff = append $tlsOff "infraService.ingress.tls.enabled" -}}{{- end -}}
{{- if and .Values.teable.enabled .Values.teable.ingress.enabled (not .Values.teable.ingress.tls.enabled) -}}{{- $tlsOff = append $tlsOff "teable.ingress.tls.enabled" -}}{{- end -}}
{{- if and .Values.appRuntime.enabled (ne (toString .Values.appRuntime.ingress.enabled) "false") (not .Values.appRuntime.ingress.tls.enabled) -}}{{- $tlsOff = append $tlsOff "appRuntime.ingress.tls.enabled" -}}{{- end -}}
{{- if and $server.server.gateway.enabled $server.server.gateway.ingress.enabled (not $server.server.gateway.ingress.tls.enabled) -}}{{- $tlsOff = append $tlsOff "opensandbox-server.server.gateway.ingress.tls.enabled" -}}{{- end -}}
{{- if $tlsOff -}}
{{- fail (printf "global.entry.mode=gateway terminates TLS at the Gateway, but %s is false. Use global.entry.mode=external-nginx when TLS ends in front of the cluster." (join ", " $tlsOff)) -}}
{{- end -}}
{{- /* infra host: sandbox API (/v1), console and API, git (shared host), S3 (shared host) */ -}}
{{- if or (and .Values.infraService.enabled .Values.infraService.ingress.enabled) $server.server.ingress.enabled -}}
{{- $sites = append $sites (dict "name" "https-infra" "hostname" $infraHost "secretName" (.Values.infraService.ingress.tls.secretName | default (printf "%s-tls" $infraHost))) -}}
{{- $_ := set $seen $infraHost "https-infra" -}}
{{- end -}}
{{- if and .Values.gitRegistry.enabled .Values.gitRegistry.ingress.enabled -}}
{{- $h := .Values.gitRegistry.ingress.host | default (include "teable-infra.infraHost" .) -}}
{{- if not (hasKey $seen $h) -}}
{{- $sites = append $sites (dict "name" "https-git" "hostname" $h "secretName" (.Values.gitRegistry.ingress.tls.secretName | default (printf "%s-tls" (include "teable-infra.infraHost" .)))) -}}
{{- $_ := set $seen $h "https-git" -}}
{{- end -}}
{{- end -}}
{{- if and .Values.minio.enabled .Values.minio.ingress.enabled -}}
{{- $h := include "teable-infra.s3Host" . -}}
{{- if not (hasKey $seen $h) -}}
{{- $sites = append $sites (dict "name" "https-s3" "hostname" $h "secretName" (.Values.minio.ingress.tls.secretName | default (printf "%s-tls" $h))) -}}
{{- $_ := set $seen $h "https-s3" -}}
{{- end -}}
{{- end -}}
{{- if and $server.server.gateway.enabled $server.server.gateway.ingress.enabled -}}
{{- $h := $server.server.gateway.ingress.host | default $server.server.gateway.host | default (include "teable-infra.sandboxWildcard" .) -}}
{{- if not (hasKey $seen $h) -}}
{{- $sites = append $sites (dict "name" "https-sandbox" "hostname" $h "secretName" ($server.server.gateway.ingress.tls.secretName | default (printf "%s-tls" ($h | trimPrefix "*.")))) -}}
{{- $_ := set $seen $h "https-sandbox" -}}
{{- end -}}
{{- end -}}
{{- if and .Values.appRuntime.enabled (ne (toString .Values.appRuntime.ingress.enabled) "false") -}}
{{- $h := .Values.appRuntime.ingress.wildcardDomain | default (include "teable-infra.appWildcard" .) -}}
{{- $secret := "app-wildcard-tls" -}}
{{- if hasKey .Values.appRuntime.ingress.tls "secretName" -}}{{- $secret = .Values.appRuntime.ingress.tls.secretName -}}{{- end -}}
{{- if not (hasKey $seen $h) -}}
{{- $sites = append $sites (dict "name" "https-app" "hostname" $h "secretName" $secret) -}}
{{- $_ := set $seen $h "https-app" -}}
{{- end -}}
{{- range .Values.appRuntime.customDomains -}}
{{- $ch := .host | lower | trimSuffix "." -}}
{{- $cname := include "teable-infra.appCustomDomainName" $ch -}}
{{- if not (hasKey $seen $ch) -}}
{{- $sites = append $sites (dict "name" $cname "hostname" $ch "secretName" (.tlsSecretName | default (printf "%s-tls" $cname))) -}}
{{- $_ := set $seen $ch $cname -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- if and .Values.teable.enabled .Values.teable.ingress.enabled -}}
{{- $h := include "teable-infra.teableHost" . -}}
{{- if not (hasKey $seen $h) -}}
{{- $sites = append $sites (dict "name" "https-teable" "hostname" $h "secretName" (.Values.teable.ingress.tls.secretName | default "teable-tls")) -}}
{{- $_ := set $seen $h "https-teable" -}}
{{- end -}}
{{- end -}}
{{- toYaml $sites -}}
{{- end }}

{{- /* Listener name serving a hostname. Params: root, host. */}}
{{- define "teable-infra.gatewaySection" -}}
{{- $host := .host -}}
{{- $name := "" -}}
{{- range (include "teable-infra.gatewaySites" .root | fromYamlArray) -}}
{{- if eq .hostname $host -}}{{- $name = .name -}}{{- end -}}
{{- end -}}
{{- $name -}}
{{- end }}

{{- /* parentRefs entry of a route on the listener serving a hostname. Params: root, host. */}}
{{- define "teable-infra.gatewayParentRef" -}}
- group: gateway.networking.k8s.io
  kind: Gateway
  name: {{ include "teable-infra.gatewayName" .root | quote }}
  namespace: {{ include "teable-infra.gatewayNamespace" .root | quote }}
  sectionName: {{ include "teable-infra.gatewaySection" . | quote }}
{{- end }}

{{- /* Filters every forwarding rule carries.
       Request: the headers the backends used to get from ingress-nginx and still read,
       filled in by the entry from the actual connection (the copies a client may send are
       dropped by the ClientTrafficPolicy first). The %...% values are expanded by Envoy.
       Response: HSTS, which ingress-nginx added to every HTTPS response by default, and
       X-Robots-Tag when the caller passes noindex (a dict with that key set). */}}
{{- define "teable-infra.gatewayRouteFilters" -}}
- type: RequestHeaderModifier
  requestHeaderModifier:
    set:
      - name: X-Forwarded-Host
        value: "%REQ(:AUTHORITY)%"
      - name: X-Forwarded-Port
        value: "443"
      - name: X-Forwarded-Scheme
        value: https
      - name: X-Scheme
        value: https
      - name: X-Real-IP
        value: "%DOWNSTREAM_REMOTE_ADDRESS_WITHOUT_PORT%"
- type: ResponseHeaderModifier
  responseHeaderModifier:
    set:
      - name: Strict-Transport-Security
        value: max-age=31536000; includeSubDomains
      {{- if .noindex }}
      - name: X-Robots-Tag
        value: noindex, nofollow
      {{- end }}
{{- end }}

{{- /* Labels of the Gateway API objects. Param: root. */}}
{{- define "teable-infra.gatewayLabels" -}}
app.kubernetes.io/name: entry-gateway
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: opensandbox
{{- end }}
