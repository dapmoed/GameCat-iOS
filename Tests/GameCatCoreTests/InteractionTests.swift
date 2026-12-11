/**
 Общее правило приоритета видимой цели для игрока и бота.

 Порт `tests/core/interaction.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class InteractionTests: XCTestCase {
    /// Правила игрока и бота учитывают порядок врага и мебели.
    func test_правила_игрока_и_бота_учитывают_порядок_врага_и_мебели() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        updateWaves(state, 2)
        let item = state.items[0]
        let enemy = spawnEnemy(state, .mouse, item.x, item.y)
        XCTAssertEqual(targetAt(state, item.x, item.y), .item(id: item.id))
        state.cat.x = item.x
        state.cat.y = item.y
        XCTAssertEqual(targetAt(state, item.x, item.y), .enemy(id: enemy.id))
    }
}
