/**
 Улучшения между волнами. Раздел дизайна 6.7.

 Порт `tests/core/upgrades.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class UpgradesTests: XCTestCase {
    /// Партия в бою.
    private func fighter() -> GameState {
        let state = createGameState(seed: 1)
        state.phase = .fight
        return state
    }

    /// Предлагаются три разных улучшения.
    func test_предлагаются_три_разных_улучшения() {
        let state = fighter()
        let offer = offerUpgrades(state)
        XCTAssertEqual(offer.count, 3)
        XCTAssertEqual(Set(offer.map(\.id)).count, 3)
    }

    /// Предложение зависит от зерна партии.
    func test_предложение_зависит_от_зерна_партии() {
        let first = offerUpgrades(createGameState(seed: 7)).map(\.id)
        let second = offerUpgrades(createGameState(seed: 7)).map(\.id)
        XCTAssertEqual(first, second)
    }

    /// Недоступные по возрасту не предлагаются.
    func test_недоступные_по_возрасту_не_предлагаются() {
        let state = fighter()
        let ids = availableUpgrades(state).map(\.id)
        XCTAssertFalse(ids.contains("accuracy"))
        XCTAssertFalse(ids.contains("voice"))
        XCTAssertFalse(ids.contains("laser"))
    }

    /// Улучшения по возрасту открываются вместе с ним.
    func test_улучшения_по_возрасту_открываются_вместе_с_ним() {
        let state = fighter()
        state.cat.age = .teen
        XCTAssertTrue(availableUpgrades(state).map(\.id).contains("accuracy"))
        XCTAssertFalse(availableUpgrades(state).map(\.id).contains("voice"))
        state.cat.age = .adult
        XCTAssertTrue(availableUpgrades(state).map(\.id).contains("voice"))
        state.cat.age = .senior
        XCTAssertTrue(availableUpgrades(state).map(\.id).contains("laser"))
    }

    /// Взятые до максимума не предлагаются.
    func test_взятые_до_максимума_не_предлагаются() {
        let state = fighter()
        for _ in 0..<5 { applyUpgrade(state, "health") }
        XCTAssertEqual(upgradeLevel(state, "health"), 5)
        XCTAssertFalse(availableUpgrades(state).map(\.id).contains("health"))
    }

    /// Уровень не превышает максимум.
    func test_уровень_не_превышает_максимум() {
        let state = fighter()
        for _ in 0..<8 { applyUpgrade(state, "health") }
        XCTAssertEqual(upgradeLevel(state, "health"), 5)
    }

    /// «Крепкое здоровье» добавляет запас и здоровье.
    func test_крепкое_здоровье_добавляет_запас_и_здоровье() {
        let state = fighter()
        state.cat.health = 50
        applyUpgrade(state, "health")
        XCTAssertEqual(state.cat.maxHealth, CAT.maxHealth + 20)
        XCTAssertEqual(state.cat.health, 70)
    }

    /// «Большой желудок» добавляет запас и сытость.
    func test_большой_желудок_добавляет_запас_и_сытость() {
        let state = fighter()
        state.cat.hunger = 50
        applyUpgrade(state, "stomach")
        XCTAssertEqual(state.cat.maxHunger, CAT.maxHunger + 20)
        XCTAssertEqual(state.cat.hunger, 70)
    }

    /// «Быстрые лапы» умножают скорость броска на 1,15 за уровень.
    func test_быстрые_лапы_умножают_скорость_броска() {
        let state = fighter()
        XCTAssertEqual(effectiveLungeSpeed(state), CAT.lungeSpeed, accuracy: 1e-6)
        applyUpgrade(state, "paws")
        XCTAssertEqual(effectiveLungeSpeed(state), CAT.lungeSpeed * 1.15, accuracy: 1e-6)
        applyUpgrade(state, "paws")
        XCTAssertEqual(
            effectiveLungeSpeed(state),
            CAT.lungeSpeed * 1.15 * 1.15,
            accuracy: 1e-6
        )
    }

    /// «Толстая шкура» снижает урон от укуса на 12 % за уровень.
    func test_толстая_шкура_снижает_урон_от_укуса() {
        let state = fighter()
        XCTAssertEqual(effectiveBiteDamage(state, 10), 10, accuracy: 1e-6)
        applyUpgrade(state, "hide")
        XCTAssertEqual(effectiveBiteDamage(state, 10), 8.8, accuracy: 1e-6)
    }

    /// «Толстая шкура» действительно слабее кусает.
    func test_толстая_шкура_действительно_слабее_кусает() throws {
        let bite = try XCTUnwrap(ENEMIES.mouse.bite)
        let state = fighter()
        applyUpgrade(state, "hide")
        _ = spawnEnemy(state, .mouse, SCREEN.catX, SCREEN.catY)
        let health = state.cat.health
        advance(state, 1.1)
        XCTAssertEqual(state.cat.health, health - bite.damage * 0.88, accuracy: 1e-5)
    }

    /// «Крепкий желудок» слабее яд и короче отравление.
    func test_крепкий_желудок_слабее_яд_и_короче_отравление() {
        let state = fighter()
        applyUpgrade(state, "gut")
        XCTAssertEqual(effectivePoisonDamage(state, 15), 12, accuracy: 1e-6)
        XCTAssertEqual(effectivePoisonDuration(state, 6), 5)

        let enemy = spawnEnemy(state, .poisonMouse, 100, 100)
        eatEnemy(state, enemy)
        XCTAssertEqual(state.cat.health, CAT.maxHealth - 12)
        XCTAssertEqual(state.cat.poisonUntil, state.time + 5, accuracy: 1e-5)
    }

    /// «Чутьё» сокращает интервал подсказки.
    func test_чутьё_сокращает_интервал_подсказки() {
        let state = fighter()
        XCTAssertEqual(hintInterval(state), 12)
        applyUpgrade(state, "sense")
        XCTAssertEqual(hintInterval(state), 9)
    }

    /// «Удача» повышает долю врагов с баффами.
    func test_удача_повышает_долю_врагов_с_баффами() {
        let state = fighter()
        XCTAssertEqual(effectiveBuffShare(state), WAVES.buffShare, accuracy: 1e-6)
        applyUpgrade(state, "luck")
        XCTAssertEqual(effectiveBuffShare(state), WAVES.buffShare + 0.25, accuracy: 1e-6)
    }

    /// «Меткость» увеличивает дальность броска клубка.
    func test_меткость_увеличивает_дальность_броска_клубка() {
        let state = fighter()
        XCTAssertEqual(effectiveBallRange(state), ABILITIES.ball.maxRange, accuracy: 1e-6)
        applyUpgrade(state, "accuracy")
        XCTAssertEqual(
            effectiveBallRange(state),
            ABILITIES.ball.maxRange * 1.15,
            accuracy: 1e-6
        )
    }

    /// «Громкий голос» расширяет крик и сокращает перезарядку.
    func test_громкий_голос_расширяет_крик_и_сокращает_перезарядку() {
        let state = fighter()
        XCTAssertEqual(effectiveYellRadius(state), ABILITIES.yell.radius, accuracy: 1e-6)
        XCTAssertEqual(effectiveYellCooldown(state), ABILITIES.yell.cooldown)
        applyUpgrade(state, "voice")
        XCTAssertEqual(effectiveYellRadius(state), ABILITIES.yell.radius * 1.2, accuracy: 1e-6)
        XCTAssertEqual(effectiveYellCooldown(state), ABILITIES.yell.cooldown - 1)
    }

    /// «Лазерный взгляд» сокращает перезарядку лазера.
    func test_лазерный_взгляд_сокращает_перезарядку_лазера() {
        let state = fighter()
        XCTAssertEqual(effectiveLaserPeriod(state), ABILITIES.laser.period)
        applyUpgrade(state, "laser")
        XCTAssertEqual(effectiveLaserPeriod(state), ABILITIES.laser.period - 0.5)
    }

    /// Каждое улучшение имеет эффект и максимум пять уровней.
    func test_каждое_улучшение_имеет_эффект_и_максимум_пять_уровней() {
        for upgrade in UPGRADES.all {
            let effect = upgrade.effect
            let hasEffect =
                effect.healthMax != nil || effect.healthNow != nil
                || effect.hungerMax != nil || effect.hungerNow != nil
                || effect.lungeSpeedMul != nil || effect.biteDamageMul != nil
                || effect.poisonDamageMul != nil || effect.poisonDuration != nil
                || effect.hintIntervalReduction != nil || effect.buffShare != nil
                || effect.ballRangeMul != nil || effect.yellRadiusMul != nil
                || effect.yellCooldown != nil || effect.laserPeriod != nil
            XCTAssertTrue(hasEffect, "У улучшения \(upgrade.id) нет эффекта")
            XCTAssertEqual(upgrade.maxLevel, upgrade.id == "sense" ? 2 : 5)
        }
    }
}
