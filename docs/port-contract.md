# Контракт порта: правила именования в `GameCatCore`

Документ обязателен для всех портирующих модулей. Цель — чтобы порт читался
как оригинал и чтобы модули стыковались без правок друг друга.

## Общие правила

- Swift 6, язык `.v6`. Пакет `GameCatCore` не импортирует UIKit и SpriteKit.
- Числа — `Double`. Целые TS-числа тоже `Double`, кроме счётчиков и id.
- Строковые union-типы TS → `enum` со `String` raw value, `CaseIterable`,
  `Sendable`.
- Опциональные поля TS (`| null`) → `Optional` (не `nil`-обёртки).
- Отсутствующее свойство объекта (`healthMax?`) → `Optional`-поле.
- Русские комментарии из оригинала переносятся как есть, сокращаются только
  если файл уже большой.
- Порядок полей и функций сохраняется по исходному TS-файлу.

## Точность чисел

| TS | Swift |
|---|---|
| `Math.round(x)` | `floor(x + 0.5)` |
| `Math.floor(x)` | `x.rounded(.down)` |
| `Math.imul(a, b)` | `a &* b` (UInt32) |
| `x >>> 0` | `UInt32(truncatingIfNeeded: x)` |
| `Math.hypot(x, y)` | `jsHypot(x, y)` — формула V8, см. Д1 в `docs/decisions.md` |
| `Math.pow(x, y)` | `pow(x, y)` |
| `Math.abs` | `abs` |
| `Math.min/max` | `min`/`max` |
| `Number.isFinite(x)` | `x.isFinite` |
| `Math.floor(rand * n)` | `Int((rand * Double(n)).rounded(.down))` |

Генератор случайных чисел — mulberry32, состояние `UInt32`:

```swift
var s: UInt32 = ...
let t = s &+ 0x6d2b79f5
s = t
var x = t
x = (x ^ (x >> 15)) &* (x | 1)
x ^= x &+ ((x ^ (x >> 7)) &* (x | 61))
let value = Double((x ^ (x >> 14))) / 4294967296.0
```

## Конфигурация (`Sources/GameCatCore/Config/`)

Каждый TS-файл `src/config/*.ts` → Swift-файл в `Config/` с суффиксом
`Config`: SwiftPM не допускает одинаковых имён файлов в одном таргеле, а
конфигурация и ядро лежат в одном пакете (Д4 в `docs/decisions.md`).
Пространства имён — `public enum` со `public static let`:

| TS | Swift |
|---|---|
| `CAT` | `enum CAT` |
| `SCREEN`, `HUD` | `enum SCREEN`, `enum HUD` |
| `DIFFICULTIES`, `DIFFICULTY`, `DIFFICULTY_ORDER` | `enum DIFFICULTIES` (`static let all`, `static func def(_:)`) |
| `ENEMIES`, `ENEMY_KINDS` | `enum ENEMIES` (`static func def(_:) -> EnemyDef`) |
| `FINDS`, `ROOM_FINDS`, `FIND_SPOTS` | `enum FINDS` (`static let all`, `static func def(_:) -> FindDef?`) |
| `UPGRADES` | `enum UPGRADES` (`static let all`) |
| `WAVES` | `enum WAVES` (числа и функции) |
| `ABILITIES`, `ABILITY_KINDS`, `ABILITY_AGE` | `enum ABILITIES` |
| `EFFECTS` | `enum EFFECTS` |
| `SCORE`, `SCORE_LABELS` | `enum SCORE`, `enum SCORE_LABELS` |
| `ROOM_NAMES`, `ROOM_IDS` | `enum ROOM_NAMES` |
| `FURNITURE`, `FLOOR_PATTERN` | `enum FURNITURE`, `enum FLOOR_PATTERN` |
| `ITEMS`, `ORDINARY_ITEM` | `enum ITEMS` |

Структуры-таблицы: `EnemyDef`, `DifficultyDef`, `FindDef`, `UpgradeDef`,
`UpgradeEffect`, `FurnitureRect`, `FindSpot`, `FloorPattern`, `BuffDef`
(`kind`/`duration`/`strength`), `BiteDef` (`damage`/`every`), `StealDef`
(`hunger`/`every`), `PoisonDef` (`damage`/`duration`), `EatDef` (`hunger`/`xp`).

## Ядро (`Sources/GameCatCore/Core/`)

Каждый TS-файл `src/core/*.ts` → одноимённый Swift-файл в `Core/`.

- `GameState` — `public final class` с изменяемыми полями, ровно как в TS.
  Вложенные состояния — тоже `final class` (`CatState`, `EnemyState`,
  `WaveState`, `GameStats`, `ProjectileState`, `ItemState`).
- Функции-правила — свободные функции верхнего уровня:
  `public func advance(_ state: GameState, _ dt: Double)` и т. п.
  Имена совпадают с TS, порядок аргументов — тот же.
- Всё, что в TS было `Record<string, number>` — `[String: Int]` (уровни
  улучшений) или `[RoomId: Int]` (счётчики по комнатам).
- `Set<number>` → `Set<Int>`.
- Опциональный идентификатор врага (`number | null`) → `Int?`.

## Игровой слой (не в пакете)

`src/game/*` портируется в приложение (`GameCat/`), не в `GameCatCore`.
