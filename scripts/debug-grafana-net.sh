#!/usr/bin/env bash
set -euo pipefail

# Debug script for Grafana ingress -> pod connectivity
# Usage: ./scripts/debug-grafana-net.sh
# Requirements: kubectl configured, ssh access to mosca-2 (user rfdias@192.168.0.122) with sudo

REMOTE_USER=${REMOTE_USER:-rfdias}
REMOTE_HOST=${REMOTE_HOST:-192.168.0.122}
NAMESPACE=${NAMESPACE:-monitoring}
ARTIFACT_DIR="./artifacts/grafana-net-$(date +%Y%m%dT%H%M%S)"
mkdir -p "$ARTIFACT_DIR"

echo "Artifacts will be saved to $ARTIFACT_DIR"

# discover grafana pod and IP (tries common label; adjust if you use different labels)
GRAFANA_POD=$(kubectl -n "$NAMESPACE" get pods -l app.kubernetes.io/name=grafana -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
GRAFANA_IP=$(kubectl -n "$NAMESPACE" get pods -l app.kubernetes.io/name=grafana -o jsonpath='{.items[0].status.podIP}' 2>/dev/null || true)
if [ -z "$GRAFANA_POD" ] || [ -z "$GRAFANA_IP" ]; then
  echo "Could not auto-detect Grafana pod/IP. Listing pods for manual selection." >&2
  kubectl -n "$NAMESPACE" get pods -o wide | tee "$ARTIFACT_DIR/pods.txt"
  echo "Set GRAFANA_POD and GRAFANA_IP in environment then re-run."
  exit 1
fi

echo "Grafana pod: $GRAFANA_POD  IP: $GRAFANA_IP"

# Save NetworkPolicy YAML
kubectl -n "$NAMESPACE" get networkpolicy grafana -o yaml > "$ARTIFACT_DIR/grafana-networkpolicy.yaml" || echo "no grafana networkpolicy" > "$ARTIFACT_DIR/grafana-networkpolicy.yaml"

# Save Service / Endpoints / EndpointSlices
kubectl -n "$NAMESPACE" describe svc grafana > "$ARTIFACT_DIR/grafana-svc-describe.txt" || true
kubectl -n "$NAMESPACE" get endpoints grafana -o yaml > "$ARTIFACT_DIR/grafana-endpoints.yaml" || true
kubectl -n "$NAMESPACE" get endpointslices -l kubernetes.io/service-name=grafana -o yaml > "$ARTIFACT_DIR/grafana-endpointslices.yaml" || true

# Save ingress info
kubectl -n "$NAMESPACE" get ingress -o wide > "$ARTIFACT_DIR/ingress-list.txt" || true
kubectl -n ingress-nginx get svc -o wide > "$ARTIFACT_DIR/ingress-nginx-svcs.txt" || true

# Save current kube-proxy/Weave pods list
kubectl -n kube-system get pods -l k8s-app=kube-proxy -o wide > "$ARTIFACT_DIR/kube-proxy-pods.txt" || true
kubectl -n kube-system get pods -l name=weave-net -o wide > "$ARTIFACT_DIR/weave-pods.txt" || true

# Start remote tcpdump on mosca-2 (capture to /tmp/grafana.pcap)
echo "Starting remote tcpdump on $REMOTE_USER@$REMOTE_HOST (may require sudo password)."
SSH_OPTS="-o BatchMode=no -o StrictHostKeyChecking=accept-new"
REMOTE_CMD="sudo nohup tcpdump -n -i any host ${GRAFANA_IP} and tcp port 3000 -w /tmp/grafana.pcap >/dev/null 2>&1 & echo \$!"
TCPDUMP_PID=$(ssh $SSH_OPTS ${REMOTE_USER}@${REMOTE_HOST} "$REMOTE_CMD") || { echo "Failed to start tcpdump remotely."; exit 1; }
echo "Remote tcpdump PID: $TCPDUMP_PID"

sleep 1

# run curl from ingress controller pod (if present)
INGRESS_POD=$(kubectl -n ingress-nginx get pods -l app.kubernetes.io/component=controller -o name | head -n1 | sed 's#pod/##' || true)
if [ -n "$INGRESS_POD" ]; then
  echo "Running curl from ingress pod ($INGRESS_POD) -> http://$GRAFANA_IP:3000/" | tee "$ARTIFACT_DIR/ingress-curl.txt"
  kubectl -n ingress-nginx exec -it "$INGRESS_POD" -- sh -c "curl -sS -D - --connect-timeout 5 http://${GRAFANA_IP}:3000/ || echo CONNECT_FAIL:\$?" 2>&1 | tee "$ARTIFACT_DIR/ingress-curl.txt"
else
  echo "No ingress pod found; skipping ingress curl." | tee "$ARTIFACT_DIR/ingress-curl.txt"
fi

# run ephemeral curl pod in monitoring namespace
echo "Running ephemeral curl pod in $NAMESPACE to $GRAFANA_IP:3000" | tee "$ARTIFACT_DIR/ephemeral-curl.txt"
kubectl -n "$NAMESPACE" run curl-test --rm -i --tty --image=curlimages/curl --restart=Never -- sh -c "curl -sS -D - --connect-timeout 5 http://${GRAFANA_IP}:3000/ || echo CONNECT_FAIL:\$?" 2>&1 | tee "$ARTIFACT_DIR/ephemeral-curl.txt" || true

# collect kube-proxy iptables rules on remote node
echo "Collecting iptables rules related to $GRAFANA_IP from $REMOTE_HOST" | tee "$ARTIFACT_DIR/iptables-remote.txt"
ssh $SSH_OPTS ${REMOTE_USER}@${REMOTE_HOST} "sudo iptables-save || true" 2>/dev/null | sed -n "/${GRAFANA_IP}/,${GRAFANA_IP}/p" > "$ARTIFACT_DIR/iptables-remote.txt" || true

# collect weave and kube-proxy logs
kubectl -n kube-system logs -l name=weave-net --tail=500 > "$ARTIFACT_DIR/weave-logs.txt" || true
kubectl -n kube-system logs -l k8s-app=kube-proxy --tail=500 > "$ARTIFACT_DIR/kube-proxy-logs.txt" || true

# fetch remote pcap
echo "Fetching /tmp/grafana.pcap from $REMOTE_HOST" | tee "$ARTIFACT_DIR/fetch-pcap.txt"
scp ${REMOTE_USER}@${REMOTE_HOST}:/tmp/grafana.pcap "$ARTIFACT_DIR/" 2>&1 | tee -a "$ARTIFACT_DIR/fetch-pcap.txt" || echo "scp failed or no pcap file"

# stop remote tcpdump
echo "Stopping remote tcpdump PID $TCPDUMP_PID on $REMOTE_HOST"
ssh $SSH_OPTS ${REMOTE_USER}@${REMOTE_HOST} "sudo kill ${TCPDUMP_PID} || true; sudo rm -f /tmp/grafana.pcap || true" || true

echo "All artifacts collected under $ARTIFACT_DIR"
echo "Review: $ARTIFACT_DIR/grafana-networkpolicy.yaml, ingress-curl.txt, ephemeral-curl.txt, weave-logs.txt, kube-proxy-logs.txt, and any pcap file"

echo "Next: paste the files or the relevant excerpts here and I will analyse." 