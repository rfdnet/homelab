# 🌐 K8s Medidor Link & Observability

This repository manages the infrastructure and essential manifests for operating a Kubernetes cluster focused on **infrastructure monitoring**, **automated internet speed collection**, **local network load balancing (MetalLB)**, and **incoming traffic routing (Ingress NGINX)**.

---

## 🏗️ General Architecture of the Environment

1. **Central Monitoring (`kube-prometheus`)**:
   - Base stack of the Prometheus Operator, Node Exporter, Kube-State-Metrics, and Grafana for observability of nodes, pods, and cluster resources.
   - Grafana data persistence is mapped to external NFS volumes and customized for high stability.

2. **Internet Speedtest Module (`internet-check`)**:
   - **Metric Generation (`CronJob`)**: Periodically runs speed tests and exports structured metrics (`.prom`) to a Shared Persistent Volume (PVC via NFS).
   - **HTTP Exposure (`Nginx Sidecar`)**: A dedicated pod exposes the static `.prom` file with the strict header required by Prometheus (`Content-Type: text/plain; version=0.0.4; charset=utf-8`).
   - **Collection (`PodMonitor`)**: Prometheus scrapes the endpoint every 60 seconds.

3. **Networking and Routing (`MetalLB` & `Ingress NGINX`)**:
   - **MetalLB**: Native implementation (`metallb-native.yaml`) integrated with an IP range from the residential/lab network (`metallb-config.yaml`).
   - **Ingress NGINX**: Controller responsible for balancing and routing external traffic to internal services (such as the Grafana dashboard at `http://grafana.home`).

---

## 📂 Repository Directory Structure

| Directory / File | Description |
| :--- | :--- |
| **`dashboards/`** | JSON exports of all Grafana dashboards (Node Exporter, Speedtest, Kubernetes Cluster, etc.). |
| **`ingress-nginx/`** | Deployment manifests for the NGINX Ingress Controller in the cluster. |
| **`internet-check/`** | Complete set of manifests for the speedtest application (`cronjob.yaml`, `deployment.yaml`, `pvc.yaml`, `service-monitor.yaml`, conversion script, etc.). |
| **`kube-prometheus/`** | Full Prometheus Operator stack and custom Grafana/Prometheus configuration manifests under `kube-prometheus/manifests/`. |
| **`metallb/`** | IP pool configuration, L2 announcement, and native MetalLB installation. |
| **`scripts/`** | Utility tools for diagnostics and automation (including the network data collection script and `.pcap` debugging files). |
| **`ingress-nginx-lb.yaml`** | LoadBalancer service configuration exposing the NGINX Ingress in the local network. |
| **`grafana.db.backup`** | Offline backup snapshot of the Grafana SQLite database. |

---

## 📋 Essential Manifest Inventory

| Component | Path | Main Function |
| :--- | :--- | :--- |
| **Ingress LB** | `ingress-nginx-lb.yaml` | Exposes the Ingress Controller via a local LoadBalancer IP. |
| **Speedtest Script** | `internet-check/speedtest-script-cm.yaml` | ConfigMap containing the logic for extracting speed test data. |
| **Grafana Deployment** | `kube-prometheus/manifests/grafana-deployment.yaml` | Custom Grafana deployment fixed to a specific node with a dedicated NFS subpath. |
| **Grafana PVC** | `kube-prometheus/manifests/grafana-pvc.yaml` | Persistent volume for saving panel preferences and state. |
| **Grafana Ingress** | `kube-prometheus/manifests/grafana-ingress.yaml` | Local HTTP route (`http://grafana.home`) for Grafana access. |
| **Grafana Admin Secret** | `kube-prometheus/manifests/grafana-admin-secret.yaml` | Protects the initial administrative credentials. |
| **Prometheus Instance** | `kube-prometheus/manifests/prometheus-prometheus.yaml` | Main configuration for the metrics collection engine. |
| **MetalLB Config** | `metallb/metallb-config.yaml` | Definition of the IP range assigned to cluster services. |

---

## 🛠️ Quick Cluster Validation

To verify whether the internet monitoring resources and the `PodMonitor` selectors are active in the cluster, run:

```bash
kubectl get podmonitor -A
kubectl get pods -n internet-check-home
```