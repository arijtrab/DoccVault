# Deploiement complet depuis zero. A lancer a la racine du projet : .\deploy.ps1
function Check($etape) {
  if ($LASTEXITCODE -ne 0) { Write-Host "ERREUR : $etape" -ForegroundColor Red; exit 1 }
}
docker info *> $null
Check "Docker Desktop n'est pas demarre"

New-Item -ItemType Directory -Force secrets, preuves | Out-Null
if (-not (Test-Path secrets\docvault_master_key)) {
  $b = New-Object byte[] 32
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
  (($b | ForEach-Object { $_.ToString("x2") }) -join "") | Set-Content -NoNewline secrets\docvault_master_key
}

docker build -f Dockerfile.backend -t docvault-backend:1.1 .
Check "build backend"
docker build -f Dockerfile.frontend -t docvault-frontend:1.0 .
Check "build frontend"

if (-not (kind get clusters | Select-String "^docvault$")) {
  kind create cluster --name docvault --config kind-config.yaml
  Check "creation du cluster"
  kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.28.0/manifests/calico.yaml
  Check "installation Calico"
  kubectl -n kube-system rollout status ds/calico-node --timeout=300s
  kubectl wait --for=condition=Ready nodes --all --timeout=300s
  Check "noeuds prets"
}

foreach ($image in "backend:1.1", "frontend:1.0") {
  docker save -o image.tar "docvault-$image"
  Check "docker save $image"
  kind load image-archive image.tar --name docvault
  Check "kind load $image"
  Remove-Item image.tar
}

kubectl apply -f k8s/00-namespace.yaml
Check "namespace"
kubectl -n docvault delete secret docvault-master-key --ignore-not-found
kubectl -n docvault create secret generic docvault-master-key --from-file=docvault_master_key=secrets\docvault_master_key
Check "secret"
kubectl apply -f k8s/10-backend.yaml -f k8s/20-frontend.yaml
Check "manifestes"
kubectl -n docvault rollout status deploy/backend --timeout=240s
Check "demarrage backend"
kubectl -n docvault rollout status deploy/frontend --timeout=240s
Check "demarrage frontend"
Write-Host "OK. kubectl -n docvault port-forward svc/frontend 8080:8080" -ForegroundColor Green
