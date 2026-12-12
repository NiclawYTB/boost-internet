# Benchmark fiable et historique

Le module `Benchmark-History.psm1` ajoute une couche de mesures répétées au moteur de débit existant.

## Utilisation

Depuis PowerShell 5.1 ou plus récent, à la racine du dépôt :

```powershell
Import-Module .\Dashboard-Tools.psm1 -Force
Import-Module .\Benchmark-History.psm1 -Force

# Trois passages de débit, puis médiane et latence
$benchmark = Invoke-BoostReliableBenchmark
$benchmark.Result | Format-List

# Historique conservé après fermeture du logiciel
Get-BoostBenchmarkHistory | Format-Table TestedAt, DownloadMbps, UploadMbps, Runs

# Export CSV pour Excel
Export-BoostBenchmarkHistory -Path "$env:USERPROFILE\Desktop\boost-history.csv"
```

## Fiabilité et historique

- Trois tests de débit indépendants par défaut : le résultat affiché est la médiane, moins sensible à un passage atypique que la moyenne.
- Min/max et écart absolu médian (MAD) conservés pour montrer la stabilité entre les passages.
- Mesures ICMP distinctes vers la passerelle locale et `1.1.1.1` : médiane, P95, minimum, maximum, pertes et jitter médian entre réponses successives.
- Historique JSON versionné dans `%LOCALAPPDATA%\BoostInternet\benchmark-history.json`, limité aux 1 000 derniers benchmarks.
- Écriture dans un fichier temporaire puis remplacement du fichier existant.
- Export CSV de l'historique.

## Limites à connaître

- Le P95 ICMP est calculé uniquement sur les réponses reçues ; le taux de perte est affiché séparément.
- Certains routeurs ou serveurs filtrent/priorisent ICMP. Une perte vers `1.1.1.1` ne prouve donc pas à elle seule une perte ressentie dans les applications.
- Le résultat Cloudflare mesure le chemin entre le PC et ce serveur, pas une vitesse universelle garantie par le FAI.
- Un benchmark transfère par défaut jusqu'à environ 39 Mo (3 téléchargements de 10 Mo et 3 envois de 3 Mo, hors en-têtes). Il consomme des données et nécessite Internet.
- Le module ne modifie aucun paramètre réseau et ne lance pas de test en arrière-plan.
- Le bouton de test de débit du dashboard utilise ce moteur et affiche les médianes ainsi que les plages min/max. Le module est également embarqué dans le build EXE.
- L'historique est enregistré localement ; la consultation programmatique et l'export CSV sont disponibles via les commandes ci-dessus. Une vue graphique dédiée de l'historique pourra être ajoutée dans une évolution suivante.
- Le test réel sous Windows reste nécessaire avant publication.
