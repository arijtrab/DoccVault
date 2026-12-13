# Deploiement Kubernetes durci (exigence 4.5)

Prerequis : Docker Desktop, kubectl, kind.

    .\deploy.ps1    # cluster, images, deploiement
    .\finir.ps1     # NetworkPolicy + preuves (dossier preuves/)
    kubectl -n docvault port-forward svc/frontend 8080:8080

## Protections
- Pod Security Admission `restricted` (refus des pods non durcis)
- runAsNonRoot, readOnlyRootFilesystem, allowPrivilegeEscalation=false, capacites ALL retirees, seccomp RuntimeDefault
- ServiceAccount dedie sans jeton monte
- NetworkPolicy : refus par defaut, puis frontend vers backend (3001) et DNS
- Cle maitresse : Secret Kubernetes monte en fichier (`DOCVAULT_MASTER_KEY_FILE`).
  `load-key.mjs` la lit au demarrage, en attendant la PR #7.

Le secret est cree depuis `secrets/docvault_master_key`, jamais commite.
