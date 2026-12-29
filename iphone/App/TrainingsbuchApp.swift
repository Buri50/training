import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        Pausenmelder.shared.vorbereiten()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let konfiguration = UISceneConfiguration(name: "Standard", sessionRole: connectingSceneSession.role)
        konfiguration.delegateClass = SceneDelegate.self
        return konfiguration
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let szene = scene as? UIWindowScene else { return }
        let fenster = UIWindow(windowScene: szene)
        fenster.rootViewController = AppAnsicht()
        fenster.makeKeyAndVisible()
        window = fenster
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        (window?.rootViewController as? AppAnsicht)?.appAktiv()
    }
}
