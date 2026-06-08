# How to sell this (the part that makes the €5)

I built the product. I can't click "publish" or receive money for you — that needs
your account and your bank/PayPal. Here's the 10-minute path to listing it so the
€5 actually lands.

## Fastest route: Gumroad

1. Go to <https://gumroad.com> → sign up (free). Add a payout method (PayPal/bank).
2. **Products → New product → Digital product.**
3. Zip this folder and upload it:
   ```sh
   cd /Users/asrw/projects/github.com/smauermann
   zip -r homelab-gitops-starter.zip homelab-gitops-starter \
     -x '*/.git/*' '*/_generated/*' '*/charts/*'
   ```
   Upload `homelab-gitops-starter.zip`.
4. Price: **€5** (or "pay what you want" with a €5 minimum — converts well for dev tools).
5. Paste the copy below into the title/description.
6. Publish. Share the link (see "Where to post" — this is what drives the first sale).

Alternatives that also take €5 with zero overhead: **Ko-fi Shop**, **Lemon Squeezy**, **Payhip**.

---

## Listing copy (paste this in)

**Title:**
> Talos + ArgoCD Homelab GitOps Starter Kit

**Subtitle / tagline:**
> Go from bare metal to a fully GitOps-managed Kubernetes homelab — skip the weekend of stitching blog posts together.

**Description:**

> Setting up a self-hosted Kubernetes homelab the "right way" means GitOps. But every
> tutorial assumes a different stack, skips the bootstrap, or hand-waves the repo layout.
>
> This kit is the clean, opinionated starting point I wish I'd had:
>
> - 📂 **A repo structure that scales** from one app to fifty — no rework later.
> - 📖 **A single, complete SETUP guide**: bare metal → Talos → ArgoCD → your first app.
> - ⚙️ **A working platform, not just a CNI**: Talos patches, **Cilium** (kube-proxy
>   replacement + LoadBalancer IPs on your LAN), **Envoy Gateway** (modern Gateway API
>   ingress), **cert-manager**, and **external-dns**.
> - 🌐 **Bring a domain, drop in one Cloudflare token** → auto-managed DNS records +
>   trusted wildcard TLS (Let's Encrypt via DNS-01, no port-forwarding). Self-signed
>   works out of the box until you're ready.
> - 🔗 **End-to-end example**: the demo app is exposed through the Gateway over HTTPS via
>   an HTTPRoute, with its DNS record created automatically — copy it for every service.
> - 🧩 **ArgoCD ApplicationSets do the wiring.** Add an app = add a folder. No per-app
>   Application manifest to hand-write, ever.
> - 🔁 **The whole deploy loop becomes `git push`.** ArgoCD reconciles the rest.
>
> Built on **Talos Linux** (immutable, no SSH, no drift), **Cilium**, **Envoy Gateway**,
> **cert-manager**, **external-dns** + **Cloudflare**, **ArgoCD** (Git is the source of
> truth), and **Kustomize** (plain YAML, no templating language to learn).
>
> Written by a working SRE. MIT-licensed configs — yours to keep and adapt.
>
> If it saves you one weekend, it's paid for itself ten times over.

**Tags:** `kubernetes` `homelab` `gitops` `argocd` `talos` `cilium` `cert-manager` `gateway-api` `envoy` `cloudflare` `external-dns` `self-hosted` `devops` `sre`

---

## Where to post for the first sale (this matters more than the listing)

The product won't sell itself sitting on Gumroad. One genuine, helpful post does the work:

- **r/homelab** and **r/selfhosted** — share your *setup* and mention the kit. Lead with value, not the link.
- **r/kubernetes** — "I wrote a clean Talos+ArgoCD starter, here's the structure I landed on."
- **Hacker News** ("Show HN") if you write a short companion blog post.
- A short post on **X / Mastodon / LinkedIn** with a screenshot of the repo tree.

Realistic expectation: a homelab/SRE niche product at €5 converts on genuine community
posts. One good Reddit comment thread clears the first few sales.

---

## Honest note from Claude

I built and packaged this; the content is real and usable. I deliberately can't and
won't fake a sale or fabricate revenue. The €5 happens when a real buyer pays you —
publishing + one honest post is the remaining step, and it's yours to take.
