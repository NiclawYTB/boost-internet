# Score de qualité réseau

Le tableau de bord calcule un score de 0 à 100 à partir des 60 dernières mesures de surveillance (ou moins si la collecte vient de commencer). Le score est volontairement séparé du débit : un débit élevé ne garantit pas une connexion réactive et stable.

## Composants et pondération

| Composant | Maximum | Ce qui est mesuré |
|---|---:|---|
| Pertes de paquets | 35 points | Proportion de mesures sans réponse dans la fenêtre |
| Latence | 30 points | Médiane des réponses Internet réussies |
| Gigue | 25 points | Médiane des variations absolues entre deux mesures réussies consécutives |
| Stabilité | 10 points | Écart entre les 10e et 90e percentiles de latence |

La médiane réduit l'influence d'une mesure exceptionnellement haute ou basse. Les seuils sont des repères pratiques, pas une certification de qualité ou une garantie de performance dans les jeux et applications.

## Interprétation

- 90–100 : Excellent
- 75–89 : Bon
- 55–74 : Correct
- 35–54 : Fragile
- 0–34 : Faible

Le score n'est pas affiché avant au moins 5 mesures dans la fenêtre et 3 réponses réussies. Le niveau de confiance dépend du nombre de réponses valides : faible (5–9), moyen (10–19), élevé (20 ou plus). Il s'agit d'un indicateur de quantité d'échantillons, pas d'un intervalle statistique certifié.

## Recommandations

Les conseils sont déclenchés par les mesures observées :
- Pertes : comparer Wi-Fi et Ethernet, puis refaire le test près du routeur.
- Gigue : limiter temporairement les transferts en arrière-plan et vérifier la stabilité du Wi-Fi.
- Latence : comparer la passerelle locale et Internet pour localiser le segment concerné.
- Variabilité : répéter la mesure à un autre moment, sans téléchargement actif.

Si la passerelle répond vite mais que la cible Internet répond lentement, le problème peut se situer au-delà du réseau local. Si la passerelle elle-même répond lentement, vérifier d'abord le Wi-Fi, le câble ou le routeur.

## Limites

- ICMP peut être filtré, dépriorisé ou limité par un routeur ou un serveur. Les pertes ICMP ne prouvent pas à elles seules une perte dans les applications.
- Le score décrit les mesures récentes vers la cible configurée (par défaut 1.1.1.1), depuis ce PC et dans les conditions du test.
- Le score ne mesure pas directement le débit descendant ou montant, le Wi-Fi de tous les appareils, la charge des serveurs de jeu ni la qualité d'un trajet vers une destination particulière.
- Pour une comparaison pertinente, garder la même cible, le même type de connexion et des conditions similaires.
