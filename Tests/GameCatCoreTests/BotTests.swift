/**
 Бот: три стратегии. Раздел дизайна 9.

 Порт `tests/core/bot.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class BotTests: XCTestCase {
    /// Действие бота на вещь.
    private func itemAction(_ actions: [BotAction]) -> BotAction? {
        actions.first { if case .item = $0 { return true } else { return false } }
    }

    /// Действия бота на врагов.
    private func targetActions(_ actions: [BotAction]) -> [BotAction] {
        actions.filter { if case .target = $0 { return true } else { return false } }
    }

    /// В пустой комнате бот не паникует.
    func test_в_пустой_комнате_бот_не_паникует() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        XCTAssertNil(botInput(state, .careful))
    }

    /// Бот выбирает ближайшего врага.
    func test_бот_выбирает_ближайшего_врага() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        _ = spawnEnemy(state, .mouse, SCREEN.catX + 300, SCREEN.catY)
        let near = spawnEnemy(state, .mouse, SCREEN.catX + 50, SCREEN.catY)
        let action = botInput(state, .careful)
        XCTAssertEqual(action, .target(enemyId: near.id))
    }

    /// Бот ставит в очередь несколько целей.
    func test_бот_ставит_в_очередь_несколько_целей() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        for i in 0..<5 {
            _ = spawnEnemy(state, .mouse, SCREEN.catX + 40 + Double(i) * 10, SCREEN.catY)
        }
        let actions = botActions(state, .careful)
        XCTAssertGreaterThan(targetActions(actions).count, 1)
    }

    /// Осторожный бот не ест ядовитых, пока есть обычные.
    func test_осторожный_бот_не_ест_ядовитых_пока_есть_обычные() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        _ = spawnEnemy(state, .poisonMouse, SCREEN.catX + 30, SCREEN.catY)
        let mouse = spawnEnemy(state, .mouse, SCREEN.catX + 60, SCREEN.catY)
        let action = botInput(state, .careful)
        XCTAssertEqual(action, .target(enemyId: mouse.id))
    }

    /// Осторожный бот проверяет ближайшую находку без знания награды.
    func test_осторожный_бот_проверяет_ближайшую_находку_без_знания_награды() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.hunger = 20
        state.items = [
            ItemState(id: 98, kind: "kitchen-spoon", room: .kitchen, x: 100, y: 480),
            ItemState(id: 99, kind: "kitchen-fish", room: .kitchen, x: 55, y: 480),
        ]
        XCTAssertEqual(botInput(state, .careful), .item(itemId: 98))
    }

    /// Человекоподобный бот проверяет декор только один раз.
    func test_человекоподобный_бот_проверяет_декор_только_один_раз() {
        let state = createGameState(seed: 7)
        state.phase = .fight
        state.cat.hunger = 20
        state.items = [
            ItemState(id: 98, kind: "kitchen-spoon", room: .kitchen, x: 100, y: 480),
            ItemState(id: 99, kind: "kitchen-fish", room: .kitchen, x: 55, y: 480),
        ]
        let first = itemAction(botActions(state, .human, 3))
        XCTAssertEqual(first, .item(itemId: 98))
        state.rng = 7
        let after = itemAction(botActions(state, .human, 3, Set([98])))
        XCTAssertEqual(after, .item(itemId: 99))
    }

    /// Пассивный бот оставляет вещи на месте.
    func test_пассивный_бот_оставляет_вещи_на_месте() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.hunger = 20
        state.items = [
            ItemState(id: 99, kind: "kitchen-spoon", room: .kitchen, x: 55, y: 480),
        ]
        XCTAssertNil(botInput(state, .passive))
    }

    /// Бот выбирает улучшение, когда волна пройдена.
    func test_бот_выбирает_улучшение_когда_волна_пройдена() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        state.phase = .fight
        for item in state.items { _ = applyItem(state, item.id) }
        let action = botInput(state, .careful)
        if case .upgrade = action {
            // Ожидаем: действие — выбор улучшения.
        } else {
            XCTFail("Ожидалось действие выбора улучшения, получено: \(String(describing: action))")
        }
    }

    /// Решение бота зависит от зерна партии.
    func test_решение_бота_зависит_от_зерна_партии() {
        let first = createGameState(seed: 42)
        let second = createGameState(seed: 42)
        startWave(first, 1)
        startWave(second, 1)
        _ = spawnEnemy(first, .mouse, 100, 100)
        _ = spawnEnemy(second, .mouse, 100, 100)
        XCTAssertEqual(botInput(first, .careful), botInput(second, .careful))
    }

    /// Бот не выбирает врага, который уже в очереди.
    func test_бот_не_выбирает_врага_который_уже_в_очереди() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX + 50, SCREEN.catY)
        state.cat.targetQueue.append(enemy.id)
        let actions = botActions(state, .careful)
        let queued = targetActions(actions).contains { action in
            if case .target(let enemyId) = action { return enemyId == enemy.id }
            return false
        }
        XCTAssertFalse(queued)
    }
}
