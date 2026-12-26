import Flutter
import UIKit

/// La fenêtre du journal, posée sur le moteur de l'app plutôt que sur un moteur
/// à elle : si la voiture a déjà lancé l'édition, la page la montre en cours.
class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    if let scene = scene as? UIWindowScene, let moteur = AppDelegate.journal?.moteur {
      // Une fenêtre fermée par iOS laisse sa page derrière elle.
      moteur.viewController = nil
      let page = FlutterViewController(engine: moteur, nibName: nil, bundle: nil)
      page.loadDefaultSplashScreenView()
      let fenetre = UIWindow(windowScene: scene)
      fenetre.rootViewController = page
      window = fenetre
      fenetre.makeKeyAndVisible()
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }
}
