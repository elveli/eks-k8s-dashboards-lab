#!/usr/bin/env python3
"""Generate docs/images/architecture.svg.

Style follows modelplane-local-demo: GitHub Primer palette, every word bold,
dark secondary text, and inline fill/stroke attributes only (no <style> block,
so colors render in any SVG viewer).

    python3 docs/gen-architecture.py              # writes docs/images/architecture.svg
    python3 docs/gen-architecture.py out.svg      # writes elsewhere
"""
import sys
from pathlib import Path
from xml.sax.saxutils import escape

INK, DIM, WHITE, CANVAS = "#1f2328", "#57606a", "#ffffff", "#f6f8fa"
SUBTEXT = "#32383f"  # secondary text: darker than DIM (strokes) for readability
AWS, AWS_BG = "#bc4c00", "#fff1e5"
LOCAL, LOCAL_BG = "#1f6feb", "#eef4ff"
SHARED, SHARED_BG = "#1a7f37", "#eefbf0"
BROKEN, BROKEN_BG = "#cf222e", "#ffebe9"
UI = "#8250df"
REQ = "#d9480f"

out = []
w = out.append


def t(x, y, s, size=None, weight=None, fill=None, anchor=None):
    a = f'<text x="{x}" y="{y}"'
    if anchor:
        a += f' text-anchor="{anchor}"'
    if size:
        a += f' font-size="{size}"'
    a += ' font-weight="700"'
    if fill == DIM:
        fill = SUBTEXT
    if fill:
        a += f' fill="{fill}"'
    w(f"  {a}>{escape(s)}</text>")


def container(x, y, wd, ht, title, sub=(), fill=CANVAS, stroke=DIM, rx=10):
    w(f'  <rect x="{x}" y="{y}" width="{wd}" height="{ht}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="1.5"/>')
    t(x + 16, y + 26, title, size=16, weight=700)
    for i, s in enumerate(sub):
        t(x + 16, y + 44 + i * 16, s, size=12, fill=DIM)


def node(x, y, wd, ht, title, details=(), stroke=DIM, sw=1.2, fill=WHITE):
    w(f'  <rect x="{x}" y="{y}" width="{wd}" height="{ht}" rx="6" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')
    n = 1 + len(details)
    cx = x + wd / 2
    first = y + ht / 2 - (n - 1) * 9 + 5
    t(cx, first, title, size=14, weight=600, anchor="middle")
    for i, d in enumerate(details):
        t(cx, first + 18 * (i + 1), d, size=12, fill=DIM, anchor="middle")


def edge(d, color, marker, dash=False, width=1.6):
    extra = ' stroke-dasharray="6 4"' if dash else ""
    w(f'  <path d="{d}" fill="none" stroke="{color}" stroke-width="{width}"{extra} marker-end="url(#{marker})"/>')


desc = ("envs/aws provisions a VPC and EKS 1.36 cluster with a managed node group, EBS CSI driver "
        "and metrics-server addon; envs/local uses Docker Desktop's built-in cluster with metrics-server "
        "via Helm. Both provide a cluster to the same namespaced workloads: the demo, demo-broken and "
        "demo-batch sample apps and the Headlamp, Skooner and Radar dashboards, which you reach via "
        "kubectl port-forward.")

w('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1300 1060" width="1300" height="1060" role="img" '
  f'aria-label="{escape(desc)}" font-family="-apple-system, BlinkMacSystemFont, \'Segoe UI\', Helvetica, Arial, sans-serif" '
  f'font-size="13" font-weight="700" fill="{INK}">')
w("  <defs>")
for mid, col in (("a-aws", AWS), ("a-local", LOCAL), ("a-dim", DIM), ("a-req", REQ)):
    w(f'    <marker id="{mid}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" '
      f'orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{col}"/></marker>')
w("  </defs>")
w("")
w(f'  <rect x="0" y="0" width="1300" height="1060" fill="{WHITE}"/>')
t(20, 38, "eks-k8s-dashboards-lab", size=22, weight=700)
t(20, 62, "Three Kubernetes dashboards side by side on one cluster.", size=13, fill=DIM)
t(20, 80, "Pick a target; everything in the green box is identical on both.", size=13, fill=DIM)

# target selector, top right
w(f'  <rect x="860" y="18" width="420" height="64" rx="6" fill="{CANVAS}" stroke="{DIM}" stroke-dasharray="4 3"/>')
w(f'  <text x="1070" y="44" text-anchor="middle" font-size="17" font-weight="700">target = '
  f'<tspan fill="{AWS}">aws</tspan> | <tspan fill="{LOCAL}">local</tspan></text>')
t(1070, 66, "directory choice: envs/aws or envs/local", size=12, fill=DIM, anchor="middle")

