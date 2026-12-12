import UIKit
import SpriteKit

/// Сцена приложения: в ней живёт игровая сцена SpriteKit.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private weak var game: GameScene?

    func sceneWillResignActive(_ scene: UIScene) { game?.suspend() }
    func sceneDidEnterBackground(_ scene: UIScene) { game?.suspend() }
    func sceneDidBecomeActive(_ scene: UIScene) { game?.resume() }

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        let root = GameRootViewController()
        let view = SKView(frame: .zero)
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.ignoresSiblingOrder = true
        view.allowsTransparency = true
        root.view = view
        window.rootViewController = root

        ScenarioRunner.prepareFixture()
        let gameScene = GameScene(size: GameScene.logicalSize)
        game = gameScene
        gameScene.scaleMode = .resizeFill
        view.presentScene(gameScene)

        window.makeKeyAndVisible()
        self.window = window
    }
}

/// Корневой контроллер: игра идёт на весь экран, без статусной строки.
final class GameRootViewController: UIViewController {
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        ((view as? SKView)?.scene as? GameScene)?.layoutField()
    }

    override var prefersStatusBarHidden: Bool { true }
    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { .none }
}
