#!/usr/bin/env bash
# Ensure kubectl is pointing at the correct k3d cluster context.
# Source this file from any script that calls kubectl or helm.

: "${CLUSTER_NAME:?CLUSTER_NAME must be set in .env}"

EXPECTED_CONTEXT="k3d-${CLUSTER_NAME}"

current=$(kubectl config current-context 2>/dev/null || echo "")

if [[ "${current}" != "${EXPECTED_CONTEXT}" ]]; then
  kubectl config use-context "${EXPECTED_CONTEXT}" >/dev/null
fi
