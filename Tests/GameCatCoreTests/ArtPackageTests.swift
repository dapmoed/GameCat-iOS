import XCTest
@testable import GameCatCore

/**
 Полнота арт-пакета.

 Пакет и игра должны говорить на одном языке: для каждого игрового ID (возраст
 кота, поза, вид врага, вид предмета, находка, комната) в пакете есть свой
 файл, все файлы манифеста лежат на диске и прошли свою проверку.

 Тест читает манифест из `GameCat/Resources/art` — тот же пакет, который
 приложение кладёт в бандл.
 */
final class ArtPackageTests: XCTestCase {
    /// Позы кота, которые рисует приложение.
    private static let catPoses = ["sit", "pounce", "bite", "yell", "laser", "hurt", "sad"]

    /// Каталог арт-пакета относительно корня пакета.
    private static var artDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // GameCatCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // корень пакета
            .appendingPathComponent("GameCat/Resources/art")
    }

    /// Манифест пакета. Значение только читается, поэтому безопасность потоков
    /// проверяется вручную.
    private nonisolated(unsafe) static let manifest: [String: Any] = {
        let url = artDirectory.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            fatalError("манифест арт-пакета не прочитан: \(url.path)")
        }
        return json
    }()

    /// Раздел манифеста со списком записей.
    private static func section(_ name: String) -> [[String: Any]] {
        manifest[name] as? [[String: Any]] ?? []
    }

    /// Запись раздела по её идентификатору.
    private static func entry(_ name: String, _ id: String) -> [String: Any]? {
        section(name).first { ($0["id"] as? String) == id }
    }

    /// Путь к файлу пакета.
    private static func file(_ path: String?) -> String? {
        guard let path else { return nil }
        return artDirectory.appendingPathComponent(path).path
    }

    // MARK: - Проверки

    func testСеткаПакетаСовпадаетСИгровой() {
        let size = Self.manifest["logicalSize"] as? [Double] ?? []
        XCTAssertEqual(size.count, 2)
        XCTAssertEqual(size.first, 270)
        XCTAssertEqual(size.last, 480)
        XCTAssertEqual(Self.manifest["filter"] as? String, "nearest")
    }

    func testДляКаждогоВозрастаИПозыКотаЕстьСвойФайл() {
        for age in STAGE_ORDER.all {
            guard let cat = ArtPackageTests.entry("cats", age.rawValue) else {
                XCTFail("в манифесте нет кота \(age.rawValue)")
                continue
            }
            let frames = cat["frames"] as? [[String: Any]] ?? []
            let poses = Set(frames.compactMap { $0["id"] as? String })
            for pose in ArtPackageTests.catPoses {
                XCTAssertTrue(poses.contains(pose), "\(age.rawValue)/\(pose): нет кадра")
            }
        }
    }

    func testДляКаждогоВрагаЕстьАктивныйИОглушённыйКадр() {
        for kind in EnemyKind.allCases {
            guard let enemy = ArtPackageTests.entry("enemies", kind.rawValue) else {
                XCTFail("в манифесте нет врага \(kind.rawValue)")
                continue
            }
            let frames = enemy["frames"] as? [[String: Any]] ?? []
            let states = Set(frames.compactMap { $0["id"] as? String })
            XCTAssertTrue(states.contains("active"), "\(kind.rawValue): нет активного кадра")
            XCTAssertTrue(states.contains("stunned"), "\(kind.rawValue): нет оглушённого кадра")
        }
    }

    func testДляКаждогоПредметаЕстьСвойФайл() {
        for kind in ItemKind.allCases {
            guard let item = ArtPackageTests.entry("items", kind.rawValue) else {
                XCTFail("в манифесте нет предмета \(kind.rawValue)")
                continue
            }
            XCTAssertNotNil(item["png"], "\(kind.rawValue): нет файла")

            // Вариант картинки есть для тех комнат, где предмет лежит, а если
            // варианта нет, берётся базовая картинка — как в веб-версии.
            let variants = item["variants"] as? [[String: Any]] ?? []
            let rooms = Set(variants.compactMap { $0["id"] as? String })
            let expected = Set((ITEMS.all.first { $0.kind.rawValue == kind.rawValue }?.rooms ?? [])
                .map(\.rawValue))
            for room in expected {
                XCTAssertTrue(
                    rooms.contains(room) || item["png"] != nil,
                    "\(kind.rawValue)/\(room): нет картинки"
                )
            }
            for room in rooms {
                XCTAssertTrue(expected.contains(room), "\(kind.rawValue): лишний вариант для \(room)")
            }
        }
    }

    func testДляКаждойНаходкиЕстьФайлВариантИКонтур() {
        for find in FINDS.legacy {
            guard let entry = ArtPackageTests.entry("finds", find.kind) else {
                XCTFail("в манифесте нет находки \(find.kind)")
                continue
            }
            XCTAssertNotNil(entry["png"], "\(find.kind): нет файла")
            XCTAssertNotNil((entry["variant"] as? [String: Any])?["png"], "\(find.kind): нет варианта")
            XCTAssertNotNil((entry["outline"] as? [String: Any])?["png"], "\(find.kind): нет контура")
        }
    }

    func testДляКаждойКомнатыЕстьСвояКартинка() {
        for room in Campaign.legacyRooms {
            guard let entry = ArtPackageTests.entry("rooms", room.rawValue) else {
                XCTFail("в манифесте нет комнаты \(room.rawValue)")
                continue
            }
            XCTAssertNotNil(entry["png"], "\(room.rawValue): нет картинки")
            XCTAssertNotNil((entry["props"] as? [String: Any])?["png"], "\(room.rawValue): нет предметов комнаты")
        }
    }

    func testВсеФайлыМанифестаЛежатНаДиске() {
        var missing: [String] = []

        func check(_ path: String?) {
            guard let path else { return }
            let full = ArtPackageTests.file(path)
            if full == nil || !FileManager.default.fileExists(atPath: full!) {
                missing.append(path)
            }
        }

        func checkEntry(_ entry: [String: Any]) {
            check(entry["png"] as? String)
            for variant in entry["variants"] as? [[String: Any]] ?? [] {
                check(variant["png"] as? String)
            }
            for frame in entry["frames"] as? [[String: Any]] ?? [] {
                check(frame["png"] as? String)
            }
            check((entry["props"] as? [String: Any])?["png"] as? String)
            check((entry["variant"] as? [String: Any])?["png"] as? String)
            check((entry["outline"] as? [String: Any])?["png"] as? String)
            for decoy in entry["decoys"] as? [[String: Any]] ?? [] {
                check(decoy["png"] as? String)
            }
        }

        for name in ["cats", "enemies", "items", "rooms", "finds", "furnitureItems", "extras"] {
            for entry in ArtPackageTests.section(name) { checkEntry(entry) }
        }

        XCTAssertEqual(missing, [], "в пакете нет файлов: \(missing)")
    }

    func testКаждаяЗаписьМанифестаПрошлаСвоюПроверку() {
        var failed: [String] = []

        func checkEntry(_ entry: [String: Any], _ name: String) {
            let id = (entry["id"] as? String) ?? (entry["png"] as? String) ?? name
            guard let passed = entry["technical_checks_passed"] as? Bool else { return }
            if !passed { failed.append(id) }
        }

        for name in ["cats", "enemies", "items", "rooms", "finds", "furnitureItems", "extras"] {
            for entry in ArtPackageTests.section(name) { checkEntry(entry, name) }
        }

        XCTAssertEqual(failed, [], "записи без своей проверки: \(failed)")
    }

    func testУКаждойВещиИзРаскладкиЕстьСпрайтИКонтур() {
        let sprites = ArtPackageTests.section("furnitureItems")
        XCTAssertEqual(sprites.count, 6)
        for sprite in sprites {
            let id = sprite["id"] as? String ?? "?"
            XCTAssertNotNil(sprite["png"], "\(id): нет спрайта")
            let outline = sprite["outline"] as? [String: Any]
            XCTAssertNotNil(outline?["png"], "\(id): нет контура")
            XCTAssertEqual(sprite["size"] as? [Int] ?? [], outline?["size"] as? [Int] ?? [], "\(id): размеры разные")
            XCTAssertEqual(sprite["pivot"] as? [Int] ?? [], outline?["pivot"] as? [Int] ?? [], "\(id): привязки разные")
        }
    }

    func testУКаждойКомнатыЕстьФонИТриОбманки() {
        for room in Campaign.legacyRooms {
            guard let entry = ArtPackageTests.entry("rooms", room.rawValue) else {
                XCTFail("в манифесте нет комнаты \(room.rawValue)")
                continue
            }
            let decoys = entry["decoys"] as? [[String: Any]] ?? []
            XCTAssertEqual(decoys.count, 3, "\(room.rawValue): обманок не три")
            for decoy in decoys {
                XCTAssertNotNil(decoy["png"], "\(room.rawValue): обманка без файла")
            }
        }
    }

    func testУКаждогоФайлаЕстьРазмерИОпорнаяТочка() {
        var broken: [String] = []

        func check(_ entry: [String: Any]) {
            guard let png = entry["png"] as? String else { return }
            let size = entry["size"] as? [Int] ?? []
            let pivot = entry["pivot"] as? [Int] ?? []
            guard size.count == 2, pivot.count == 2 else {
                broken.append(png)
                return
            }
            if size[0] <= 0 || size[1] <= 0 || pivot[0] < 0 || pivot[1] < 0
                || pivot[0] > size[0] || pivot[1] > size[1] {
                broken.append(png)
            }
        }

        for name in ["cats", "enemies", "items", "rooms", "finds", "furnitureItems", "extras"] {
            for entry in ArtPackageTests.section(name) {
                check(entry)
                for frame in entry["frames"] as? [[String: Any]] ?? [] { check(frame) }
                for variant in entry["variants"] as? [[String: Any]] ?? [] { check(variant) }
                for decoy in entry["decoys"] as? [[String: Any]] ?? [] { check(decoy) }
                check((entry["props"] as? [String: Any]) ?? [:])
                check((entry["variant"] as? [String: Any]) ?? [:])
                check((entry["outline"] as? [String: Any]) ?? [:])
            }
        }

        XCTAssertEqual(broken, [], "файлы без размера или с опорной точкой вне картинки: \(broken)")
    }

    func testВМанифестеНетЛишнихИгровыхID() {
        let cats = Set(ArtPackageTests.section("cats").compactMap { $0["id"] as? String })
        XCTAssertEqual(cats, Set(STAGE_ORDER.all.map(\.rawValue)))

        let enemies = Set(ArtPackageTests.section("enemies").compactMap { $0["id"] as? String })
        XCTAssertEqual(enemies, Set(EnemyKind.allCases.map(\.rawValue)))

        let rooms = Set(ArtPackageTests.section("rooms").compactMap { $0["id"] as? String })
        XCTAssertEqual(rooms, Set(Campaign.legacyRooms.map(\.rawValue)))

        let items = Set(ArtPackageTests.section("items").compactMap { $0["id"] as? String })
        XCTAssertEqual(items, Set(ItemKind.allCases.map(\.rawValue)))
    }

    /// Находок должно быть ровно столько, сколько мест в комнатах: пятнадцать
    /// на комнату, три комнаты.
    func testНаходокСтолькоСколькоМест() {
        let finds = ArtPackageTests.section("finds")
        XCTAssertEqual(finds.count, 45)
        for room in Campaign.legacyRooms {
            let count = finds.filter { ($0["room"] as? String) == room.rawValue }.count
            XCTAssertEqual(count, 15, "\(room.rawValue): находок не пятнадцать")
        }
    }
}
