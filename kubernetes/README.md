# kubernetes/

Everything ArgoCD manages, split into two categories so cluster plumbing stays
separate from the things you actually run:

```
kubernetes/
├── infrastructure/        # cluster plumbing: CNI, ingress, certs, storage...
│   ├── project.yaml           # AppProject for this category
│   ├── application-set.yaml   # generates one Application per leaf folder below
│   ├── kustomization.yaml     # = project.yaml + application-set.yaml
│   ├── cilium/                # CNI + LB-IPAM (Helm-via-Kustomize)
│   ├── cert-manager/          # TLS issuers, Cloudflare DNS-01 (Helm-via-Kustomize)
│   ├── envoy-gateway/         # Gateway API ingress (Helm-via-Kustomize)
│   └── external-dns/          # Cloudflare DNS records (Helm-via-Kustomize)
└── applications/          # your workloads (same shape)
    ├── project.yaml
    ├── application-set.yaml
    ├── kustomization.yaml
    └── example-app/           # a leaf app (plain Kustomize) + HTTPRoute
        └── ...
```

## How it flows (bootstrap → Git takes over)

1. At bootstrap you apply **`bootstrap/argo-apps`** once. It creates a `meta-apps`
   project and two root Applications: `infrastructure` and `applications`.
2. Each root Application syncs its category folder here — which contains a
   `project.yaml` + an **`ApplicationSet`**.
3. Each ApplicationSet uses a **git directory generator** (`<category>/*`) to create
   one Application per leaf folder, automatically.

```
bootstrap/argo-apps  ──►  kubernetes/infrastructure  ──►  cilium (auto)
(applied once)            kubernetes/applications     ──►  example-app (auto)
```

## Adding things — no Application file needed

That's the whole point of the ApplicationSets:

- **New workload:** create a folder under `applications/` with a `kustomization.yaml`.
  Push. It's deployed.
- **New infra component:** create a folder under `infrastructure/`. Use plain Kustomize,
  or inflate a Helm chart with a `helmCharts:` block (see `infrastructure/cilium/`).

The category `kustomization.yaml` deliberately lists **only** `project.yaml` and
`application-set.yaml` — never the leaf folders. The ApplicationSet owns those.

## Notes

- Leaf apps that use `helmCharts:` require ArgoCD's `kustomize.buildOptions: --enable-helm`
  (set during bootstrap — see `docs/SETUP.md`).
- `selfHeal: false` keeps ArgoCD from fighting manual debugging; flip it to `true` per
  category once you trust a component. `prune: true` removes resources you delete from Git.
