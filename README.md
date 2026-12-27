# GameCat для iOS

Игра про кота, который ищет спрятанные вещи и отбивается от врагов: iOS-версия
на Swift 6 и SpriteKit. Правила игры — в пакете `GameCatCore`, экранный слой —
в приложении `GameCat`.

## Как играть

На экране «Играть» начинается маршрут из выбранной комнаты. Внизу поля — 15 целей. Найденные вещи исчезают и зачёркиваются в списке. Нажмите на него, чтобы прочитать названия крупнее на паузе. Контур одной вещи появится через 12 секунд без находок, с «Чутьём» — через 9 или 6. Врагов можно атаковать, крыса необязательна для победы.

В первой главе кухня, кладовая и чердак. После победы открывается библиотека, за ней мастерская и оранжерея. Каждая глава — до 45 находок. Новая партия выбирает цели заново. Для кухни есть два рисунка. Прерванную партию можно продолжить с сохранённой точки.

[Все комнаты](docs/audit-2026-12-12/rooms.md) · [План исправлений](docs/audit-2026-12-12/plan.md) · [Эксперименты](docs/audit-2026-12-12/experiments.md)

## Что нужно

- Xcode 27.2 с SDK iOS 27 (симулятор iPhone 16 Pro и iPhone SE).
- Swift 6 (входит в Xcode) — ядро собирается и проверяется без Xcode.
- `xcodegen` — проект приложения генерируется из `project.yml`.
- Python 3 для ограничения времени запуска сценариев на симуляторе.

Активный каталог Xcode должен быть настроен на полную установку:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

Пока это не сделано, в командах сборки указывайте
`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Сборка и запуск

```bash
# Проект приложения
xcodegen generate
xcodebuild -scheme GameCat -destination 'platform=iOS Simulator,name=iPhone 16 Pro' build

# Ядро и тесты (без Xcode)
swift build
swift test
```

Запуск на симуляторе:

```bash
xcrun simctl boot 'iPhone 16 Pro' 2>/dev/null || true
xcodebuild -scheme GameCat -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -derivedDataPath .dd build
xcrun simctl install booted .dd/Build/Products/Debug-iphonesimulator/GameCat.app
xcrun simctl launch booted com.brikalov.gamecat
```

Снимок экрана:

```bash
xcrun simctl io booted screenshot /tmp/gamecat.png
```

## Установка на телефон

Идентификатор приложения — `com.brikalov.gamecat`, подпись — личная команда
`9Y5GPJPHJZ` (Personal Team). Проект подписывается автоматически, профиль
создаётся при первом запуске сборки для устройства.

```bash
# Собрать для телефона и поставить
xcodebuild -scheme GameCat \
  -destination 'id=<UDID-телефона>' \
  -derivedDataPath .dd-device \
  -allowProvisioningUpdates build
xcrun devicectl device install app --device <UDID-телефона> \
  .dd-device/Build/Products/Debug-iphoneos/GameCat.app
xcrun devicectl device process launch --device <UDID-телефона> com.brikalov.gamecat

# Узнать UDID телефона
xcrun devicectl list devices
```

Телефон должен быть в режиме разработчика (Настройки → Основные → Режим
разработчика) и доверенным для этого компьютера.

**Срок профиля.** Профиль Personal Team действует 7 дней с момента выдачи
([ограничения Apple](https://developer.apple.com/help/account/basics/about-your-developer-account)).
На новом Mac войдите в тот же Apple Account в настройках Xcode и проверьте
команду подписи в Signing & Capabilities. После истечения профиля повторите
сборку с `-allowProvisioningUpdates` и установку на iPhone по командам выше.
Если важен локальный прогресс, не удаляйте приложение перед обновлением.

## Структура

```
GameCat-iOS/
  Package.swift              пакет GameCatCore и его тесты
  project.yml                описание проекта приложения для xcodegen
  Sources/GameCatCore/
    Config/                  порт src/config: таблицы чисел
    Core/                    порт src/core: правила игры
  Tests/GameCatCoreTests/    golden-тест, тесты правил, баланс
  Fixtures/golden/runs.json  эталонные итоги партий из веб-ядра
  GameCat/
    App/                     точка входа
    Game/                    контроллер партии, события, эффекты, автопилот
    Scene/                   сцена SpriteKit, загрузчик картинок
    UI/                      шкалы, экраны, общие примитивы
    Render/                  отрисовка кадра
    Storage/                 настройки, рекорд, профиль
    Audio/                   проигрыватель звуков
    Resources/               арт-пакет и звуки
  docs/                      план, контракт порта, формат эталона, журнал решений,
                             архитектура приложения, отчёт о проверке на симуляторе
