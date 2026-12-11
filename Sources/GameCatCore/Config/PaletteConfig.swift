/**
 Цвета игры. Раздел дизайна 6.3, 6.5, 10.

 Палитра пакета редизайна `art/redesign/`: тёплая и домашняя. Интерфейс,
 подписи и эффекты держатся той же гаммы, что и комнаты, поэтому картинка
 читается как одно целое.

 Правило: насыщенный цвет — только у объекта, который игрок должен ткнуть.
 Пол, мебель и декор держатся в двух-трёх низких тонах.

 Цвета хранятся строками `#rrggbb`: пакет ядра не знает про UIKit и SpriteKit.
 */

/// Цвета кота.
public struct CatPalette: Sendable {
    /// Рыжий в полоску.
    public let fur: String
    public let stripe: String
    public let belly: String
    /// Серая морда пожилого кота.
    public let muzzle: String
    public let nose: String
    public let eye: String
    public let pupil: String

    public init(fur: String, stripe: String, belly: String, muzzle: String, nose: String, eye: String, pupil: String) {
        self.fur = fur
        self.stripe = stripe
        self.belly = belly
        self.muzzle = muzzle
        self.nose = nose
        self.eye = eye
        self.pupil = pupil
    }
}

/// Цвета врагов: серый и рыжий съедобные, зелёные ядовитые, светящиеся с баффом.
public struct EnemyPalette: Sendable {
    public let mouse: String
    public let cockroach: String
    public let poison: String
    public let boost: String
    public let full: String
    public let gold: String
    public let rat: String

    public init(mouse: String, cockroach: String, poison: String, boost: String, full: String, gold: String, rat: String) {
        self.mouse = mouse
        self.cockroach = cockroach
        self.poison = poison
        self.boost = boost
        self.full = full
        self.gold = gold
        self.rat = rat
    }
}

/// Значки поверх врага: череп, молния, свечение.
public struct BadgePalette: Sendable {
    public let skull: String
    public let bolt: String
    public let glow: String

    public init(skull: String, bolt: String, glow: String) {
        self.skull = skull
        self.bolt = bolt
        self.glow = glow
    }
}

/// Цвета одной комнаты: пол, узор, линии, стена и обстановка.
public struct RoomPalette: Sendable {
    /// Основной цвет пола.
    public let floor: String
    /// Чередование пола для узора.
    public let floorAlt: String
    /// Линии узора и плинтус.
    public let line: String
    /// Стыки плиток и досок.
    public let grout: String
    /// Стена и обстановка по краям.
    public let wall: String
    /// Тень стены.
    public let wallShade: String
    /// Мебель.
    public let furniture: String
    /// Тень мебели.
    public let furnitureShade: String
    /// Светлая кромка мебели.
    public let furnitureLight: String
    /// Металл: раковина, бочка.
    public let metal: String
    /// Техника и банки.
    public let appliance: String
    /// Тень техники.
    public let applianceShade: String
    /// Обманки: пятна, крошки, тени.
    public let decoy: String
    /// Тень обманки.
    public let decoyDark: String
    /// Светлая часть предмета.
    public let itemLight: String
    /// Основной цвет предмета.
    public let itemMid: String
    /// Тень предмета.
    public let itemDark: String
    /// Затемнение по краям комнаты.
    public let shadow: String

    public init(
        floor: String,
        floorAlt: String,
        line: String,
        grout: String,
        wall: String,
        wallShade: String,
        furniture: String,
        furnitureShade: String,
        furnitureLight: String,
        metal: String,
        appliance: String,
        applianceShade: String,
        decoy: String,
        decoyDark: String,
        itemLight: String,
        itemMid: String,
        itemDark: String,
        shadow: String
    ) {
        self.floor = floor
        self.floorAlt = floorAlt
        self.line = line
        self.grout = grout
        self.wall = wall
        self.wallShade = wallShade
        self.furniture = furniture
        self.furnitureShade = furnitureShade
        self.furnitureLight = furnitureLight
        self.metal = metal
        self.appliance = appliance
        self.applianceShade = applianceShade
        self.decoy = decoy
        self.decoyDark = decoyDark
        self.itemLight = itemLight
        self.itemMid = itemMid
        self.itemDark = itemDark
        self.shadow = shadow
    }
}

/// Цвета бликов предметов.
public struct ItemsPalette: Sendable {
    /// Блик скрытого предмета.
    public let glint: String

    public init(glint: String) {
        self.glint = glint
    }
}

