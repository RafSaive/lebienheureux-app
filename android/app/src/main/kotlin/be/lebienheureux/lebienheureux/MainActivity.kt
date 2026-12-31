package be.lebienheureux.lebienheureux

import android.content.Intent
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

/** L'activité de l'app. Elle hérite d'audio_service : l'écoute continue,
 *  l'écran éteint, avec le même moteur Flutter. */
class MainActivity : AudioServiceActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Rouverte depuis les apps récentes, l'app reçoit une seconde fois
        // l'intention qui l'avait lancée : ce partage-là est déjà traité.
        val dejaVu = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (!dejaVu) ponts?.portier?.recevoir(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        ponts?.portier?.recevoir(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Le moteur survit à l'activité : ses ponts aussi.
        if (ponts?.moteur !== flutterEngine) {
            ponts?.fermer()
            ponts = Ponts(flutterEngine, this)
        }
        ponts?.courrier?.activite = this
    }

    override fun onDestroy() {
        ponts?.courrier?.let { if (it.activite === this) it.activite = null }
        super.onDestroy()
    }

    private class Ponts(val moteur: FlutterEngine, activite: MainActivity) {
        private val messager = moteur.dartExecutor.binaryMessenger
        private val voix = VoixTelephone(activite, messager)
        val portier = Portier(activite.applicationContext, messager)
        val courrier = Courrier(messager)
        private val loupe = Loupe(activite.applicationContext, messager)

        fun fermer() {
            voix.fermer()
            portier.fermer()
            courrier.fermer()
            loupe.fermer()
        }
    }

    private companion object {
        var ponts: Ponts? = null
    }
}