```

## Ядро и экранный слой

`GameCatCore` не импортирует UIKit и SpriteKit: в нём только правила. Поэтому
его можно проверять на macOS командой `swift test` и сравнивать с веб-версией.

Игровое поле рисует SpriteKit, меню и панель боя — UIKit. Поле игры — 540 × 960 логических точек, арт
нарисован на сетке 270 × 480 и растягивается вдвое, фильтр — ближайший сосед.

## Эталон и его обновление

Эталонные итоги партий лежат в `Fixtures/golden/runs.json`. Их снимает скрипт
веб-репозитория:

```bash
cd ../GameCat
/opt/homebrew/bin/node scripts/golden-export.mjs ../GameCat-iOS/Fixtures/golden/runs.json
```

Для боевых изменений iOS отдельно проверяются [ожидаемые отличия от веб-версии](docs/audit-2026-12-12/contact.md).
Формат файла описан в `docs/golden-format.md`. Если правила веб-версии
изменились, эталон перегенерируется, а расхождения разбираются по
`docs/decisions.md`.

## Ресурсы и их обновление

Комнаты и их маски собираются из [исходников иллюстраций](ArtSource/README.md) в `Sources/GameCatCore/Scenes`. Они упаковываются как ресурсы SwiftPM. Старый пакет нужен для совместимых сохранений и общих спрайтов.

Картинки лежат в `GameCat/Resources/art` (арт-пакет `art/redesign` из
веб-репозитория), звуки — в `GameCat/Resources/sounds` (WAV, 16 бит, 44,1 кГц).

Звуки печатаются из кода веб-версии:

```bash
cd ../GameCat
/opt/homebrew/bin/node scripts/sound-export.mjs ../GameCat-iOS/GameCat/Resources/sounds
```

Картинки обновляются копированием `art/redesign/sprites`, `art/redesign/rooms`
и `art/redesign/manifest.json` в `GameCat/Resources/art`. Манифест читается
приложением при запуске (`AssetLibrary`), поэтому новый спрайт подхватывается
без правок кода.

## Проверка на симуляторе

- `swift test` — ядро, golden-тест, тесты правил, баланс старта с комнат,
  сериализация состояния и полнота арт-пакета (включая тесты хранилища).
- Приложение на симуляторе: `xcodebuild ... build`, установка и запуск
  (см. «Сборка и запуск»).
- Сценарии: приложение проверяет само себя — нажатия идут через тот же путь,
  что и касание игрока после перевода координат. Скрипты собирают отдельную
  установку GameCat QA (`com.brikalov.gamecat.scenarios`, каталог `.dd-scenarios-Debug` или `.dd-scenarios-Release`).
  Флаг `-scenario` действует только в ней. Обычная установка остаётся на месте.
  Каждый тест начинает с пустого профиля, обычной сложности, звука и seed 1.
  Тест unlock проходит кухню и повторно запускает приложение с сохранённой
  кладовой. Отчёт `Documents/scenario-results.txt` содержит UUID запуска,
  имя сценария, seed и версию начальных данных. Снимки ждут подтверждения кадра.

```bash
bash scripts/scenarios.sh "iPhone 16 Pro"          # 9 сценариев, 10 запусков
bash scripts/scenarios.sh "iPhone SE (3rd generation)"
bash scripts/scenarios.sh "iPhone 16 Pro" chapters resources replay
GAMECAT_CONFIG=Release bash scripts/scenarios.sh "iPhone 16 Pro" benchmark
GAMECAT_SEED=2 bash scripts/scenarios.sh "iPhone 16 Pro" search
bash scripts/scenarios.sh "iPhone 16 Pro" lockedRoom unlock  # только проверки доступа
bash scripts/scenarios.sh "iPhone 16 Pro" layout restore  # HUD и восстановление после перезапуска
bash scripts/touches.sh "iPhone 16 Pro"              # системные нажатия XCUITest
bash scripts/screenshots.sh "iPhone 16 Pro"        # меню, бой, улучшение, победа, поражение
```

- Автопилот: приложение умеет играть само — тем же ботом, что и веб-версия.
  Он включается аргументом запуска `-autopilot` и нужен для UI-тестов.
- Зерно партии задаётся флагом `-seed N`: проверка повторяется.

Результаты проверок и сверка с веб-версией — в
`docs/simulator-checks.md`.


## Release на устройстве

`bash scripts/device-checks.sh "<UDID>"` собирает отдельный GameCat QA с фиолетовой иконкой, проверяет блокировку телефона, устанавливает сборку и запускает десять новых процессов, минуту меню, минуту боя, двадцать повторов, проверку ресурсов, воспроизведение и обе главы. Нужен подключённый разблокированный iPhone. Телефон должен оставаться доступен в течение прогона. Основная установка с бирюзовым значком и её профиль не используются. Метрики получены из интервалов между вызовами SpriteKit update и RSS процесса.
