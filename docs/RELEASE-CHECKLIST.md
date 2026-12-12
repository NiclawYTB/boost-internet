# Checklist de validation avant une release

Cette checklist sert à éviter de publier un EXE qui compile mais qui n'a pas été vérifié sur un vrai poste Windows.

## 1. Vérifications automatiques

- [ ] La suite PowerShell passe sur Windows PowerShell 5.1 :
  `Invoke-Pester -Path .\tests -CI`
- [ ] Le workflow de validation PowerShell est vert.
- [ ] Le workflow de compilation EXE est vert.
- [ ] Le fichier généré est bien un exécutable Windows (signature d'en-tête `MZ`).
- [ ] Le checksum SHA-256 est généré pour l'artefact publié.

## 2. Vérifications manuelles sur Windows 10/11

À faire sur une machine de test, idéalement avec un compte standard avant de tester les fonctions qui demandent l'élévation :

- [ ] L'EXE démarre sans installation ni extraction manuelle.
- [ ] Le tableau de bord s'ouvre directement et se ferme proprement.
- [ ] Les informations de carte réseau affichent « Non disponible » ou « N/D » lorsqu'une donnée manque, plutôt qu'une valeur inventée.
- [ ] La surveillance démarre, actualise les mesures et s'arrête sans laisser de processus PowerShell actif.
- [ ] Une cible ICMP qui ne répond pas est présentée comme une mesure indisponible/échouée, pas comme une preuve de panne Internet.
- [ ] Les tests de débit ne démarrent qu'après un clic et leur volume de données est annoncé avant le lancement.
- [ ] L'arrêt d'un test de débit interrompt le travail et libère les connexions réseau.
- [ ] L'export CSV s'ouvre correctement dans un tableur.
- [ ] Les outils de diagnostic et de suivi fonctionnent sans droits administrateur.
- [ ] Le boost et la restauration affichent une confirmation claire avant de demander l'élévation administrateur.
- [ ] La restauration est testée sur une machine de test et la sauvegarde d'origine reste disponible si une étape échoue.

## 3. Confidentialité et comportement réseau

- [ ] Les domaines contactés par les tests sont documentés.
- [ ] Les tests de débit sont explicitement déclenchés par l'utilisateur.
- [ ] Aucun historique ou identifiant réseau n'est envoyé à un service tiers en dehors des requêtes nécessaires aux tests annoncés.
- [ ] Les rapports locaux n'exposent pas de données personnelles inutiles.
- [ ] Les limites des mesures (ICMP filtré, serveur distant, charge réseau, Wi-Fi vs Ethernet) sont rappelées dans l'interface ou la documentation.

## 4. Préparation de la publication

- [ ] Le numéro de version de l'EXE, du lanceur et des notes de version concorde.
- [ ] Les notes de version distinguent les changements mesurés des améliorations d'interface.
- [ ] La Release contient l'EXE et son checksum SHA-256.
- [ ] Le checksum de l'EXE téléchargé correspond au fichier publié.
- [ ] La Release indique les versions de Windows testées et les éventuelles limites connues.
- [ ] Le dépôt ne contient pas de binaire généré ni de rapport de test local.

## Critère de publication

Ne pas présenter une release comme « validée sur Windows » si seuls les tests CI ont été exécutés. La CI vérifie la syntaxe, les tests automatisés et la compilation ; elle ne remplace pas un essai interactif du tableau de bord WPF ni une vérification réelle du parcours de restauration.
