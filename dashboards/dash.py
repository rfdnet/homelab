import urllib.request
import json
import os
import re
import base64

base_url = "http://localhost:3000"
dest = "/Users/reinaldo/Documents/DEV/k8s-medidor-link/internet-check/dashboard"
os.makedirs(dest, exist_ok=True)

username = "admin"
password = "admin"
credentials = f"{username}:{password}"
encoded_credentials = base64.b64encode(credentials.encode()).decode()

headers = {
    "Authorization": f"Basic {encoded_credentials}",
    "Content-Type": "application/json"
}

try:
    req_url = f"{base_url}/api/search?type=dash-db"
    req = urllib.request.Request(req_url, headers=headers)
    
    with urllib.request.urlopen(req) as response:
        dashboards = json.loads(response.read().decode())

    print(f"Encontrados {len(dashboards)} dashboards.")

    for d in dashboards:
        uid = d.get("uid")
        title = d.get("title", "unnamed")
        safe_title = re.sub(r"[/\s]", "_", title)
        
        dash_url = f"{base_url}/api/dashboards/uid/{uid}"
        dash_req = urllib.request.Request(dash_url, headers=headers)
        
        with urllib.request.urlopen(dash_req) as dash_response:
            dash_data = json.loads(dash_response.read().decode())
        
        file_path = os.path.join(dest, f"{safe_title}.json")
        # O Grafana retorna um wrapper contendo 'dashboard' e 'meta', salvamos apenas o 'dashboard'
        with open(file_path, "w") as f:
            json.dump(dash_data.get("dashboard", dash_data), f, indent=2)
        print(f"Exportado com sucesso: {safe_title}.json")
        
except Exception as e:
    print(f"Erro ao conectar com a API do Grafana: {e}")
