# Talos + ArgoCD Homelab GitOps Starter Kit

Go from a fresh set of machines to a fully GitOps-managed Kubernetes homelab — without spending a weekend stitching together half-baked blog posts.

This kit gives you a clean, opinionated, **copy-paste-ready** repository structure plus a step-by-step guide. It's the layout I wish I'd had when I started: minimal, boring, and built to scale from one app to fifty.

## What's inside

```
.
├── docs/SETUP.md               # The full walkthrough: bare metal → running apps
├── talos/                      # Example Talos machine configs (control plane + worker)
├── bootstrap/argo-apps/        # Applied once; hands the cluster over to Git
└── kubernetes/
    ├── infrastructure/         # cluster plumbing
    │   ├── application-set.yaml    # generates an Application per leaf folder
    │   ├── cilium/                 # CNI tuned for Talos + LoadBalancer IPs (LB-IPAM)
    │   ├── cert-manager/           # TLS certs (self-signed + Let's Encrypt / Cloudflare DNS-01)
    │   ├── envoy-gateway/          # Gateway API ingress (GatewayClass + Gateway)
    │   └── external-dns/           # auto-manages Cloudflare DNS records
    └── applications/           # your workloads
        ├── application-set.yaml
        └── example-app/            # a working app, exposed via an HTTPRoute
```

Infrastructure and workloads are separate categories. Each is driven by an
**ApplicationSet** that auto-creates an Application per subfolder — so adding an app is
just adding a folder, no per-app wiring. See [`kubernetes/README.md`](kubernetes/README.md).

## Who it's for

- You want a **self-hosted Kubernetes homelab** and have heard "just use GitOps" a hundred times.
- You run (or want to run) **Talos Linux** — immutable, API-driven, no SSH, no drift.
- You want **ArgoCD** to be the single source of truth, so `git push` is your only deploy step.

## The stack

- **Talos**: no SSH, no package manager, no config drift. The whole OS is declarative.
- **Cilium**: eBPF networking that also *replaces kube-proxy*, pre-tuned for Talos. Hands
  out LoadBalancer IPs on your LAN (LB-IPAM + L2), so Services are reachable with no MetalLB.
- **Envoy Gateway**: a modern **Gateway API** ingress. Expose an app by attaching an HTTPRoute.
- **cert-manager + external-dns + Cloudflare**: bring a domain, drop in one API token, and
  get auto-managed DNS records plus trusted wildcard certs (Let's Encrypt via DNS-01).
- **ArgoCD + ApplicationSets**: reconciles the cluster to match Git. Add an app = add a folder.
- **Kustomize**: no templating language to learn. Plain YAML, and Helm charts when you need them.

This is the same pattern that runs real homelabs serving DNS, media, monitoring, and dashboards 24/7.

## Quick start

1. Read [`docs/SETUP.md`](docs/SETUP.md) top to bottom once before touching anything.
2. Fill in the placeholders in `talos/` with your machine IPs.
3. Bootstrap Talos, install Cilium + ArgoCD, then `kubectl apply -k bootstrap/argo-apps`.
4. Drop your own apps into `kubernetes/applications/`, commit, push. Done.

## Validate before you push

No cluster required. `scripts/validate.sh` renders every kustomization (pulling the real
Helm charts, so your values are checked against each chart) and — if [`kubeconform`](https://github.com/yannh/kubeconform)
is installed — schema-validates the output against Kubernetes **and** the CRDs in use
(cert-manager, Gateway API, Argo, Cilium):

```sh
brew install kubeconform   # optional, enables the schema checks
./scripts/validate.sh
```

The same check runs in CI on every push/PR ([`.github/workflows/validate.yaml`](.github/workflows/validate.yaml)),
so a broken field or bad Helm value fails the build before it ever reaches ArgoCD.

> A full *live* test needs a **Talos** cluster (the Cilium/KubePrism/LB bits are
> Talos-specific) — `kind` wouldn't be representative. Spin up a throwaway node/VM and walk
> `docs/SETUP.md` for end-to-end verification.

## What this kit is *not*

- It's not a Helm chart you blindly install. It's a **structure and a method** you own.
- It's not vendor-locked. Swap ArgoCD for Flux, Kustomize for Helm — the layout holds.
- It's not magic. You'll understand every file, because there aren't many.

## License

The code/configs in this kit are MIT licensed — use them in your own homelab freely. See [`LICENSE`](LICENSE).

---

Built by a working SRE. If this saved you a weekend, that's the point.
