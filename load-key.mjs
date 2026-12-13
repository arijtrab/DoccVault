// Lit la cle maitresse depuis le fichier monte (Secret Kubernetes) avant le demarrage de l'app.
// A supprimer quand la PR #7 (security/runtimeKeys.ts) sera fusionnee.
import { readFileSync } from 'node:fs';

const file = process.env.DOCVAULT_MASTER_KEY_FILE;
if (file) process.env.DOCVAULT_MASTER_KEY = readFileSync(file, 'utf8').trim();
