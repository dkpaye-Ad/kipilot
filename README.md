kipilot, ou copilot-quota-switch

Script bash pour GitHub Copilot CLI qui :

Détecte les comptes GitHub connectés localement à Copilot CLI (fichier ~/.copilot/config.json).
Interroge le quota de chat (crédits IA) de chaque compte via l'API interne de Copilot.
Affiche la liste avec le compte à 100 % (ou plus) utilisé en rouge.
Sélectionne automatiquement le compte le moins utilisé.
Bascule Copilot CLI sur ce compte en modifiant lastLoggedInUser dans config.json.
Relance copilot --resume sur la session en cours.
Pourquoi

Copilot CLI permet de connecter plusieurs comptes GitHub (/user list, /user switch), mais la bascule entre comptes se fait via un menu interactif, impossible à automatiser proprement. Ce script modifie directement le fichier de configuration pour changer le compte actif sans passer par la TUI.

Prérequis
bash, jq, curl
Au moins un compte connecté via copilot login (ou plusieurs, via /login depuis la CLI)
Utilisation
bash
chmod +x kipilot.sh
./kipilot.sh

Le script :

affiche le pourcentage utilisé de chaque compte connecté,
choisit le compte avec le quota le plus disponible,
bascule dessus,
relance copilot --resume.
Détails techniques
Détection du quota

Le script lit le jeton OAuth de chaque compte dans ~/.copilot/config.json et appelle l'endpoint interne :

GET https://api.github.com/copilot_internal/user

avec les en-têtes :

Authorization: token <jeton>
Accept: application/vnd.github+json
Copilot-Integration-Id: copilot-cli
X-GitHub-Api-Version: 2025-04-01

Le quota utilisé est lu dans quota_snapshots.chat (credits_used, entitlement, percent_remaining).

Bascule de compte

Le champ lastLoggedInUser de config.json détermine le compte actif au prochain lancement de Copilot CLI. Le script :

sauvegarde config.json avant toute modification (config.json.bak.<timestamp>),
met à jour uniquement ce champ, sans toucher aux jetons ni aux autres réglages.
⚠️ Avertissements
API non documentée et non officielle. copilot_internal/user et le format de config.json ne sont pas garantis par GitHub et peuvent changer sans préavis à toute mise à jour de Copilot CLI.
Ne jamais committer config.json. Ce fichier contient des jetons d'authentification en clair. Vérifiez votre .gitignore avant de publier quoi que ce soit dans le même dépôt.
Usage multi-comptes. Faire tourner un même outil sur plusieurs comptes Copilot (notamment Copilot Free) pour cumuler des quotas peut aller à l'encontre des conditions d'utilisation de GitHub. À vous de vérifier que votre usage reste conforme.
Script fourni tel quel, sans garantie.
Licence

À votre convenance (MIT suggérée si vous n'avez pas de préférence).
