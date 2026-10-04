#!/bin/bash
DEST="/Users/reinaldo/Documents/DEV/k8s-medidor-link/internet-check/dashboard"
mkdir -p "$DEST"

# Busca a lista de UIDs e títulos dos dashboards
curl -s http://localhost:3000/api/search?type=db | jq -r '.[] | "\(.uid) \(.title)"' | while read -r uid title; do
    # Substitui espaços e barras por underline no nome do arquivo
    filename=$(echo "$title" | tr '/' '_' | tr ' ' '_')
    echo "Baixando: $title ($uid)..."
    curl -s "http://localhost:3000/api/dashboards/uid/$uid" | jq '.dashboard' > "$DEST/${filename}.json"
done
