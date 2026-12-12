# Tableau de bord Boost Internet

Lanceur : double-clique sur `DASHBOARD-Boost.bat`. Le lanceur vérifie la présence du script et de son module avant d'ouvrir la fenêtre WPF.

Le tableau de bord utilise Windows PowerShell 5.1 et WPF, intégrés à Windows. Aucun droit administrateur n'est requis pour les fonctions de surveillance.

## Fonctions

- Ping en direct vers une cible personnalisable (par défaut `1.1.1.1`) et vers la passerelle locale.
- Pertes de paquets, latence minimum / moyenne / maximum et jitter (variation moyenne entre deux mesures réussies consécutives).
- Graphique des 60 dernières mesures avec grille, échelle et repère de la dernière mesure.
- Interface sombre avec quatre pages indépendantes (Accueil, Vue d’ensemble, Réseau, Outils & tests), affichées séparément dans une zone de contenu. La navigation applique une transition d’apparition et conserve les mesures en mémoire lors des changements de page.
- Page d’accueil avec un bouton « Optimiser maintenant » qui lance le diagnostic de surveillance. Le bouton ne modifie aucun paramètre Windows : il collecte des mesures pour établir un état du réseau.
- Score de qualité réseau indicatif sur 100, calculé après au moins cinq mesures à partir de la latence moyenne, du jitter et du taux de pertes récent. La page d'accueil détaille les points attribués à chaque critère et affiche un conseil de diagnostic adapté aux mesures. Le score reste indisponible si les réponses ICMP sont insuffisantes et ne garantit pas les performances en jeu.
  - Pondération : latence sur 40 points (meilleur score à 10 ms ou moins, nul à 150 ms ou plus), jitter sur 30 points (meilleur score à 2 ms ou moins, nul à 50 ms ou plus), pertes sur 30 points (meilleur score à 0 %, nul à 10 % ou plus). Les valeurs intermédiaires sont interpolées linéairement. En cas de pertes élevées, un plafond supplémentaire limite le score global : 80 dès 2 %, 60 dès 5 %, 40 dès 10 % et 25 dès 20 %.
- Informations locales sur la carte réseau, la vitesse du lien, l'adresse IPv4 et les DNS, avec bouton d'actualisation à la demande.
- Fréquence de surveillance réglable (1, 2 ou 5 secondes) ; le mode Gaming force temporairement un intervalle de 1 seconde et désactive le sélecteur jusqu'à sa désactivation. Le score et les indicateurs sont réinitialisés au démarrage d'une nouvelle session pour éviter d'afficher les résultats de la session précédente.
- Test de débit descendant et montant via Cloudflare, lancé uniquement au clic. Le test court transfère environ 7 Mo au total (5 Mo reçus et 2 Mo envoyés sous forme de données aléatoires). Un test en direct de 10 secondes affiche le débit instantané et un graphique, avec un plafond de 250 Mo téléchargés.
- Diagnostic DNS et HTTPS séparé, exécuté en arrière-plan : mesure le temps de résolution du nom `www.cloudflare.com` et vérifie l'accès à une URL HTTPS. Le temps DNS peut être influencé par le cache système ; ce n'est pas une mesure directe du temps de réponse isolé du serveur DNS.
- Génération d'un rapport HTML local avec synthèse, score disponible et détail des mesures de la session. Le fichier est créé sur le Bureau uniquement à la demande.
- Copie du résumé réseau dans le presse-papiers pour partager rapidement les principaux indicateurs.
- Lancement des outils existants `Boost-Connexion.ps1`, `Diagnostic-Reseau.ps1` et `Suivi-Connexion.ps1` depuis le dashboard. Le boost et la restauration demandent confirmation et les droits administrateur ; les changements restent réversibles.
- Ouverture du dernier rapport généré sur le Bureau.
- Effacement explicite de l'historique de la session (surveillance à l'arrêt), avec remise à zéro des statistiques et du score.
- Export CSV de l'historique des mesures sur le Bureau.

## Confidentialité et fonctionnement

- La surveillance est arrêtée tant que l'utilisateur ne clique pas sur « Démarrer la surveillance » ou « Optimiser maintenant » depuis l'accueil.
- Le test de débit ne démarre que si l'utilisateur clique sur son bouton.
- Les pings sont réalisés localement avec ICMP ; le test de débit contacte `speed.cloudflare.com`.
- Aucune télémétrie permanente, aucun compte et aucun réglage Windows ou réseau ne sont modifiés.
- L'historique reste en mémoire pendant la session et n'est écrit sur disque que lorsque l'utilisateur demande l'export CSV ou la génération du rapport HTML.
- Le bouton « Arrêter » interrompt les mesures de ping.
- Certains routeurs, pare-feu ou fournisseurs filtrent ICMP. Un échec de ping ne prouve donc pas à lui seul une panne Internet.
- Le débit mesuré dépend du serveur de test, de la charge réseau et de l'heure. Ce n'est pas une garantie du débit disponible dans les jeux.

## Compatibilité

Windows 10/11 et Windows PowerShell 5.1. Le test de débit nécessite une connexion Internet et l'accès à `speed.cloudflare.com`.

## Packaging EXE

Le script et son module restent fournis en source dans cette PR. La création d'un exécutable autonome et sa validation sur une installation Windows propre sont une étape distincte, avant toute mise en vente.
