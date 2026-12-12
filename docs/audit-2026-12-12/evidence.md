# Протокол проверки

[Реестр](issues.md) · [Отчёт](report.md) · [План](plan.md)

## Приложение

12.12.2026, исходники `1d37930`. Команда `swift test` завершила 258 XCTest без ошибок, включая GoldenRunsTests с 90 эталонными партиями. Изолированная копия из git archive, другой bundle ID, Debug, iOS Simulator 27.0. В копии расширен только сценарий lockedRoom, для установки изменён идентификатор в project.yml и сценарном скрипте. Сборка прошла для обеих целей. Тестовые приложения после проверки удалены. Не запускать исходный scenarios.sh на профиле, который нужно сохранить.

| Сценарий, seed 1 | iPhone 16 Pro | iPhone SE 3 | Особенность |
|---|---|---|---|
| menu | OK | OK | Выбор кухни, звук и сложность |
| pause | OK | OK | Проверка фазы, без сравнения времени |
| profile | OK | OK | Медали добавлены сценарием |
| lockedRoom с дополнительными касаниями | FAIL | FAIL | Выбран и запущен attic на пустом профиле |
| fullGame | OK | OK | won, 10,6 игровых секунд, 45 вещей, 2 убийства, 2870 очков |
| restart | OK | OK | Повтор после победы |
| defeat | OK | OK | Поражение принудительное, повтор |

Для G01 в начало массива действий `case .lockedRoom` в GameCat/Game/ScenarioRunner.swift перед штатными проверками добавлены действия ниже. Исходная проверка стартовой комнаты после них обнаружила ошибку. Координаты логические. Путь проходит через GameScene.tap и обработчик панели, преобразование физического касания не проверяется.

```swift
.wait(0.5),
.tap(x: 425, y: 299),
.wait(0.2),
.note("after locked tap", { "\($0.startRoom)" }),
.tap(x: 270, y: 826),
.wait(0.3),
.note("real room", { "\($0.state.wave.room)" }),
```

Выдержка, одинаковая на обоих устройствах

```text
OK: after locked tap: attic
OK: real room: attic
OK: кухня открыта
FAIL: стартовая комната открыта
```

Для визуальной проверки использованы [меню SE](../screenshots/iPhone-SE-3rd-generation-menu.png), [бой SE](../screenshots/iPhone-SE-3rd-generation-battle.png), [выбор](../screenshots/iPhone-SE-3rd-generation-upgrade.png), [победа](../screenshots/iPhone-SE-3rd-generation-victory.png), [поражение](../screenshots/iPhone-SE-3rd-generation-defeat.png) из репозитория и [новый кадр Pro](pro-battle.png) из прогона restart. На Pro кот закрывает часть сообщения о молоке. На SE совпадают подписи салфетки и песочных часов. Первый экран SE снят ранее с открытыми комнатами.

## Эксперимент с темпом и проверки границ

Из корня проекта в zsh выполнить команды ниже. Они извлекают второй блок Swift из этого документа во временный каталог. Используется непосредственно код ядра, без подмены игрового приложения.

```bash
D=$(mktemp -d)
awk '/^```swift$/{n++;next} /^```$/{if(n==2)exit} n==2' docs/audit-2026-12-12/evidence.md > "$D/main.swift"
swiftc -O -whole-module-optimization Sources/GameCatCore/*/*.swift "$D/main.swift" -o "$D/audit" && "$D/audit"
```

На каждом из 100 seed от 1 до 100 для каждой комбинации старт с кухни без постоянных улучшений. Каждые N шагов боя проверяется центр первой оставшейся вещи. Если targetAt возвращает врага, действие пропускается. Выбирается первая карточка, время на решение не тратится. Лазер автоматический. Лимит 300 игровых секунд. Это заведомо точный поиск по известным позициям. Дополнительные примеры после цикла создают граничные состояния напрямую, их частота в реальных партиях неизвестна.

