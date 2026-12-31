import Flutter
import UIKit
import UserNotifications
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Déclaré aussi dans Info.plist et `lib/avis/avertisseur.dart`.
  private static let tacheVerifier = "be.lebienheureux.lebienheureux.verifier"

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
    // Qui demande chaque nouvel article laisse l'iPhone passer dès quinze
    // minutes ; le moment exact reste sa décision.
    let chaqueArticle = UserDefaults.standard.bool(forKey: "flutter.avis_publications")
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: Self.tacheVerifier,
      earliestBeginInSeconds: NSNumber(value: (chaqueArticle ? 15 : 3 * 60) * 60))

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messager = engineBridge.applicationRegistrar.messenger()
    VoixTelephone.enregistrer(messager)
    Courrier.enregistrer(messager)
    Loupe.enregistrer(messager)
  }
}
