package be.lebienheureux.lebienheureux

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Le fournisseur qui prête la capture d'écran jointe à la messagerie. */
class PiecesJointes : FileProvider()

/**
 * Ouvre la messagerie du lecteur avec un e-mail déjà préparé
 * (`lib/services/courrier.dart`). C'est lui qui appuie sur « Envoyer ».
 */
class Courrier(messager: BinaryMessenger) {
    var activite: Activity? = null
    private val canal = MethodChannel(messager, "be.lebienheureux/courrier")

    init {
        canal.setMethodCallHandler { appel, resultat ->
            if (appel.method != "composer") return@setMethodCallHandler resultat.notImplemented()
            val ecran = activite ?: return@setMethodCallHandler resultat.success(false)
            resultat.success(
                ouvrir(
                    ecran,
                    intention(
                        ecran,
                        a = appel.argument<String>("a").orEmpty(),
                        sujet = appel.argument<String>("sujet").orEmpty(),
                        texte = appel.argument<String>("texte").orEmpty(),
                        piece = appel.argument<String>("piece")?.let(::File),
                    ),
                ),
            )
        }
    }

    fun fermer() = canal.setMethodCallHandler(null)

    private fun ouvrir(ecran: Activity, intention: Intent): Boolean = try {
        ecran.startActivity(intention)
        true
    } catch (e: ActivityNotFoundException) {
        false
    }

    internal companion object {
        fun intention(
            contexte: Context, a: String, sujet: String, texte: String, piece: File?,
        ): Intent {
            // L'adresse passe par EXTRA_EMAIL : aussi dans le lien, certaines
            // messageries l'écriraient deux fois.
            val mailto = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
            val joint = piece?.takeIf { it.exists() }?.let { preter(contexte, it) }
            val intention = if (joint == null) {
                mailto
            } else {
                // Avec une pièce jointe, « mailto » ne sert plus qu'à écarter
                // les apps qui ne sont pas des messageries.
                Intent(Intent.ACTION_SEND).apply {
                    type = "image/*"
                    selector = mailto
                    putExtra(Intent.EXTRA_STREAM, joint)
                    clipData = ClipData.newRawUri(null, joint)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            }
            return intention
                .putExtra(Intent.EXTRA_EMAIL, arrayOf(a))
                .putExtra(Intent.EXTRA_SUBJECT, sujet)
                .putExtra(Intent.EXTRA_TEXT, texte)
        }

        private fun preter(contexte: Context, piece: File): Uri? = try {
            FileProvider.getUriForFile(contexte, "${contexte.packageName}.pieces", piece)
        } catch (e: IllegalArgumentException) {
            null
        }
    }
}
