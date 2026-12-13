# Boost Internet

[![PowerShell validation](https://github.com/NiclawYTB/boost-internet/actions/workflows/powershell.yml/badge.svg)](https://github.com/NiclawYTB/boost-internet/actions/workflows/powershell.yml)
[![Windows executable releases](https://github.com/NiclawYTB/boost-internet/actions/workflows/release-exe.yml/badge.svg)](https://github.com/NiclawYTB/boost-internet/actions/workflows/release-exe.yml)

Un script Windows qui **mesure ta connexion avant/après**, applique quelques réglages sûrs et génère un **rapport chiffré**. Un double-clic, environ 2 minutes, annulable en un clic.

> ⚠️ Ça n'augmente **pas** le débit de ton abonnement. Ça réduit les temps d'attente (ouverture des pages, réactivité). Si ta connexion répondait déjà vite, le gain sera faible, et le rapport te le dit franchement.

## Version .exe (tout-en-un)

Télécharge **`BoostInternet.exe`** depuis la page [Releases](https://github.com/NiclawYTB/boost-internet/releases) et double-clique dessus. Il ouvre directement le tableau de bord, qui regroupe tout dans une seule fenêtre : surveillance en direct, test de débit de 10 s avec compteur Mbit/s en temps réel, booster la connexion, annuler les réglages, diagnostic réseau, suivi de stabilité et ouverture du dernier rapport. Les scripts sont embarqués dans l'exe, rien à extraire ni à installer.

L'exe n'est pas signé : Windows SmartScreen ou ton antivirus peuvent afficher un avertissement. Les sources sont dans ce dépôt (`launcher/BoostInternet.cs`) et tu peux le reconstruire toi-même avec `Build-Exe.ps1`, qui utilise le compilateur C# fourni avec Windows. À chaque tag Git `v*`, GitHub Actions compile l'exe sur Windows et publie le binaire ainsi que son empreinte SHA-256 dans une Release. Le binaire compilé n'est pas conservé dans le dépôt.

## Utilisation

1. Télécharge le dépôt (`Code` → `Download ZIP`) puis extrais **tout le dossier**.
2. Double-clique sur **`LANCER-Boost.bat`** et accepte la fenêtre administrateur.
3. Attends environ 2 minutes sans rien télécharger ni regarder de vidéo.
4. Le rapport avant/après s'ouvre et reste sur ton Bureau.

Pour tout annuler : **`ANNULER-Boost.bat`**. Tes réglages d'origine sont sauvegardés dans `C:\ProgramData\BoostConnexion\sauvegarde-reglages.json` (à ne pas supprimer). Si la restauration échoue en partie, la sauvegarde est conservée pour une nouvelle tentative.

## Ce que le script change

Trois choses, rien d'autre :

| Réglage | Effet |
|---|---|
| DNS → le plus rapide mesuré sur ton réseau parmi Cloudflare `1.1.1.1`, Google `8.8.8.8` et Quad9 `9.9.9.9` | Résolution des noms de sites plus rapide. Le DNS n'est changé que s'il est nettement plus rapide que l'actuel |
| Économie d'énergie du pilote de la carte filaire coupée (EEE, Ethernet vert, Gigabit Lite, Power Saving Mode, si présents et activés) | Moins de variations de latence quand la liaison se met en veille. La carte redémarre (coupure de quelques secondes) ; retour automatique si la connexion ne revient pas ; « Annuler » remet les valeurs d'origine |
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

## Diagnostic réseau (lecture seule)

Double-clique sur `DIAGNOSTIC-Reseau.bat` pour générer un rapport sur le Bureau. Il indique les cartes actives, leur vitesse de lien, les adresses IPv4, la passerelle, les DNS, le MTU et les compteurs d'erreurs/rejets disponibles. Cette commande ne demande pas les droits administrateur et ne modifie aucun réglage.

Le rapport aide à repérer un problème local de carte ou de configuration. Il ne mesure pas à lui seul le débit réel de ta connexion.

## Suivi de stabilité (lecture seule)

Double-clique sur `SUIVRE-Connexion.bat` : pendant 1 minute, le script mesure la latence et les pertes de paquets vers ta box et vers Internet, puis exporte un fichier CSV. Il ne modifie aucun réglage. Détails dans [SUIVI-CONNEXION.md](SUIVI-CONNEXION.md).

## Tableau de bord (lecture seule)

Double-clique sur `DASHBOARD-Boost.bat` pour ouvrir l'interface Windows. Elle affiche le ping vers Internet et la passerelle, les pertes de paquets, le jitter, un graphique des 60 dernières mesures et les informations de la carte réseau. Le bouton « Diagnostic intelligent Wi-Fi / Ethernet / DNS » analyse les interfaces actives, le signal Wi-Fi disponible, la passerelle et les temps de résolution DNS, puis génère un rapport avec des pistes de diagnostic. Il est en lecture seule. Le mode Gaming augmente la fréquence des mesures. Le tableau de bord calcule aussi un score réseau sur 100 à partir de la latence, du jitter, des pertes et, après le test volontaire, des débits descendant et montant. Il affiche la couverture des mesures et des recommandations ciblées. Le test de débit via Cloudflare et l'export CSV restent disponibles uniquement au clic. Détails dans [SCORE-QUALITE-RESEAU.md](docs/SCORE-QUALITE-RESEAU.md).

La vitesse du lien réseau affichée dans les informations de la carte n'est pas le débit Internet. Les mesures ICMP peuvent être filtrées. Le test de débit contacte Cloudflare et transfère des données de test. Voir [DASHBOARD.md](DASHBOARD.md) pour les détails.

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
| `LISEZMOI.txt` | Mode d'emploi court |
| `DIAGNOSTIC-Reseau.bat` | Lance le diagnostic réseau en lecture seule |
| `Diagnostic-Intelligent.ps1` | Diagnostic guidé Wi-Fi/Ethernet, passerelle et DNS |
| `Network-Diagnostics.psm1` | Moteur de diagnostic réseau en lecture seule |
| `Diagnostic-Reseau.ps1` | Collecte les informations réseau locales |
| `SUIVRE-Connexion.bat` | Lance le suivi de stabilité (1 minute, lecture seule) |
| `Suivi-Connexion.ps1` | Mesure latence et pertes, export CSV |
| `tests/` | Tests Pester du script |
| `.github/workflows/powershell.yml` | CI : vérification de syntaxe et tests sur Windows |
| `.github/workflows/release-exe.yml` | Compilation Windows et publication de l'exe à chaque tag `v*` |
| `DASHBOARD-Boost.bat` | Ouvre le tableau de bord Windows |
| `Dashboard-Boost.ps1` | Interface WPF et surveillance en direct |
| `Dashboard-Tools.psm1` | Mesure de débit, jitter et export CSV |
| `Network-Quality.psm1` | Score réseau pondéré et recommandations |
| `DASHBOARD.md` | Documentation du tableau de bord |
| `launcher/BoostInternet.cs` | Source du lanceur `BoostInternet.exe` |
| `Build-Exe.ps1` | Reconstruit l'exe avec le compilateur C# de Windows |

## Développement

Les tests utilisent [Pester](https://pester.dev) 5 :

```powershell
Invoke-Pester -Path .\tests -CI
```

La CI GitHub vérifie la syntaxe de tous les `.ps1` et lance ces tests sur Windows à chaque pull request. Pour publier une nouvelle version, crée et pousse un tag versionné (par exemple `v1.2.0`) : le workflow compile `BoostInternet.exe`, vérifie son en-tête Windows et publie l'exécutable avec son checksum SHA-256 dans une Release GitHub.

```powershell
git tag v1.2.0
git push origin v1.2.0
```

`Boost-Connexion.ps1` doit rester un seul fichier autonome.

## Compatibilité

Windows 10 et 11, Windows PowerShell 5.1 ou supérieur. Les réglages DNS et carte réseau demandent les droits administrateur.

## Avertissement

Fourni tel quel, sans garantie. Les réglages sont réversibles avec `ANNULER-Boost.bat`. Si tu utilises un DNS d'entreprise ou un contrôle parental sur ta box, vérifie d'abord que le changement de DNS ne les contourne pas.

## Licence

MIT, voir [LICENSE](LICENSE).

## Sécurité

- **Le DNS est testé avant d'être changé** : le script compare le DNS actuel et les trois DNS publics, et ne change rien si l'actuel est déjà aussi rapide.
- **Contrôle après changement** : si la résolution des sites échoue ou devient plus lente, les anciens DNS sont remis automatiquement.
- **PC d'entreprise** (joint à un domaine) : le DNS n'est jamais modifié, pour ne pas casser l'accès aux serveurs internes.
- Le rapport liste ce qui a été appliqué, ce qui ne l'a pas été et pourquoi, et le comparatif des DNS testés.

## Version client (BoostInternet-Client.exe)

Version simplifiée du tableau de bord, à donner à un proche : pas de test de débit intégré, pas d'outils de diagnostic ni de recommandations. Un bouton « Speedtest » ouvre speedtest.net. Elle garde la surveillance du ping, le score réseau, les détails de la carte réseau, ainsi que Booster / Annuler. Construction : `Build-Client-Exe.ps1` (source : `Dashboard-Client.ps1`).
