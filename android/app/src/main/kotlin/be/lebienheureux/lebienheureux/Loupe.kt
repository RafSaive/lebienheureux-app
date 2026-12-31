package be.lebienheureux.lebienheureux

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Le presse-papiers entier, pour la loupe (`lib/services/loupe.dart`) : un
 * message copié garde ses liens cachés dans sa version HTML, que Flutter ne
 * donne pas. L'image se lit dans la page elle-même : aucun service de Google.
 */
class Loupe(private val contexte: Context, messager: BinaryMessenger) {

    private val canal = MethodChannel(messager, "be.lebienheureux/loupe")

    init {
        canal.setMethodCallHandler { appel, resultat ->
            if (appel.method != "coller") return@setMethodCallHandler resultat.notImplemented()
            val presse = contexte.getSystemService(ClipboardManager::class.java)
            resultat.success(contenu(contexte, presse?.primaryClip))
        }
    }

    fun fermer() = canal.setMethodCallHandler(null)

    internal companion object {
        fun contenu(contexte: Context, presse: ClipData?): Map<String, String> {
            val piece = presse?.takeIf { it.itemCount > 0 }?.getItemAt(0) ?: return emptyMap()
            return buildMap {
                piece.text?.toString()?.takeIf { it.isNotBlank() }?.let { put("texte", it) }
                piece.htmlText?.takeIf { it.isNotBlank() }?.let { put("html", it) }
                if (isEmpty()) image(contexte, piece)?.let { put("image", it) }
            }
        }

        /** Une capture copiée : on la recopie tant que l'autre app la prête. */
        private fun image(contexte: Context, piece: ClipData.Item): String? = try {
            val uri = piece.uri
            if (uri == null || contexte.contentResolver.getType(uri)?.startsWith("image/") != true) {
                null
            } else {
                val copie = File(contexte.cacheDir, "loupe-collee")
                contexte.contentResolver.openInputStream(uri)?.use { source ->
                    copie.outputStream().use { source.copyTo(it) }
                    copie.path
                }
            }
        } catch (e: Exception) {
            null
        }
    }
}
