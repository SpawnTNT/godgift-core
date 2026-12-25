# Gestes d'Arthur

Connecté à GitHub. Rien de secret sur cette page.

## E. Brancher ChatGPT : À FAIRE

**1. Ajouter les deux nouveaux serveurs à votre liste** (une seule fois)

Ouvrez [ce fichier](https://github.com/SpawnTNT/serveur/edit/main/.github/workflows/poser.yml). Dans la ligne `serveur:`, juste après `citadelle-2`, collez ceci, puis **Commit changes** :

```
, citadelle-chatgpt, citadelle-gemini
```

La fin de la ligne doit devenir `options: [aede-ia, citadelle-2, citadelle-chatgpt, citadelle-gemini]}`

**2. Approuver**

Ouvrez [cette page](https://github.com/SpawnTNT/serveur/actions/workflows/poser.yml), touchez **Run workflow**, choisissez **citadelle-chatgpt**, collez l'empreinte et validez :

```
124e69d02449c21046827ea1a7478945bf553ed7eb3f8f7097465ea2eba24831
```

**3. Dites « C fait » à Claude** : il vous guidera pour le code de connexion.

Ce que ChatGPT pourra faire : lire le réseau et préparer un brouillon par jour. Il ne publie rien et n'a accès ni à vos clés, ni à votre Drive. Cela consomme votre forfait ChatGPT.

## Déjà fait

- D. Citadelle-2, ChatGPT et Gemini : contrôle croisé automatique, premier tour complet le 24/12 à 23:58.
- C. Phare : v0.2.31 et mise à jour automatique, le 24/12 à 23:25.
- A. Citadelle-2 en v0.2.31, le 24/12 à 21:42.
- B. Signature Windows v0.2.31, le 24/12 à 22:07.
