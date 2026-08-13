module "metrics_server" {
  source = "../../modules/metrics-server"
}

module "headlamp" {
  source = "../../modules/dashboards/headlamp"

  target         = var.target
  enable_ingress = var.enable_ingress
}

module "skooner" {
  source = "../../modules/dashboards/skooner"

  target         = var.target
  enable_ingress = var.enable_ingress
}

module "radar" {
  source = "../../modules/dashboards/radar"

  target         = var.target
  enable_ingress = var.enable_ingress
}

module "sample_apps" {
  source = "../../modules/sample-apps"

  target                 = var.target
  storage_class_name     = var.storage_class_name
  enable_chaos_workloads = var.enable_chaos_workloads
}
