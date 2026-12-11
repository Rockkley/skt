# NEON PUSH — скейт-аркада

Проект на **Godot 4.8**, вид сбоку, горизонтальная ориентация Android.

## Управление

| Действие | Клавиатура | Экран |
|---|---|---|
| Разгон | D / → | PUSH |
| Тормоз | A / ← | BRAKE |
| Ollie | Space / W / ↑ | OLLIE |
| Kickflip | J / Z в воздухе | KICKFLIP |
| Shove-it | K / X в воздухе | SHOVE-IT |
| Grind | L / C рядом с перилом в воздухе | GRIND |
| Manual | S / ↓ на земле | MANUAL |
| Перезапуск | R | — |

## Особенности

- CharacterBody2D: ускорение, торможение, гравитация, прыжки и приземления.
- Трюки с начислением очков и комбо за чистое приземление.
- Grind по перилам и ledge, manual на ровной поверхности.
- Уровень с лестницами, перилами, quarter-pipe, kicker, gap и бетонной чашей.
- Нарисованный SVG-скейтер с семью позами.
- Параллаксный городской задник, процедурные бетонные детали и 2D PointLight2D.

## Запуск в Godot

Откройте файл `project.godot` через Godot 4.8 и нажмите F6/F5.

## APK через GitHub Actions

Workflow `.github/workflows/android-apk.yml` автоматически собирает ARM64 debug APK при push в `main`. Результат доступен в GitHub → Actions → последний запуск → Artifacts → `NEON-PUSH-Android-APK`.

APK — тестовая debug-сборка, не предназначенная для публикации в Google Play.
