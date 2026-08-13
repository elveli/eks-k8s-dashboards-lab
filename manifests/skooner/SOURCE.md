# Vendored from skooner-k8s/skooner

No maintained Helm chart exists for Skooner. The `skooner-k8s/skooner` GitHub
org itself publishes only raw manifests, and its last commit was
**2024-06-30 — over two years before this file was written (2026-08-12)**.
Third-party charts exist on ArtifactHub (`vhdirk/skooner`,
`kube-the-home/skooner-helm`) but are unofficial, so per the project's ground
rules ("check first whether a maintained Helm chart exists; if not, vendor the
manifest") this was vendored instead of pulled from an unaudited third party.

Source files, pinned at commit `fdbfc1bc200b12dbad576e67262a73ef7b69de87`
(the tip of `master` as of 2026-08-12):

- https://github.com/skooner-k8s/skooner/blob/fdbfc1bc200b12dbad576e67262a73ef7b69de87/kubernetes-skooner.yaml
- https://github.com/skooner-k8s/skooner/blob/fdbfc1bc200b12dbad576e67262a73ef7b69de87/kubernetes-skooner-serviceaccount.yaml

Merged into `kubernetes-skooner.yaml` in this directory, with the following
deliberate changes from upstream:

1. **`serviceAccountName: skooner-sa` added to the Deployment's pod spec.**
   Upstream's own two files don't wire together: the ClusterRoleBinding grants
   `cluster-admin` to a ServiceAccount named `skooner-sa`, but the Deployment
   never references it, so it runs as the namespace's `default` SA with no
   elevated permissions and the dashboard can't list anything. This looks like
   a bitrotted instruction set from before the project went quiet.
2. **Namespace fixed to `skooner`** (was unset in the Deployment/Service,
   implicitly `kube-system`; was hardcoded to `default` in the
   ClusterRoleBinding's subject). Given its own namespace, consistent with
   Headlamp and Radar in this lab.
3. **`rbac.authorization.k8s.io/v1beta1` → `v1`** on the ClusterRoleBinding.
   `v1beta1` was removed in Kubernetes 1.22; this lab runs 1.36.
4. **Image pinned by digest**
   (`ghcr.io/skooner-k8s/skooner@sha256:60c1562e...`), not the floating
   `:stable` tag upstream uses. No version-tagged releases exist upstream to
   pin to instead. Get this digest from `docker pull` + `docker inspect
   --format '{{index .RepoDigests 0}}'` (or `docker push`'s own output) -
   **not** from the `config.digest` field inside `docker manifest inspect`'s
   JSON, which is the digest of the image's config blob, not the manifest
   itself, and is not a valid `image@sha256:...` reference.
5. **Resource requests/limits and `app.kubernetes.io/*` labels added** —
   absent upstream.
6. **The `Service` document was removed** from this vendored file and is
   instead a plain `kubernetes_service_v1` resource in
   `modules/dashboards/skooner/main.tf`. It needs to switch type between
   `ClusterIP` and `LoadBalancer` based on `var.enable_ingress`, which a
   static vendored YAML file can't express - the Deployment/ServiceAccount/
   ClusterRoleBinding here don't vary, so they stay vendored as-is.

Applied via the `alekc/kubectl` provider (`kubectl_manifest`, one resource per
YAML document via `data.kubectl_file_documents`) in
`modules/dashboards/skooner`, not `kubectl apply -f <url>` from Terraform.

**Known limitation carried over from upstream:** Skooner's published image is
amd64-only (verified via `docker manifest inspect -v`) - this is why the
managed node group in this lab stays on `t3.medium` (x86_64) instead of
Graviton.
