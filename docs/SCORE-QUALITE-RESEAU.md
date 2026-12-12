# Score de qualité réseau

Le module `Network-Quality.psm1` calcule un score explicable sur 100 et produit des recommandations à partir des mesures réellement disponibles.

## Utilisation PowerShell

```powershell
Import-Module .\Network-Quality.psm1 -Force

Get-BoostNetworkQuality -LatencyMs 24 -JitterMs 6 -PacketLossPercent 0.5
Get-BoostNetworkQuality -LatencyMs 24 -JitterMs 6 -PacketLossPercent 0.5 -DownloadMbps 120 -UploadMbps 18 -Profile Gaming
```

## Pondération

| Indicateur | Général | Gaming | Vidéo | Navigation |
|---|---:|---:|---:|---:|
| Latence | 30 % | 35 % | 25 % | 20 % |
| Jitter | 20 % | 30 % | 20 % | 15 % |
| Pertes | 25 % | 30 % | 20 % | 20 % |
| Descendant | 15 % | 3 % | 25 % | 30 % |
| Montant | 10 % | 2 % | 10 % | 15 % |

Les poids sont renormalisés sur les seules mesures fournies. Le score indique donc aussi la couverture (0 à 100 %) et un niveau de confiance. Sans test de débit, le score est partiel : il ne fait pas semblant de connaître les performances non mesurées.

## Recommandations

Le module priorise les problèmes détectés : pertes de paquets, jitter, latence, débit descendant ou montant. Si la latence Internet est nettement supérieure à celle de la passerelle, il oriente le diagnostic vers le chemin au-delà du routeur. Si la latence vers la passerelle est déjà élevée, il propose de comparer Wi-Fi et Ethernet.

Les recommandations sont des pistes de diagnostic, pas des promesses d'amélioration. Une mesure ICMP isolée peut être influencée par la priorité ou le filtrage des réponses ; il faut comparer plusieurs sessions.

## Limites

- Les seuils sont des repères généraux, pas des normes universelles. La qualité perçue dépend aussi du jeu, du serveur distant, du Wi-Fi, de la congestion et de l'application.
- Le score n'est pas une note attribuée par le fournisseur d'accès et ne garantit pas une expérience donnée.
- La surveillance du dashboard utilise une fenêtre récente de mesures. Le test de débit reste volontaire et séparé.
