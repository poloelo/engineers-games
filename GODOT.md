# GODOT.md : ce qu'il faut savoir sur Godot 4.8 pour ce projet

Vérifié le 29/12/2026 dans la doc et le code source de la version 4.8-stable.
En cas de doute sur une API, vérifier dans la doc 4.8, pas de mémoire.

## Limites de Jolt à connaître

Réglages sous `physics/jolt_physics_3d/`.

| Réglage | Défaut | Conséquence pour nous |
|---|---|---|
| `simulation/penetration_slop` | 0,02 m | Un mouvement de quelques mm est invisible pour les contacts. À calculer dans `sim/`. |
| `simulation/speculative_contact_distance` | 0,02 m | Même remarque. |
| `simulation/bounce_velocity_threshold` | 1 m/s | Pas de rebond en dessous. |
| `limits/max_angular_velocity` | 2700 °/s = 450 tr/min | Un moteur ou une roue rapide est bridé sans prévenir. |
| `limits/max_linear_velocity` | 500 m/s | Bloque les fusées. |
| `limits/max_bodies` | 10240 | Souder les pièces fixes en un seul corps. |

- Ne pas changer ces réglages sans une tâche qui le demande et un test qui le justifie.
- `get_contact_impulse()` est une estimation, fausse dès qu'un corps en touche plusieurs. Ne pas s'en servir pour mesurer ou casser une pièce.
- Les limites souples des joints (softness, damping, restitution, bias selon le joint) ne sont pas gérées. Ressorts et amortisseurs : dans `sim/`.

## Répartition

- Jolt : chutes, chocs, objets portés, châssis, roues au sol.
- `sim/` : gaz, chaleur, pistons, vilebrequins, engrenages, circuits, petits mouvements précis.

## API utiles

- `PhysicsDirectSpaceState3D.intersect_ray_into()` et les autres `*_into` (4.8) : réutilisent un objet résultat. Pour les capteurs et radars qui interrogent souvent.
- `RigidBody3D.get_velocity_at_position()` (4.8) : vitesse d'un point du corps. Pour la traînée de l'air et les roues.
- `PhysicsDirectBodyState3D.apply_force(force, position)` : appliquer une force calculée par `sim/`.
- `Trail3D` (4.8) : traces de pneus, fumée de réacteur. Dans `vue/` seulement.

## Grandes distances

`Vector3` est en 32 bits. En vue à la première personne, viser moins de 4 km de l'origine.
Solution prévue : positions en 64 bits dans `sim/`, et recentrage du monde autour du joueur.

## Modifier le moteur, dans l'ordre

1. Un réglage du projet.
2. Du code dans `sim/`, en GDScript.
3. Une extension C++ (GDExtension), si une mesure montre que GDScript est trop lent.
4. Recompiler Godot, par exemple avec `precision=double`. Dernier recours, avec l'accord de Paul.