```swift
import Foundation

for difficulty in [DifficultyId.easy, .normal, .hard] {
  for delay in [30, 60, 120, 240] {
    var wins = 0
    var living = 0
    var hits = 0
    var kills = 0
    var senior = 0
    var times = [Double]()
    for seed in 1...100 {
      let s = createGameState(seed: UInt32(seed), difficulty: difficulty)
      startRoomWithAge(s, .kitchen)
      var wait = delay
      for _ in 0..<18000 {
        if s.phase == .won || s.phase == .lost { break }
        if s.phase == .upgrade {
          _ = chooseRoomUpgrade(s, s.roomOffer[0])
          wait = delay
        }
        step(s, STEP)
        if s.phase == .fight {
          wait -= 1
          if wait == 0 {
            wait = delay
            let i = s.items[0]
            if case .item(let id) = targetAt(s, i.x, i.y) { _ = applyItem(s, id) }
          }
        }
      }
      if s.phase == .won {
        wins += 1
        times.append(s.time)
      }
      if bossAlive(s) && s.phase == .won { living += 1 }
      if s.stats.damageTaken > 0 { hits += 1 }
      if s.cat.age == .senior { senior += 1 }
      kills += s.stats.kills
    }
    print(
      difficulty, delay, wins, living, hits, kills, senior,
      times.sorted().dropFirst(times.count / 2).first ?? 0)
  }
}
let s = createGameState(seed: 1, difficulty: .normal)
startRoomWithAge(s, .kitchen)
advance(s, 2)
print("sense", hintInterval(s))
for _ in 1...5 {
  applyUpgrade(s, "sense")
  print(hintInterval(s))
}
s.cat.health = 0.4
setDifficulty(s, .hard)
print("hp after switch", s.cat.health)
print(
  "sim", runGame(seed: 1, maxSeconds: 0, permanentUpgrades: ["health": 3, "stomach": 3]).health)
for _ in 1...3 { applyUpgrade(s, "health") }
print("hp max hard", s.cat.maxHealth)
let q = createGameState(seed: 1, difficulty: .normal)
startRoomWithAge(q, .kitchen)
q.phase = .fight
q.cat.x = 50
let e = spawnEnemy(q, .mouse, 270, 480)
e.biteTimer = 0
updateEnemies(q, STEP)
print("remote hp", q.cat.health)
q.cat.hunger = 1
feedCat(q, -8)
print("food", q.cat.hunger)
q.cat.health = 1
q.cat.xp = 449
let p = spawnEnemy(q, .poisonMouse, 270, 480)
q.cat.lungePhase = .bite
q.cat.currentTarget = p.id
q.cat.biteTimer = 0
step(q, STEP)
print("poison after bite", q.cat.health, q.phase, q.cat.age, q.stats.poisonEaten)
let a = createGameState(seed: 1, difficulty: .normal)
for _ in 1...3 {
  applyUpgrade(a, "health")
  applyUpgrade(a, "stomach")
}
startRoomWithAge(a, .kitchen)
print("app path", a.cat.health, a.cat.hunger)
let b = createGameState(seed: 1, difficulty: .normal)
startRoomWithAge(b, .attic)
advance(b, 2)
for i in b.items { _ = applyItem(b, i.id) }
print(b.phase, b.stats.itemsUsed, roomProgress(b).totalInRun, bossAlive(b))

```

Первые 12 строк содержат сложность, шаги между действиями, победы, победы при живой крысе, партии с уроном, сумму убийств, число партий со старшим котом и верхнюю медиану секунд победы (0 при отсутствии побед). Далее идут отдельные проверки.

```text
easy 30 100 100 53 248 100 26.999999999999748
easy 60 100 100 100 346 100 49.49999999999847
easy 120 0 0 100 65 24 0
easy 240 0 0 100 0 0 0
normal 30 100 100 70 248 100 26.999999999999748
normal 60 93 93 100 337 97 49.49999999999847
normal 120 0 0 100 0 0 0
normal 240 0 0 100 0 0 0
hard 30 100 100 80 248 100 26.999999999999748
hard 60 24 24 100 134 40 49.49999999999847
hard 120 0 0 100 0 0 0
hard 240 0 0 100 0 0 0
sense 12.0
9.0
6.0
6.0
6.0
6.0
hp after switch 0.0
sim 100.0
hp max hard 140.0
remote hp 95.0
food -7.0
poison after bite 30.0 fight teen 1
app path 160.0 160.0
won 15 45 true
```
