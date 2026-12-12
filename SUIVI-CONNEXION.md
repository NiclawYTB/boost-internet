# Suivi de connexion

Lancez `SUIVRE-Connexion.bat` pour mesurer la stabilite de la connexion pendant une minute environ.

Le script :
- mesure la latence vers la passerelle locale et vers 1.1.1.1 ;
- compte les reponses, les pertes, la moyenne, la mediane, le minimum et le maximum ;
- exporte chaque echantillon dans un fichier CSV sur le Bureau ;
- fonctionne sans droits administrateur et ne modifie aucun parametre Windows.

Parametres facultatifs :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Suivi-Connexion.ps1 -Samples 60 -IntervalSeconds 1
```

La mesure vers 1.1.1.1 utilise ICMP. Certains reseaux ou serveurs filtrent ces paquets : une absence de reponse ne prouve donc pas a elle seule une coupure Internet. Comparez les resultats avec ceux de la passerelle locale.
