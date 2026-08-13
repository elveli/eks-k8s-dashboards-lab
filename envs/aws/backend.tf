# State is local by default (state file is gitignored, see repo .gitignore).
# For shared/team use, switch to a remote backend, e.g.:
#
# terraform {
#   backend "s3" {
#     bucket         = "your-tfstate-bucket"
#     key            = "eks-k8s-dashboards-lab/aws/terraform.tfstate"
#     region         = "us-west-2"
#     dynamodb_table = "your-tflock-table"
#     encrypt        = true
#   }
# }
