# Helm: choosing the entry (Ingress or Gateway API)

> Applies to: Helm installs made with a chart older than this release, which
> rendered Ingress objects (usually served by ingress-nginx). New installs
> already use the Gateway API entry. Docker installs are not affected.
>
> Reversible: nothing here touches your data, and every step can be undone.

## What changed

The chart's default entry, `global.entry.mode`, is now `gateway`: a Gateway
and its routes, served by [Envoy Gateway](https://gateway.envoyproxy.io/),
instead of Ingress objects. The Ingress entry assumed ingress-nginx, which has
been retired upstream and no longer receives security fixes.

An upgrade never switches your entry on its own. If the release still has its
Ingress objects and you have not chosen, `helm upgrade` stops with a message
and changes nothing. Pick one of the two paths below.

## Path A: keep the Ingress entry

Add this to your values and upgrade as usual:

```yaml
global:
  entry:
    mode: ingress
```

Nothing else changes: same Ingress objects, same certificates, same DNS. You
keep running whichever Ingress controller you have today.

## Path B: move to the Gateway API entry

The Gateway gets its own load balancer, so both entries run side by side until
you move DNS. Each step leaves you on a working entry.

**1. Install Envoy Gateway** (once per cluster; `helm/README.md`, "Entry"):

```bash
helm install eg oci://docker.io/envoyproxy/gateway-helm --version 1.10.0 \
  -n envoy-gateway-system --create-namespace
```

**2. Render the Gateway next to your Ingress objects.** Add to your values and
upgrade:

```yaml
global:
  entry:
    legacyIngress: keep
    # gateway:
    #   envoyProxy:
    #     service:
    #       annotations: {}   # what your cloud needs for a public load balancer
```

Expect: `kubectl get gateway public -n opensandbox-system` shows
`PROGRAMMED=True` and an address, and `kubectl get certificate -A` shows every
certificate `READY=True`. The listeners use the TLS secrets you already have.
If the Gateway is not programmed, your Ingress entry is untouched: fix and
upgrade again, or remove `legacyIngress` and set `mode: ingress` to go back.

Published apps: with the Gateway entry, apps are reached through one wildcard
route (`appRuntime.ingress.mode: gateway`) instead of an Ingress per app. If
you had left that value at its old default, it switches in this step: apps
already published keep working on both entries, and the wildcard certificate
is issued again in the release namespace — wait for it to be ready.

**3. Check the new entry before moving DNS**, using the Gateway's address:

```bash
ADDR=<address from step 2>
curl -sS -o /dev/null -w '%{http_code}\n' --resolve <baseDomain>:443:$ADDR https://<baseDomain>/
curl -sS -o /dev/null -w '%{http_code}\n' --resolve infra.<baseDomain>:443:$ADDR https://infra.<baseDomain>/
```

**4. Move DNS.** Point the four records (`<baseDomain>`, `infra.`, `*.app.`,
`*.sandbox.`) and any app custom domains at the Gateway's address. Wait for
the old records to expire and for your Ingress controller's access log to go
quiet. To go back, point the records at the old address again.

**5. Remove the Ingress objects.** Change `legacyIngress: keep` to
`legacyIngress: remove` and upgrade. Then, if nothing else uses them:

```bash
kubectl -n app-deploy delete ingress --all    # per-app Ingress objects from the old app mode
helm uninstall ingress-nginx -n ingress-nginx
```

## Things to check for your install

- **Egress policies.** If you allowed sandboxes or apps to reach your Ingress
  controller's pods (`additionalAllowedPeers`), allow the Envoy pods as well
  before step 4; the values file shows the selector.
- **App custom domains.** Their HTTP-01 challenges go through the Ingress
  controller while `legacyIngress: keep` is set, and through the Gateway
  afterwards, which needs cert-manager started with
  `config.enableGatewayAPI: true`.
- **Restricted deploy accounts.** The GatewayClass is cluster-scoped: have an
  admin create it and set `global.entry.gateway.createClass: false`.
- **Hostnames sharing one certificate** (`ingress.additionalHosts`) and
  components with `ingress.tls.enabled: false` are not supported by the Gateway
  entry; the chart says so when it renders. Stay on Path A, or use
  `global.entry.mode: external-nginx` when TLS ends in front of the cluster.
