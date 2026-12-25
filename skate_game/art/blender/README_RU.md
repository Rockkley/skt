# Blender production art pipeline — NEON PUSH

Каталог содержит воспроизводимый исходник Blender и автоматический экспорт игровых моделей. Blender запускается в headless-режиме в GitHub Actions на Blender 5.2.5 LTS.

## Локальный запуск

Из корня репозитория:

~~~bash
blender --background --factory-startup --python skate_game/art/blender/build_neon_push_assets.py -- --output-root skate_game
python3 skate_game/art/blender/validate_blender_assets.py skate_game
~~~

Команда создаёт:
- skate_game/art/NEON_PUSH_ArtSource.blend — редактируемую сцену;
- assets/skateboarder.glb — skinned-персонажа и humanoid-скелет;
- assets/skateboard.glb — деку, гриптейп, графику, траки, оси, колёса и ступицы;
- assets/kenney_mini_skate/Models/GLB format/character-skate-boy.glb — источник авторских skate-клипов с семью управляющими костями;
- assets/animations/kinemiq/GLB/Move_get_up_from_the_ground.glb — источник восстановления с 22 костями;
- assets/environment/*.glb — отдельные игровые пропы, препятствия и четыре объёмных варианта городских зданий.

## Анимации

Skate animation source экспортирует: idle, skate-stand, skate, drive, skate-air, skate-grab, jump, fall, crouch, ollie, kickflip, heelflip, pop-shove-it, boardslide.

Клипы — авторские процедурно поставленные ключевые позы, созданные Blender-скриптом. Это не motion capture и не замена финальному ручному polish-pass. Они создают настоящую библиотеку анимаций на скелете с воспроизводимыми таймингами и ретаргетом. Вращение деки остаётся синхронизировано с игровым контроллером, а не подменяет его физику.

## Интеграция с Godot

Имена и пути основных GLB совпадают с загрузчиками в scripts/skater_3d.gd. Recovery-bridge дополнен поддержкой анимаций, экспортированных как кости Skeleton3D; старый node-based путь оставлен как fallback.

Валидация разбирает GLB v2 JSON chunks стандартной библиотекой Python и проверяет меши, skin, имена костей и обязательные клипы до того, как результаты коммитятся в ветку.

## Файлы

- build_neon_push_assets.py — моделирование, риггинг, анимации и экспорт.
- validate_blender_assets.py — CI smoke test артефактов.
- NEON_PUSH_ArtSource.blend — генерируемая редактируемая сцена Blender.
- asset_manifest.json — индекс путей, клипов, костей и размеров.