/// Цвета интерфейса: полоски состояний, подпись и панель.
public struct HudPalette: Sendable {
    public let health: String
    public let hunger: String
    public let xp: String
    public let text: String
    public let panel: String

    public init(health: String, hunger: String, xp: String, text: String, panel: String) {
        self.health = health
        self.hunger = hunger
        self.xp = xp
        self.text = text
        self.panel = panel
    }
}

/// Цвета эффектов: укус, яд, бафф, промах.
public struct EffectsPalette: Sendable {
    public let bite: String
    public let poison: String
    public let buff: String
    public let miss: String

    public init(bite: String, poison: String, buff: String, miss: String) {
        self.bite = bite
        self.poison = poison
        self.buff = buff
        self.miss = miss
    }
}

/// Цвета игры.
public enum PALETTE {
    /// Кот: рыжий в полоску.
    public static let cat = CatPalette(
        fur: "#ff9a3c",
        stripe: "#c4501a",
        belly: "#ffe0b0",
        muzzle: "#9aa3ad",
        nose: "#ff6b7d",
        eye: "#5ce07a",
        pupil: "#0f1319"
    )

    /// Враги: серый и рыжий съедобные, зелёные ядовитые, светящиеся с баффом.
    public static let enemies = EnemyPalette(
        mouse: "#c2ccd8",
        cockroach: "#b45a24",
        poison: "#62d13c",
        boost: "#ffd23a",
        full: "#3f8fff",
        gold: "#f2c14e",
        rat: "#5a5464"
    )

    /// Значки поверх врага: череп, молния, свечение.
    public static let badges = BadgePalette(skull: "#ffffff", bolt: "#ffd23a", glow: "#9ad8ff")

    /// Комнаты: кухня холодная, кладовая тёплая, чердак серый.
    public static let rooms: [RoomId: RoomPalette] = [
        .kitchen: RoomPalette(
            floor: "#3d4757",
            floorAlt: "#333d4c",
            line: "#262f3c",
            grout: "#262f3c",
            wall: "#2a3240",
            wallShade: "#1e2531",
            furniture: "#7b8a9c",
            furnitureShade: "#4b5766",
            furnitureLight: "#a3b3c6",
            metal: "#8fa0b3",
            appliance: "#c3ccd8",
            applianceShade: "#7d8798",
            decoy: "#4a5464",
            decoyDark: "#39424f",
            itemLight: "#6d7a8c",
            itemMid: "#4a5568",
            itemDark: "#2a323f",
            shadow: "#000000"
        ),
        .pantry: RoomPalette(
            floor: "#6b5540",
            floorAlt: "#5e4a37",
            line: "#463626",
            grout: "#463626",
            wall: "#4a3826",
            wallShade: "#38291b",
            furniture: "#9a7448",
            furnitureShade: "#6b4d2c",
            furnitureLight: "#bd9463",
            metal: "#8f8a7d",
            appliance: "#b9b3a4",
            applianceShade: "#7d7768",
            decoy: "#5d4c3a",
            decoyDark: "#463729",
            itemLight: "#8d7350",
            itemMid: "#57432d",
            itemDark: "#38291b",
            shadow: "#000000"
        ),
        .attic: RoomPalette(
            floor: "#4a4654",
            floorAlt: "#403c4a",
            line: "#2f2c38",
            grout: "#2f2c38",
            wall: "#33303c",
            wallShade: "#26232e",
            furniture: "#6d5a48",
            furnitureShade: "#4a3c2f",
            furnitureLight: "#8f7a62",
            metal: "#7d7a83",
            appliance: "#a6a3ac",
            applianceShade: "#706d77",
            decoy: "#4a4552",
            decoyDark: "#38343f",
            itemLight: "#5f5a68",
            itemMid: "#423e4a",
            itemDark: "#2b2833",
            shadow: "#000000"
        ),
    ]

    /// Блик скрытого предмета.
    public static let items = ItemsPalette(glint: "#fffbe0")

    /// Интерфейс: полоски состояний, подпись и панель.
    public static let hud = HudPalette(
        health: "#e2554b",
        hunger: "#f2a53c",
        xp: "#2f9f92",
        text: "#4a3428",
        panel: "#f7efdd"
    )

    /// Эффекты: укус, яд, бафф, промах.
    public static let effects = EffectsPalette(
        bite: "#e2554b",
        poison: "#6fbf3f",
        buff: "#f2c14e",
        miss: "#a89a86"
    )
}
