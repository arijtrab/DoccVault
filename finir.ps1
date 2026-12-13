# A lancer depuis la racine du projet : .\finir.ps1
function Check($etape) {
  if ($LASTEXITCODE -ne 0) { Write-Host "ERREUR : $etape" -ForegroundColor Red; exit 1 }
}

# 0. Git ne doit jamais voir les secrets ni les preuves
foreach ($ligne in "secrets/", "preuves/", "*.tar") {
  if (-not (Select-String -Path .gitignore -SimpleMatch -Pattern $ligne -Quiet)) { Add-Content .gitignore "`n$ligne" }
}
New-Item -ItemType Directory -Force preuves | Out-Null

# 1. Backend 1.1 : cle maitresse lue depuis un fichier monte
docker build -f Dockerfile.backend -t docvault-backend:1.1 .
Check "build backend"
docker save -o docvault-backend.tar docvault-backend:1.1
Check "docker save"
kind load image-archive docvault-backend.tar --name docvault
Check "kind load"
Remove-Item docvault-backend.tar
kubectl apply -f k8s/10-backend.yaml
Check "apply backend"
kubectl -n docvault rollout status deploy/backend --timeout=240s
Check "demarrage backend"

# 2. Segmentation reseau
kubectl apply -f k8s/30-networkpolicies.yaml
Check "apply networkpolicies"
Start-Sleep -Seconds 10

# 3. Preuves
Write-Host "`n=== PREUVE 1 : pod non durci refuse (CAPTURE) ===" -ForegroundColor Cyan
cmd /c "kubectl -n docvault run mal-configure --image=nginx:1.27 --privileged 2>&1" | Tee-Object preuves\4.5-refus-pod-non-durci.txt

Write-Host "`n=== PREUVE 2 : pod intrus bloque (CAPTURE) ===" -ForegroundColor Cyan
kubectl -n docvault delete pod intrus --ignore-not-found
kubectl apply -f k8s/tests/intrus.yaml
Check "creation du pod intrus"
kubectl -n docvault wait "--for=jsonpath={.status.phase}=Failed" pod/intrus --timeout=90s
if ($LASTEXITCODE -ne 0) { Write-Host "ATTENTION : l'intrus n'a pas echoue, verifie le resultat ci-dessous" -ForegroundColor Yellow }
cmd /c "kubectl -n docvault logs intrus 2>&1" | Tee-Object preuves\4.5-networkpolicy-intrus.txt
kubectl -n docvault delete pod intrus

Write-Host "`n=== PREUVE 3 : le frontend joint toujours le backend (CAPTURE) ===" -ForegroundColor Cyan
kubectl -n docvault exec deploy/frontend -- wget -T 5 -qO- http://backend:3001/api/health | Tee-Object preuves\4.5-app-joignable.txt
Check "l'app n'est plus joignable"

kubectl -n docvault get deploy backend frontend -o yaml | Set-Content preuves\4.5-securitycontext.txt
kubectl -n docvault get pods,svc,networkpolicy | Tee-Object preuves\4.5-ressources.txt

Write-Host "`nTERMINE. Fais tes captures, puis ouvre l'app (port-forward)." -ForegroundColor Green
