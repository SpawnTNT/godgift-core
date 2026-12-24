# Gestes d'Arthur

Connecté à GitHub. Rien de secret sur cette page.

## C. Mise à jour automatique : À FAIRE, une fois par serveur

Après ce geste, les serveurs se mettent à jour seuls, dès qu'une version **signée par vous** est annoncée sur angedeleau.com. Le phare passe en v0.2.31 au premier passage.

1. Ouvrez [cette page](https://github.com/SpawnTNT/serveur/actions/workflows/poser.yml), touchez **Run workflow**.
2. Serveur : **aede-ia**. Empreinte, à copier :

```
6eab597d5b5ac5f926dbc95aef6d96d6504593606a2435a30e86049c18bea54d
```

3. Touchez le bouton vert **Run workflow**.
4. Recommencez avec le serveur **citadelle-2** et la même empreinte.

À voir ensuite : le phare en v0.2.31 dans le [cockpit](https://spawntnt.github.io/godgift-core/), environ 10 minutes plus tard.

Arrêt : `systemctl disable --now aede-maj-auto.timer`

## Déjà fait

- A. Citadelle-2 en v0.2.31, le 24/12 à 21:42.
- B. Signature Windows v0.2.31, le 24/12 à 22:07.
