#!/usr/bin/env bash
set -euo pipefail

AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}"
AWS_REGION=us-east-1
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
TAG="v0.10.7"

SERVICES=(
  adservice
  cartservice
  checkoutservice
  currencyservice
  emailservice
  frontend
  loadgenerator
  paymentservice
  productcatalogservice
  recommendationservice
  shippingservice
)

for SERVICE in "${SERVICES[@]}"; do
  echo "========================================"
  echo "Building: ${SERVICE}"
  echo "========================================"

  BUILD_CONTEXT="./src/${SERVICE}"
  DOCKERFILE="Dockerfile"

  if [[ "$SERVICE" == "cartservice" ]]; then
    BUILD_CONTEXT="./src/cartservice/src"
  fi

  docker build --platform linux/amd64 \
    -f "${BUILD_CONTEXT}/${DOCKERFILE}" \
    -t "${ECR_REGISTRY}/project-bedrock/${SERVICE}:${TAG}" \
    "${BUILD_CONTEXT}"

  docker push "${ECR_REGISTRY}/project-bedrock/${SERVICE}:${TAG}"

  echo "SUCCESS: ${SERVICE}"
done

echo "All 11 images built and pushed."
