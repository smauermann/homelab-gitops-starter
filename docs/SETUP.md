# Setup: from bare metal to GitOps

This is the whole journey. Read it once before you start. Each step builds on the last.

> **Mental model:** Talos makes your *machines* declarative. ArgoCD makes your *cluster* declarative. Git is the source of truth for both. You should never `kubectl apply` by hand after bootstrap.

---

## 0. Prerequisites

Install these on your workstation:

- [`talosctl`](https://www.talos.dev/latest/talos-guides/install/talosctl/) — talks to Talos nodes
- [`kubectl`](https://kubernetes.io/docs/tasks/tools/) — talks to Kubernetes (its built-in `kustomize` is enough)
- [`helm`](https://helm.sh/docs/intro/install/) — **only for the Cilium bootstrap in Step 5.** `kubectl kustomize --enable-helm` shells out to it to render the chart before ArgoCD exists. Afterwards ArgoCD renders Helm in-cluster, so you never need `helm` locally again.
- A Git host (GitHub/GitLab) — this repo will live there
- *(For real DNS + TLS)* a **domain on Cloudflare** — see [Going live with Cloudflare](#going-live-domain--cloudflare). Optional for a LAN-only / self-signed setup.

You need **at least one machine** (bare metal, VM, or mini PC). Three nodes gives you a real control plane, but one works for learning.

---

## 1. Boot Talos

1. Download the Talos ISO (or use the factory image with your system extensions) from the [Talos releases](https://github.com/siderolabs/talos/releases).
2. Boot each machine from it. Talos starts in **maintenance mode** with a static or DHCP IP — note each IP.

Talos has no SSH and no console login. Everything is the `talosctl` API. This is a feature.

---

## 2. Generate and apply machine config

Generate a cluster secret bundle and configs:

```sh
talosctl gen config homelab https://<CONTROL_PLANE_IP>:6443 \
  --output-dir ./talos/_generated
```

This produces `controlplane.yaml`, `worker.yaml`, and `talosconfig`. Use the examples in [`../talos/`](../talos/) as a reference for the patches you'll commonly want (disk selector, install image, network).

Apply config to each node:

```sh
# control plane node(s)
talosctl apply-config --insecure \
  --nodes <CONTROL_PLANE_IP> \
  --file ./talos/_generated/controlplane.yaml

# worker node(s)
talosctl apply-config --insecure \
  --nodes <WORKER_IP> \
  --file ./talos/_generated/worker.yaml
```

> ⚠️ **Never commit `talosconfig` or the generated secrets to Git in plaintext.** Use [SOPS](https://github.com/getsops/sops) or store them out of band. The `_generated/` folder is gitignored in this kit.

---

## 3. Bootstrap the cluster

Point `talosctl` at your config and bootstrap etcd **once**, against a single control plane node:

```sh
export TALOSCONFIG=./talos/_generated/talosconfig
talosctl config endpoint <CONTROL_PLANE_IP>
talosctl config node <CONTROL_PLANE_IP>

talosctl bootstrap
```

Fetch your kubeconfig:

```sh
talosctl kubeconfig ./kubeconfig
export KUBECONFIG=$PWD/kubeconfig
kubectl get nodes -o wide
```

Your nodes will show **`NotReady`** at this point — that's expected. There's no CNI
yet, so the kubelet can't report network readiness. Cilium (Step 5) fixes that.

---

## 4. Set your repo URL and domain

Two placeholders run through the manifests: your Git repo and your domain. Set both, then
push. (Don't own a domain yet? See [Going live with Cloudflare](#going-live-domain--cloudflare)
first, or use any valid name like `example.com` for now — TLS defaults to self-signed, so
nothing breaks while you kick the tyres.)

```sh
# macOS (Linux: use `sed -i 's#...#...#g'` — no '' after -i)
grep -rl '<YOUR_GH_USER>/<YOUR_REPO>' . \
  | xargs sed -i '' 's#<YOUR_GH_USER>/<YOUR_REPO>#YOURNAME/YOURREPO#g'
grep -rl '<YOUR_DOMAIN>' . \
  | xargs sed -i '' 's#<YOUR_DOMAIN>#example.com#g'      # <-- your domain

git add -A && git commit -m "chore: set repo url and domain" && git push
```

---

## 5. Install Cilium (the CNI)

Nothing networks until a CNI is running — including ArgoCD — so Cilium goes in **first**.
The Talos config already disabled the built-in CNI and kube-proxy, so Cilium takes over
both. We render the *same* Kustomize+Helm folder ArgoCD will later manage, and apply it
by hand this once (server-side, so ArgoCD adopts it cleanly afterwards):

```sh
kubectl kustomize --enable-helm kubernetes/infrastructure/cilium \
  | kubectl apply --server-side -f -
```

> `kubernetes/infrastructure/cilium/values.yaml` holds the **Talos-specific** settings
> (kube-proxy replacement via KubePrism, the locked-down capability set, cgroup
> handling). Don't hand-edit those unless you know why — they're requirements, not
> preferences. Because ArgoCD renders the identical folder, there's no drift.

Confirm nodes go `Ready`:

```sh
kubectl -n kube-system rollout status ds/cilium
kubectl get nodes -o wide      # should now be Ready
```

---

## 6. Install ArgoCD (with Helm-via-Kustomize enabled)

```sh
kubectl create namespace argocd
kubectl apply -n argocd \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

Our leaf apps (like Cilium) inflate Helm charts *through* Kustomize, so ArgoCD's
repo-server needs `--enable-helm`. Turn it on and restart the repo-server:

```sh
kubectl -n argocd patch configmap argocd-cm --type merge \
  -p '{"data":{"kustomize.buildOptions":"--enable-helm"}}'
kubectl -n argocd rollout restart deploy/argocd-repo-server
kubectl -n argocd rollout status deploy/argocd-server
```

Get the admin password and log in:

```sh
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n argocd port-forward svc/argocd-server 8080:443
# visit https://localhost:8080  (user: admin)
```

---

## 7. Hand the cluster over to Git (the keystone)

Apply the bootstrap meta-layer **once**. It installs a small `meta-apps` project plus two
root Applications (`infrastructure`, `applications`). Each points at a category folder
that holds an **ApplicationSet** — and those generate one Application per leaf folder.

```sh
kubectl apply -k bootstrap/argo-apps
```

That's the last manual apply. From now on, adding or changing an app is `git push`.

**What happens next, automatically:**
- The `infrastructure` ApplicationSet creates an Application per leaf folder:
  - **cilium** — ArgoCD renders the same manifests you applied in Step 5 and *adopts*
    the running release (no reinstall), and also brings up LB-IPAM.
  - **envoy-gateway** — installs the Gateway API CRDs + controller, a `GatewayClass`,
    and a `Gateway`. Its LoadBalancer Service gets an IP from your Cilium pool.
  - **cert-manager** — installs cert-manager and the ClusterIssuers.
  - **external-dns** — once you've added a Cloudflare token (next section), creates DNS
    records for your Gateway/HTTPRoutes. Until then it just retries, harmlessly.
- The `applications` ApplicationSet deploys **example-app** and its `HTTPRoute`, wiring it
  to the Gateway with a self-signed TLS cert.

> **First-sync ordering is eventual, and that's fine.** The `Gateway`/`HTTPRoute` resources
> depend on the Gateway API CRDs that envoy-gateway installs. Because these are independent
> Applications, some may go `Degraded`/`Progressing` for a minute and ArgoCD retries until
> everything converges. No action needed.

At this point you have a working cluster with self-signed TLS, reachable on your LAN at the
Gateway's IP (`kubectl -n envoy-gateway-system get svc`). To get **real hostnames and
trusted certs**, hook up a domain via Cloudflare next.

See [`../kubernetes/README.md`](../kubernetes/README.md) for how the pieces fit.

---

## Going live: domain + Cloudflare

This makes your apps reachable at real names (`app.yourdomain.com`) with browser-trusted
certs — and lets external-dns manage the DNS records for you. cert-manager and external-dns
both talk to Cloudflare with one scoped API token.

### 1. Get a domain onto Cloudflare

1. Register a domain (Cloudflare Registrar, Namecheap, Porkbun — anywhere).
2. Add it to Cloudflare: **Add a site**, pick the Free plan.
3. Cloudflare gives you two **nameservers** — set these at your registrar. DNS is "active"
   once Cloudflare detects them (minutes to a few hours).

### 2. Create a scoped API token

In Cloudflare → **My Profile → API Tokens → Create Token → Edit zone DNS**:

- **Permissions:** `Zone · DNS · Edit` **and** `Zone · Zone · Read`
- **Zone Resources:** Include → your zone

Copy the token (shown once).

### 3. Put the token in the cluster

Both components read a Secret named `cloudflare-api-token` (key `token`) in their own
namespace. The namespaces are created by ArgoCD in Step 7, so do this afterwards:

```sh
CF_TOKEN=<paste-your-token>
for ns in cert-manager external-dns; do
  kubectl -n "$ns" create secret generic cloudflare-api-token \
    --from-literal=token="$CF_TOKEN"
done
```

> This token is a credential — created out of band, **never committed**. When you're ready
> to manage secrets in Git, swap to the [External Secrets Operator](https://external-secrets.io/)
> (see *Where to go next*).

### 4. Switch on trusted certs

Edit `kubernetes/infrastructure/envoy-gateway/certificate.yaml`, change `issuerRef.name`
from `selfsigned` to `letsencrypt-staging`, push, and confirm the cert is issued:

```sh
kubectl -n envoy-gateway-system get certificate wildcard -w   # READY=True
```

Once staging works, switch it to `letsencrypt-prod` and push. cert-manager proves ownership
via a Cloudflare DNS-01 TXT record (no inbound connectivity needed), so the wildcard
`*.yourdomain.com` cert just works.

Meanwhile **external-dns** sees the example-app HTTPRoute and creates `app.yourdomain.com`
in Cloudflare, pointing at the Gateway's IP. Open `https://app.yourdomain.com` — done.

---

## 8. Add your own app — just add a folder

This is the ApplicationSet payoff: **no Application file to write.** Drop a folder, push.

```sh
cp -r kubernetes/applications/example-app kubernetes/applications/my-app
# edit the manifests in my-app/, then:
git add kubernetes/applications/my-app
git commit -m "feat: add my-app"
git push
```

The `applications` ApplicationSet picks up the new folder and creates `my-app` for you.
Infra components work the same way under `kubernetes/infrastructure/` (a Kustomize folder,
optionally with a `helmCharts:` block like Cilium).

---

## Where to go next

You now have networking (Cilium), ingress (Envoy Gateway), DNS + TLS (external-dns +
cert-manager via Cloudflare). Everything else is **just another folder** under
`kubernetes/infrastructure/` (plumbing) or `kubernetes/applications/` (workloads):

- **Secrets in Git**: [External Secrets Operator](https://external-secrets.io/) so the
  Cloudflare token (and others) live in Git via a backing store instead of `kubectl create`.
- **Public access**: a [Cloudflare Tunnel](https://github.com/cloudflare/cloudflared) if you
  want apps reachable from the internet (the Gateway IP is LAN-only by default).
- **Storage**: a CSI driver (e.g. Longhorn, or local-path for single-node) before stateful apps.
- **Monitoring**: kube-prometheus-stack.
