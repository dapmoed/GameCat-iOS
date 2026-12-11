/**
 Возраст и способности кота. Раздел дизайна 6.6.

 Порт `tests/core/abilities.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class AbilitiesTests: XCTestCase {
    /// Опыт, при котором кот становится указанного возраста.
    private func xp(for age: CatAge) -> Double {
        switch age {
        case .kitten: return 0
        case .teen: return CAT.xpThresholds.teen
        case .adult: return CAT.xpThresholds.adult
        case .senior: return CAT.xpThresholds.senior
        }
    }

    /// Партия в бою с заданным возрастом кота.
    private func fighter(withAge age: CatAge) -> GameState {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.xp = xp(for: age)
        updateAge(state)
        return state
    }

    // MARK: - Возраст кота

    /// Опыт ниже порога не меняет возраст.
    func test_опыт_ниже_порога_не_меняет_возраст() {
        XCTAssertEqual(ageForXp(CAT.xpThresholds.teen - 1), .kitten)
        XCTAssertEqual(ageForXp(0), .kitten)
    }

    /// Пороги опыта меняют возраст.
    func test_пороги_опыта_меняют_возраст() {
        XCTAssertEqual(ageForXp(CAT.xpThresholds.teen), .teen)
        XCTAssertEqual(ageForXp(CAT.xpThresholds.adult), .adult)
        XCTAssertEqual(ageForXp(CAT.xpThresholds.senior), .senior)
    }

    /// При смене возраста кот лечится на `CAT.stageHeal`.
    func test_при_смене_возраста_кот_лечится_на_stageHeal() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.health = 40
        state.cat.xp = CAT.xpThresholds.teen
        updateAge(state)
        XCTAssertEqual(state.cat.age, .teen)
        XCTAssertEqual(state.cat.health, 40 + CAT.stageHeal)
    }

    /// Лечение не превышает запас здоровья.
    func test_лечение_не_превышает_запас_здоровья() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.xp = CAT.xpThresholds.teen
        updateAge(state)
        XCTAssertEqual(state.cat.health, CAT.maxHealth)
    }

    /// Возраст растёт по мере накопления опыта.
    func test_возраст_растёт_по_мере_накопления_опыта() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.xp = CAT.xpThresholds.adult
        updateAge(state)
        XCTAssertEqual(state.cat.age, .adult)
        state.cat.xp = CAT.xpThresholds.senior
        updateAge(state)
        XCTAssertEqual(state.cat.age, .senior)
    }

    /// Способности накапливаются: у пожилого доступны все три.
    func test_способности_накапливаются_у_пожилого_доступны_все_три() {
        let state = fighter(withAge: .senior)
        XCTAssertTrue(hasAbility(state, .ball))
        XCTAssertTrue(hasAbility(state, .yell))
        XCTAssertTrue(hasAbility(state, .laser))
    }

    /// Котёнок не умеет ни одной способности.
    func test_котёнок_не_умеет_ни_одной_способности() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        XCTAssertFalse(hasAbility(state, .ball))
        XCTAssertFalse(hasAbility(state, .yell))
        XCTAssertFalse(hasAbility(state, .laser))
    }

    // MARK: - Крик

    /// Крик оглушает врагов в радиусе 170 на 3 с.
    func test_крик_оглушает_врагов_в_радиусе_на_три_секунды() {
        let state = fighter(withAge: .adult)
        let near = spawnEnemy(state, .mouse, SCREEN.catX + 100, SCREEN.catY)
        XCTAssertTrue(useYell(state))
        XCTAssertEqual(near.stunUntil, state.time + ABILITIES.yell.stunTime, accuracy: 1e-5)
    }

    /// Далёкие враги не оглушаются.
    func test_далёкие_враги_не_оглушаются() {
        let state = fighter(withAge: .adult)
        let far = spawnEnemy(state, .mouse, SCREEN.catX + 300, SCREEN.catY)
        _ = useYell(state)
        XCTAssertEqual(far.stunUntil, 0)
    }

    /// Оглушённый враг не ползёт и не кусает.
    func test_оглушённый_враг_не_ползёт_и_не_кусает() {
        let state = fighter(withAge: .adult)
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX + 20, SCREEN.catY)
        _ = useYell(state)
        let x = enemy.x
        let health = state.cat.health
        advance(state, 2)
        XCTAssertEqual(enemy.x, x, accuracy: 1e-5)
        XCTAssertEqual(state.cat.health, health)
    }

    /// После оглушения враг снова ползёт.
    func test_после_оглушения_враг_снова_ползёт() {
        let state = fighter(withAge: .adult)
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX + 200, SCREEN.catY)
        _ = useYell(state)
        let x = enemy.x
        advance(state, ABILITIES.yell.stunTime + 0.5)
        XCTAssertLessThan(enemy.x, x)
    }

    /// Крик перезаряжается 12 с.
    func test_крик_перезаряжается_двенадцать_секунд() {
        let state = fighter(withAge: .adult)
        XCTAssertTrue(useYell(state))
        XCTAssertFalse(canUseAbility(state, .yell))
        XCTAssertFalse(useYell(state))
        advance(state, ABILITIES.yell.cooldown - 0.1)
        XCTAssertFalse(canUseAbility(state, .yell))
        advance(state, 0.2)
        XCTAssertTrue(canUseAbility(state, .yell))
    }

    // MARK: - Бросок клубка

    /// Клубок не бросается по близкой цели.
    func test_клубок_не_бросается_по_близкой_цели() {
        let state = fighter(withAge: .teen)
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX + 100, SCREEN.catY)
        XCTAssertFalse(useBall(state, enemy.id))
        XCTAssertEqual(state.projectiles.count, 0)
    }

    /// Клубок не бросается по слишком далёкой цели.
    func test_клубок_не_бросается_по_слишком_далёкой_цели() {
        let state = fighter(withAge: .teen)
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX, SCREEN.catY - 460)
        XCTAssertFalse(useBall(state, enemy.id))
    }

    /// Клубок бросается по цели в нужной дистанции.
    func test_клубок_бросается_по_цели_в_нужной_дистанции() {
        let state = fighter(withAge: .teen)
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX, SCREEN.catY - 300)
        XCTAssertTrue(useBall(state, enemy.id))
        XCTAssertEqual(state.projectiles.count, 1)
    }

    /// Клубок летит со скоростью 900 px/с.
    func test_клубок_летит_со_скоростью_900() {
        let state = fighter(withAge: .teen)
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX, SCREEN.catY - 300)
        _ = useBall(state, enemy.id)
        let startX = state.projectiles[0].x
        let startY = state.projectiles[0].y
        advance(state, 0.1)
        let travelled = jsHypot(state.projectiles[0].x - startX, state.projectiles[0].y - startY)
        // За 0,1 с снаряд пролетает 90 px; больше — он уже попал в цель.
        XCTAssertGreaterThan(travelled, 60)
        XCTAssertLessThanOrEqual(travelled, ABILITIES.ball.speed * 0.1 + 1)
    }

    /// Клубок убивает обычного врага, но не даёт сытости и опыта.
    func test_клубок_убивает_обычного_врага_но_не_даёт_сытости_и_опыта() {
        let withBall = createGameState(seed: 1)
        withBall.phase = .fight
        let plain = createGameState(seed: 1)
        plain.phase = .fight
        for state in [withBall, plain] {
            state.cat.xp = CAT.xpThresholds.teen
            updateAge(state)
            _ = spawnEnemy(state, .mouse, SCREEN.catX, SCREEN.catY - 300)
        }
        _ = useBall(withBall, withBall.enemies[0].id)
        advance(withBall, 1)
        advance(plain, 1)

        XCTAssertEqual(withBall.enemies.count, 0)
        XCTAssertEqual(withBall.cat.xp, plain.cat.xp)
        XCTAssertEqual(withBall.cat.hunger, plain.cat.hunger, accuracy: 1e-5)
    }

    /// По крысе клубок считается одним попаданием.
    func test_по_крысе_клубок_считается_одним_попаданием() {
        let state = fighter(withAge: .teen)
        let rat = spawnEnemy(state, .rat, SCREEN.catX, SCREEN.catY - 300)
        _ = useBall(state, rat.id)
        advance(state, 1)
        XCTAssertEqual(rat.hp, 4)
        XCTAssertEqual(state.enemies.count, 1)
    }

    /// Клубок недоступен котёнку.
    func test_клубок_недоступен_котёнку() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX, SCREEN.catY - 300)
        XCTAssertFalse(useBall(state, enemy.id))
    }

    // MARK: - Лазер

    /// Лазер выжигает ближайшего ядовитого врага.
    func test_лазер_выжигает_ближайшего_ядовитого_врага() {
        let state = fighter(withAge: .senior)
        _ = spawnEnemy(state, .goldMouse, SCREEN.catX + 100, SCREEN.catY)
        let poison = spawnEnemy(state, .poisonMouse, SCREEN.catX + 200, SCREEN.catY)
        _ = useLaser(state)
        XCTAssertEqual(state.enemies.count, 1)
        XCTAssertNotEqual(state.enemies[0].id, poison.id)
    }

    /// Без ядовитых лазер выжигает самого быстрого.
    func test_без_ядовитых_лазер_выжигает_самого_быстрого() {
        let state = fighter(withAge: .senior)
        _ = spawnEnemy(state, .mouse, SCREEN.catX + 100, SCREEN.catY)
        let fast = spawnEnemy(state, .goldMouse, SCREEN.catX + 300, SCREEN.catY)
        _ = useLaser(state)
        XCTAssertEqual(state.enemies.count, 1)
        XCTAssertNotEqual(state.enemies[0].id, fast.id)
    }

    /// Лазер срабатывает раз в 5 с.
    func test_лазер_срабатывает_раз_в_пять_секунд() {
        let state = fighter(withAge: .senior)
        _ = spawnEnemy(state, .mouse, SCREEN.catX + 240, SCREEN.catY)
        _ = spawnEnemy(state, .mouse, SCREEN.catX + 260, SCREEN.catY)
        advance(state, 0.1)
        XCTAssertEqual(state.enemies.count, 1)
        advance(state, ABILITIES.laser.period - 0.3)
        XCTAssertEqual(state.enemies.count, 1)
        advance(state, 0.4)
        XCTAssertEqual(state.enemies.count, 0)
    }

    /// По крысе лазер считается одним попаданием.
    func test_по_крысе_лазер_считается_одним_попаданием() {
        let state = fighter(withAge: .senior)
        let rat = spawnEnemy(state, .rat, SCREEN.catX + 300, SCREEN.catY)
        _ = useLaser(state)
        XCTAssertEqual(rat.hp, 4)
        XCTAssertEqual(state.enemies.count, 1)
    }

    /// Лазер не даёт опыта и сытости.
    func test_лазер_не_даёт_опыта_и_сытости() {
        let state = fighter(withAge: .senior)
        _ = spawnEnemy(state, .poisonMouse, SCREEN.catX + 300, SCREEN.catY)
        _ = useLaser(state)
        XCTAssertEqual(state.cat.xp, CAT.xpThresholds.senior)
        XCTAssertEqual(state.cat.hunger, CAT.maxHunger)
        XCTAssertEqual(state.cat.health, CAT.maxHealth)
    }

    /// Лазер недоступен котёнку и взрослому.
    func test_лазер_недоступен_котёнку_и_взрослому() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, SCREEN.catX + 300, SCREEN.catY)
        XCTAssertFalse(useLaser(state))
        state.cat.xp = CAT.xpThresholds.adult
        updateAge(state)
        XCTAssertFalse(useLaser(state))
        XCTAssertEqual(enemy.hp, 1)
    }
}