# --- envs/aws ---
w("")
w("  <!-- envs/aws only -->")
container(20, 110, 850, 290, "envs/aws only", ("Terraform, paid AWS resources",), fill=AWS_BG, stroke=AWS)
node(40, 170, 250, 80, "VPC", ("terraform-aws-modules/vpc", "single NAT gateway"))
node(320, 170, 250, 80, "EKS 1.36", ("terraform-aws-modules/eks", "access entries, not aws-auth"), stroke=AWS, sw=1.5)
node(600, 170, 250, 80, "Managed node group", ("t3.medium SPOT, x86_64", "desired=2 min=1 max=4"))
node(200, 305, 240, 70, "EBS CSI driver + IRSA", ("gp3 default StorageClass",))
node(470, 305, 240, 70, "metrics-server", ("EKS-managed addon",))
edge("M290,210 H318", DIM, "a-dim")
edge("M570,210 H598", DIM, "a-dim")
edge("M445,250 V278 H320 V303", DIM, "a-dim")
edge("M445,278 H590 V303", DIM, "a-dim")

# --- envs/local ---
w("")
w("  <!-- envs/local only -->")
container(900, 110, 380, 290, "envs/local only", ("Terraform, free, on your laptop",), fill=LOCAL_BG, stroke=LOCAL)
node(930, 170, 320, 80, "Docker Desktop", ("docker-desktop context", "hostpath default StorageClass"), stroke=LOCAL, sw=1.5)
node(930, 305, 320, 70, "metrics-server", ("Helm, --kubelet-insecure-tls",))

# --- provides cluster ---
w("")
edge("M445,400 V462", AWS, "a-aws", dash=True, width=2)
t(455, 436, "provides cluster", size=12, weight=600, fill=AWS)
edge("M1090,400 V462", LOCAL, "a-local", dash=True, width=2)
t(1100, 436, "provides cluster", size=12, weight=600, fill=LOCAL)

# --- shared ---
w("")
w("  <!-- identical on both targets -->")
container(20, 464, 1260, 446, "Identical on both targets", ("modules/ applied to whichever cluster the target provides",),
          fill=SHARED_BG, stroke=SHARED)

w("  <!-- ns: demo -->")
container(45, 520, 460, 250, "ns: demo", ("sample app the dashboards inspect",), fill=WHITE, stroke=SHARED, rx=8)
node(70, 590, 170, 56, "load-generator")
node(310, 590, 170, 56, "podinfo frontend", ("+ HPA",))
node(70, 696, 170, 56, "redis StatefulSet", ("+ PVC",))
node(310, 696, 170, 56, "podinfo backend")
edge("M240,618 H308", DIM, "a-dim")
t(274, 610, "traffic", size=11, fill=DIM, anchor="middle")
edge("M395,646 V694", DIM, "a-dim")
t(405, 674, "--backend-url", size=11, fill=DIM)

w("  <!-- ns: demo-broken -->")
container(530, 520, 360, 250, "ns: demo-broken", ("var.enable_chaos_workloads",), fill=BROKEN_BG, stroke=BROKEN, rx=8)
for i, s in enumerate(("CrashLoopBackOff pod", "ImagePullBackOff pod", "unschedulable pod", "no-limits, :latest pod")):
    node(555, 580 + i * 46, 310, 36, s, stroke=BROKEN)

w("  <!-- ns: demo-batch -->")
container(915, 520, 340, 250, "ns: demo-batch", ("scheduled and one-off work",), fill=WHITE, stroke=SHARED, rx=8)
node(945, 580, 280, 40, "CronJob (2m)")
node(945, 634, 280, 40, "one-shot Job")

w("  <!-- dashboards -->")
for x, name, ns, how in ((70, "Headlamp", "ns: headlamp", "helm, cluster-admin"),
                         (480, "Skooner", "ns: skooner", "vendored manifest, cluster-admin"),
                         (890, "Radar", "ns: radar", "helm, cluster-admin, auth=none")):
    node(x, 795, 340, 80, name, (ns, how), stroke=UI, sw=1.8)

# --- you ---
w("")
w("  <!-- you -->")
w(f'  <ellipse cx="650" cy="990" rx="130" ry="42" fill="{WHITE}" stroke="{REQ}" stroke-width="1.8"/>')
t(650, 985, "you", size=16, weight=700, anchor="middle")
t(650, 1006, "kubectl port-forward", size=12, fill=DIM, anchor="middle")
edge("M650,948 V877", REQ, "a-req", width=1.8)
edge("M520,990 H240 V877", REQ, "a-req", width=1.8)
edge("M780,990 H1060 V877", REQ, "a-req", width=1.8)

w("</svg>")
target = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent / "images" / "architecture.svg"
target.write_text("\n".join(out) + "\n")
print(f"wrote {target}")
