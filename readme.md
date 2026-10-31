# 🌐 Kubernetes Internet Speedtest Exporter

Monitoramento automatizado de velocidade de internet (Download, Upload e Latência) rodando em um cluster Kubernetes, integrado com Prometheus (`PodMonitor`) e visualizado através de um dashboard customizado no Grafana.

---

## 🏗️ Arquitetura e Funcionamento

1. **Geração dos Dados (`CronJob`)**:
   * Um CronJob executa periodicamente testes de velocidade e grava as métricas no formato estruturado do Prometheus (`.prom`).
   * Os dados são salvos em um **Volume Persistente Compartilhado (PVC)** montado via NFS (`speedtest-metrics-pvc`).

2. **Exposição HTTP (`Nginx Sidecar`)**:
   * Um pod dedicado (`speedtest-exporter-http`) executa um servidor Nginx que lê o arquivo `.prom` estático gerado pelo CronJob e o expõe via HTTP.
   * O cabeçalho de resposta é configurado estritamente como `Content-Type: text/plain; version=0.0.4; charset=utf-8` para atender às exigências do Prometheus.

3. **Coleta de Métricas (`PodMonitor`)**:
   * Um recurso **`PodMonitor`** (`speedtest-pod-monitor`) instalado no namespace `monitoring` aponta diretamente para o pod do Nginx no namespace `internet-check-home`.
   * **Seletor de Alvo**: `App: speedtest-exporter-http`
   * **Endpoint**: `/speedtest.prom` (a cada 60 segundos).

4. **Visualização (`Grafana`)**:
   * Dashboard configurado com medidores (*Big Numbers / Gauges*) para o estado atual e gráficos de linha temporais.
   * **Métricas Principais**:
     * `internet_download_bps` (convertida automaticamente no Grafana para `Mb/s`).
     * `internet_upload_bps` (convertida automaticamente no Grafana para `Mb/s`).
     * `internet_ping_ms` (exibida em `ms`).

---

## 🛠️ Validação Rápida no Cluster

* **Verificar o PodMonitor**:
  ```bash
  kubectl get podmonitor -A




# K8s Medidor Link & Observabilidade

Este repositório contém a infraestrutura e os manifestos Kubernetes essenciais para o funcionamento do ambiente de monitoramento (Prometheus e Grafana), balanceamento de rede (MetalLB e Ingress NGINX) e da aplicação de teste de velocidade de internet (`internet-check`).

## 📂 Estrutura de Manifestos Essenciais

| Arquivo / Manifesto | Caminho (Path) | Descrição |
| :--- | :--- | :--- |
| **Ingress LB** | `ingress-nginx-lb.yaml` | Configuração de balanceamento e roteamento de tráfego de entrada. |
| **NFS Provisioner** | `internet-check/nfs-provisioner.yaml` | Provedor de armazenamento em rede para persistência de dados. |
| **Speedtest Script** | `internet-check/speedtest-script-cm.yaml` | ConfigMap com o script de coleta de métricas de internet. |
| **Grafana Deployment** | `kube-prometheus/manifests/grafana-deployment.yaml` | Deployment oficial do Grafana integrado ao volume NFS. |
| **Grafana PVC** | `kube-prometheus/manifests/grafana-pvc.yaml` | Solicitação de volume persistente para o painel de visualização. |
| **Grafana Ingress** | `kube-prometheus/manifests/grafana-ingress.yaml` | Rota de acesso via domínio local (`http://grafana.home`). |
| **Grafana Admin Secret** | `kube-prometheus/manifests/grafana-admin-secret.yaml` | Credenciais de acesso protegidas por Secret. |
| **Prometheus Instance** | `kube-prometheus/manifests/prometheus-prometheus.yaml` | Configuração do coletor de métricas do cluster. |
| **MetalLB Native** | `metallb/metallb-native.yaml` | Implementação do MetalLB para serviços LoadBalancer. |
| **MetalLB Config** | `metallb/metallb-config.yaml` | Pool de IPs atribuídos à rede local pelo MetalLB. |
