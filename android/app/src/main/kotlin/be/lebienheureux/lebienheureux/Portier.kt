package be.lebienheureux.lebienheureux

import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.core.content.IntentCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Reçoit ce qui entre par le menu Partager et par les liens du journal, et le
 * tend à `lib/services/portier.dart`. Les widgets passent par home_widget, les
 * notifications par leur propre paquet.
 */
class Portier(private val contexte: Context, messager: BinaryMessenger) {

    private val fil = Handler(Looper.getMainLooper())
    private val copiste = Executors.newSingleThreadExecutor()
    private val canal = MethodChannel(messager, "be.lebienheureux/entree")

    /** Ce qui attend que l'app ait fini de démarrer. */
    private var enAttente: Map<String, String>? = null
    private var appPrete = false

    init {
        canal.setMethodCallHandler { appel, resultat ->
            if (appel.method != "lancement") return@setMethodCallHandler resultat.notImplemented()
            // Derrière une éventuelle copie de photo en cours.
            copiste.execute {
                fil.post {
                    appPrete = true
                    resultat.success(enAttente)
                    enAttente = null
                }
            }
        }
    }

    fun recevoir(intention: Intent) {
        val image = image(intention)
        if (image == null) {
            entree(intention)?.let(::tendre)
            return
        }
        copiste.execute {
            val copie = copier(image) ?: return@execute
            fil.post { tendre(mapOf("image" to copie.path) + outil(intention)) }
        }
    }

    private fun tendre(entree: Map<String, String>) {
        if (appPrete) canal.invokeMethod("entree", entree) else enAttente = entree
    }

    /** Une photo prêtée par une autre app se copie tout de suite : le prêt
     *  s'arrête avec l'activité. */
    private fun copier(uri: Uri): File? = try {
        val dossier = File(contexte.cacheDir, "partage").apply {
            deleteRecursively()
            mkdirs()
        }
        val fichier = File(dossier, "photo-${System.currentTimeMillis()}")
        contexte.contentResolver.openInputStream(uri)?.use { source ->
            fichier.outputStream().use { source.copyTo(it) }
            fichier
        }
    } catch (e: Exception) {
        null
    }

    /** Seules les photos prêtées par une autre app : jamais un chemin de
     *  fichier, jamais un fichier de l'app elle-même. */
    private fun image(intention: Intent): Uri? {
        if (intention.action != Intent.ACTION_SEND) return null
        if (intention.type?.startsWith("image/") != true) return null
        return IntentCompat.getParcelableExtra(intention, Intent.EXTRA_STREAM, Uri::class.java)
            ?.takeIf {
                it.scheme == ContentResolver.SCHEME_CONTENT &&
                    it.authority?.startsWith(contexte.packageName) != true
            }
    }

    fun fermer() {
        canal.setMethodCallHandler(null)
        copiste.shutdown()
    }

    internal companion object {
        /** « Arnaque ou pas ? » plutôt que « Nettoyer au Labo ». */
        fun outil(intention: Intent): Map<String, String> =
            if (intention.component?.className?.endsWith(".PartagerLoupe") == true) {
                mapOf("outil" to "loupe")
            } else {
                emptyMap()
            }

        fun entree(intention: Intent): Map<String, String>? = when (intention.action) {
            Intent.ACTION_VIEW -> intention.data
                ?.takeIf { it.scheme == "https" || it.scheme == "lebienheureux" }
                ?.let { mapOf("lien" to it.toString()) }
            Intent.ACTION_SEND -> intention.getCharSequenceExtra(Intent.EXTRA_TEXT)
                ?.toString()?.takeIf { it.isNotBlank() }
                ?.let { mapOf("texte" to it) + outil(intention) }
            else -> null
        }
    }
}
