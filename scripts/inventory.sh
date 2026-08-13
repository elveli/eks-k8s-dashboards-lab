#!/usr/bin/env bash
# `make inventory` - lists this lab's AWS resources (by name/tag, not
# everything in the account) so you can eyeball what's actually running and
# billable. Same checks the README's Cost section documents for verifying
# `make destroy ENV=aws` left nothing behind.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./lib.sh
source "$SCRIPT_DIR/lib.sh"

require_cmd aws

REGION="${AWS_REGION:-us-west-2}"
CLUSTER_NAME="${CLUSTER_NAME:-dashlab}"
TAG_FILTER="Name=tag:Project,Values=eks-k8s-dashboards-lab"

info "Region: ${REGION} | cluster name: ${CLUSTER_NAME} | filtering by tag Project=eks-k8s-dashboards-lab"

echo
info "EKS cluster:"
if aws eks describe-cluster --name "$CLUSTER_NAME" --region "$REGION" \
    --query 'cluster.{name:name,status:status,version:version}' --output table 2>/dev/null; then
  :
else
  echo "  none (not found - torn down, or never created)"
fi

echo
info "NAT gateways (available/pending):"
aws ec2 describe-nat-gateways --region "$REGION" \
  --filter "Name=state,Values=available,pending" "$TAG_FILTER" \
  --query 'NatGateways[].{ID:NatGatewayId,State:State,VpcId:VpcId}' --output table

echo
info "Elastic IPs:"
aws ec2 describe-addresses --region "$REGION" --filters "$TAG_FILTER" \
  --query 'Addresses[].{IP:PublicIp,AllocationId:AllocationId,AssociationId:AssociationId}' --output table

echo
info "EBS volumes (this lab's PVCs, by kubernetes.io/cluster/${CLUSTER_NAME} tag):"
aws ec2 describe-volumes --region "$REGION" \
  --filters "Name=tag-key,Values=kubernetes.io/cluster/${CLUSTER_NAME}" "Name=status,Values=available,in-use" \
  --query 'Volumes[].{ID:VolumeId,Size:Size,Type:VolumeType,State:State}' --output table

echo
info "Load balancers:"
aws elbv2 describe-load-balancers --region "$REGION" \
  --query "LoadBalancers[?contains(LoadBalancerName, '${CLUSTER_NAME}') || contains(LoadBalancerName, 'k8s')].{Name:LoadBalancerName,Type:Type,State:State.Code}" \
  --output table

echo
info "VPCs:"
aws ec2 describe-vpcs --region "$REGION" --filters "$TAG_FILTER" \
  --query 'Vpcs[].{ID:VpcId,CIDR:CidrBlock,State:State}' --output table

echo
info "If everything above is empty, nothing from this lab is billable in ${REGION}."
info "(A KMS key for the EKS cluster's envelope encryption goes into ~30-day pending-deletion, not immediate deletion - that's expected and has no ongoing charge beyond the key itself, which AWS does not bill for while pending deletion.)"
