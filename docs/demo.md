# La démo en direct (4 minutes)

Les temps viennent d'une [répétition mesurée](evidence/demo.md). Les coupures déjà affichées sont **fictives** : la
page le dit dans un bandeau, dis-le aussi.

## La veille

- [ ] `sudo apt install qrencode`, puis un premier `make demo` : cloudflared se télécharge une seule fois (30 Mo).
- [ ] Répéter une fois en entier, avec un vrai téléphone en 4G.
- [ ] Répéter une fois avec le Wi-Fi coupé (`make demo-local`).
- [ ] Filmer une répétition réussie. Garder la vidéo **sur l'ordinateur**, pas en ligne.

**Ne lance pas `make chaos` dans l'heure qui précède la démo.** Notre citerne resterait vide, et on ne la verrait
pas se vider. `make demo` prévient si c'est le cas.

## 15 minutes avant

1. Brancher l'ordinateur, couper les notifications, puis lancer `make k8s-up`.
2. **Terminal 1** : `make demo`. Taper `reset`. Une sauvegarde est faite d'abord dans `backups/`.
   Attendre le QR code (environ 40 secondes). **Ne plus toucher à ce terminal** : Ctrl+C ferme l'adresse publique.
3. **Terminal 2** : taper `scripts/chaos.sh` **sans** appuyer sur Entrée.
4. **Terminal 3** : taper `scripts/gate.sh` **sans** appuyer sur Entrée.
5. Ouvrir dans le navigateur, dans cet ordre :
   - onglet 1, l'app : http://localhost:8081
   - onglet 2, Grafana : http://localhost:3001/d/houmaops-tunis
   - onglet 3, Jaeger : http://localhost:16687
6. Ouvrir aussi l'app dans une fenêtre privée et dans un deuxième navigateur (Edge ou Firefox). C'est le plan B.

## Le déroulé

### 0:00 – La citerne (25 s)

**Je montre** l'onglet 1.

**Je dis** : « Dans mon quartier, personne ne mesure les coupures. Moi, je les traite comme une panne en production.
Chaque houma a droit à 432 minutes de coupure par mois : c'est son budget d'erreur, et c'est l'eau dans la citerne.
Les coupures passées que vous voyez sont fictives. La septième citerne, c'est HoumaOps, qui se surveille
avec les mêmes règles. »

**Si ça rate** (page vide) : recharger. La page garde le dernier état connu. Sinon, lancer la vidéo.

### 0:25 – La classe signale une coupure (65 s)

**Je clique** : j'affiche le terminal 1 avec le QR code, puis je reviens à l'onglet 1.

**Je dis** : « Scannez. Touchez Charguia, puis Eau, puis "C'est coupé". Une personne ne suffit pas : il en faut trois
différentes en 30 minutes. » Je signale moi aussi, dans l'onglet 1 : **mon numéro de trace s'affiche, je le copie**.

**On voit** : la citerne de Charguia fuit, en 5 secondes au plus après le troisième signalement. Puis l'onglet 2 :
un incident ouvert. Grafana peut prendre 30 secondes.

**Je dis** : « Aucun nom, aucune adresse : seulement un numéro au hasard. »

**Si ça rate** :
- Le QR code ne passe pas : l'adresse est écrite dessous, je la dicte.
- Pas de réseau, ou personne ne répond : je signale dans mes trois navigateurs. Ce sont trois personnes différentes
  pour l'app.
- Grafana n'a pas encore réagi : je reste sur la citerne et j'y reviens plus tard.

### 1:30 – La panne et la trace (60 s)

**Je clique** : terminal 2, Entrée. `chaos.sh` envoie d'abord 30 secondes de trafic normal. J'en profite : onglet 3,
je colle le numéro de trace dans la recherche en haut.

**Je dis** : « Voici un vrai signalement, de l'API jusqu'à la base de données. Pendant ce temps, je viens de lancer une
panne : dans quelques secondes, ma base de données s'arrête, pour de vrai. »

**Je reviens** à l'onglet 1. Vers **2:30**, la citerne HoumaOps est vide et affiche « bloqués ».

**Je dis** : « Les signalements faits maintenant ne sont pas perdus : le téléphone les garde et les renvoie. »

**Si ça rate** :
- Pas de numéro de trace : dans Jaeger, service `houmaops-api`, opération `POST /reports`, bouton « Find Traces ».
- `chaos.sh` affiche `FAIL` : il n'a rien cassé. Je montre le [postmortem](evidence/postmortem.md), avec les mêmes
  étapes mesurées.

### 2:45 – Le déploiement refusé (35 s)

**Je clique** : terminal 3, Entrée. La réponse arrive en 6 secondes environ.

**On voit** : `FAIL more than 1% of errors in the last hour: not deployed`, puis les versions qui tournent encore.

**Je dis** : « Voici le contrôle que passe chaque déploiement. Ici, je le lance seul, car la CI prend plus de temps que
cette démo. Il refuse : plus de 1 % d'erreurs en une heure. La version en place ne change pas. Mon pipeline
m'applique la règle que j'applique à la ville. »

**Si ça rate** (il répond `PASS`) : la citerne n'est pas encore vide. J'attends 15 secondes et je relance. Il refuse
aussi après la fin de `chaos.sh`, pendant presque une heure.

### 3:20 – Conclusion (40 s)

**Je montre** l'onglet 1. `chaos.sh` répare la base tout seul. L'app revient environ 2 min 30 après son lancement,
donc vers **4:00**. Les signalements gardés partent ensuite en 30 secondes au plus.

**Je dis** : « La panne se répare, mais le budget reste dépensé : c'est la règle. Les limites : on peut inventer des
identités, donc le quorum réduit les faux signalements sans les empêcher. Et le 99 % est mon choix. »

**Si ça rate** (pas de retour après 5 minutes) : `chaos.sh` affiche la commande de réparation.

## Après

1. **Terminal 1 : Ctrl+C.** Vérifier : « The tunnel is closed. »
2. Laisser `chaos.sh` finir. Le vrai contrôle refuse les nouvelles versions pendant une heure au plus.
3. Pour retrouver les données d'avant (cela **remplace** celles de la démo) :

```bash
ls backups/
kubectl --context houmaops --namespace houmaops exec -i postgres-0 -- \
  psql -q -v ON_ERROR_STOP=1 --single-transaction -U houmaops -d houmaops < backups/LE_FICHIER.sql
```

## Sans internet

`make demo-local` fait les mêmes vérifications, sans adresse publique. Le déroulé ne change pas, sauf à 0:25 :
je signale moi-même dans trois navigateurs qui ne partagent rien, tous sur http://localhost:8081.

1. Chrome, fenêtre normale
2. Chrome, fenêtre privée
3. Edge ou Firefox

Deux onglets, ou deux fenêtres privées du même navigateur, comptent pour **une seule** personne.

**Je dis** : « Voici trois voisins. »

Le réseau de l'école bloque le tunnel ? Essayer d'abord le partage de connexion du téléphone, puis relancer `make demo`.

## Questions probables sur le tunnel

- **Qu'est-ce qui est public ?** La page, `/self` et trois chemins de l'API. Pas Grafana, Prometheus, Jaeger,
  `/metrics` ni la documentation. Le script le vérifie avant et après l'ouverture.
- **Et les adresses IP ?** Cloudflare les voit, comme tout hébergeur. HoumaOps ne les enregistre pas.
- **Et si quelqu'un envoie mille signalements ?** nginx répond 429 au-delà de 20 par seconde. La limite est commune à
  tous, car la classe peut avoir une seule adresse IP. Un abus peut donc retarder les autres, mais leurs téléphones
  réessaient.
