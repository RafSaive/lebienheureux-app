import Flutter
import UIKit
import UserNotifications
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate {
  /// Déclaré aussi dans Info.plist et `lib/avis/avertisseur.dart`.
  private static let tacheVerifier = "be.lebienheureux.lebienheureux.verifier"

  static var journal: AppDelegate? { UIApplication.shared.delegate as? AppDelegate }

  /// Le moteur du journal, un seul pour toute l'app. Il démarre avec la fenêtre
  /// (`SceneDelegate`) ou sans elle, quand la voiture demande l'édition ; la
  /// fenêtre ouverte ensuite retrouve l'écoute en cours.
  private(set) lazy var moteur: FlutterEngine = {
    let moteur = FlutterEngine(name: "journal")
    moteur.run()
    GeneratedPluginRegistrant.register(with: moteur)
    VoixTelephone.enregistrer(moteur.binaryMessenger)
    Courrier.enregistrer(moteur.binaryMessenger)
    Voiture.enregistrer(moteur.binaryMessenger)
    return moteur
  }()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Les rappels fabriqués par le téléphone, touchés ou reçus app ouverte.
    UNUserNotificationCenter.current().delegate = self

    // La vérification en arrière-plan. iOS exige qu'elle soit déclarée avant
    // la fin du lancement ; c'est l'app, côté Dart, qui la programme ou non.
    WorkmanagerPlugin.setPluginRegistrantCallback { registre in
      GeneratedPluginRegistrant.register(with: registre)
    }
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: Self.tacheVerifier, earliestBeginInSeconds: NSNumber(value: 3 * 60 * 60))

    if #available(iOS 17.0, *) { EcouterEdition.lancer = Voiture.ecouter }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
