# Boost Internet

Un script Windows qui **mesure ta connexion avant/après**, applique quelques réglages sûrs et génère un **rapport chiffré**. Un double-clic, environ 2 minutes, annulable en un clic.

> ⚠️ Ça n'augmente **pas** le débit de ton abonnement. Ça réduit les temps d'attente (ouverture des pages, réactivité). Si ta connexion répondait déjà vite, le gain sera faible, et le rapport te le dit franchement.

## Utilisation

1. Télécharge le dépôt (`Code` → `Download ZIP`) puis extrais **tout le dossier**.
2. Double-clique sur **`LANCER-Boost.bat`** et accepte la fenêtre administrateur.
3. Attends environ 2 minutes sans rien télécharger ni regarder de vidéo.
4. Le rapport avant/après s'ouvre et reste sur ton Bureau.

Pour tout annuler : **`ANNULER-Boost.bat`**. Tes réglages d'origine sont sauvegardés dans `sauvegarde-reglages.json` (à ne pas supprimer).

## Ce que le script change

Trois choses, rien d'autre :

| Réglage | Effet |
|---|---|
| DNS de la box → Cloudflare `1.1.1.1` + Quad9 `9.9.9.9` | Résolution des noms de sites plus rapide |
| Économie d'énergie de la carte réseau désactivée | Évite les micro-coupures et la latence au réveil |
| Partage P2P de Windows Update coupé | Ta connexion n'envoie plus de mises à jour à d'autres PC |

Aucun tweak TCP « magique », aucune installation, aucun programme en arrière-plan, aucune donnée envoyée nulle part.

## Ce qui est mesuré

Avant puis après, sur la même machine :

- résolution DNS (12 sites × 3 passes, cache vidé à chaque test) : moyenne, médiane et nombre d'échecs
- temps moyen de réponse HTTP de 6 sites (Wikipédia, Le Monde, Google, Vinted, Cloudflare, Orange), avec nombre de réponses réussies et d'échecs (ce n'est pas un chargement complet de page dans un navigateur)
- latence, gigue et pertes de paquets vers `1.1.1.1` (20 pings)

Les requêtes DNS et HTTP qui échouent sont comptées séparément et exclues des moyennes : un échec rapide ne peut donc plus être interprété comme une excellente performance. Si aucune requête ne réussit pour une mesure, le rapport affiche `N/D` au lieu d'un faux `0 ms`.

Exemple mesuré sur un PC relié par câble Ethernet : DNS de la box à ~79 ms contre ~13–24 ms avec Cloudflare/Quad9, soit environ −70 à −84 % sur la résolution DNS. La latence et le débit ne changent pas. Tes résultats dépendront de ta box et de l'heure.

## Vérification automatique du code

Chaque push sur `main` et chaque Pull Request lance une validation Windows PowerShell 5.1 : analyse syntaxique de tous les fichiers PowerShell, puis tests automatisés avec Pester. Les tests couvrent les calculs de médiane (échantillons vides, pairs, impairs et décimaux), les variations en pourcentage, l'affichage des mesures indisponibles et les scripts de lancement/restauration.

Pour lancer les tests localement après avoir installé Pester 5 :

```powershell
Invoke-Pester -Path ./tests
```

## Mode test (ne modifie rien)

```powershell
powershell -ExecutionPolicy Bypass -File .\Boost-Connexion.ps1 -MeasureOnly
```

## Fichiers

| Fichier | Rôle |
|---|---|
| `LANCER-Boost.bat` | Lance le script en administrateur |
| `ANNULER-Boost.bat` | Restaure les réglages d'origine |
| `Boost-Connexion.ps1` | Le script (mesure, optimisation, rapport) |
| `Network-Benchmark.Helpers.psm1` | Fonctions statistiques et formatage testables |
| `tests/Helpers.Tests.ps1` | Tests automatisés Pester |
| `.github/workflows/powershell.yml` | Vérification automatique sur GitHub Actions |
| `LISEZMOI.txt` | Mode d'emploi court |

## Compatibilité

Windows 10 et 11, Windows PowerShell 5.1 ou supérieur. Les réglages DNS et carte réseau demandent les droits administrateur.

## Avertissement

Fourni tel quel, sans garantie. Les réglages sont réversibles avec `ANNULER-Boost.bat`. Si tu utilises un DNS d'entreprise ou un contrôle parental sur ta box, vérifie d'abord que le changement de DNS ne les contourne pas.

## Licence

MIT, voir [LICENSE](LICENSE).
