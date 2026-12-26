package be.lebienheureux.lebienheureux

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/**
 * Pont vers la synthèse vocale d'Android (`lib/ecoute/moteur_telephone.dart`) :
 * liste les voix françaises qui fonctionnent sans réseau et écrit un texte dit
 * à voix haute dans un fichier audio, que le lecteur de l'app joue ensuite.
 */
class VoixTelephone(context: Context, messager: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val contexte = context.applicationContext
    private val fil = Handler(Looper.getMainLooper())
    private val canal = MethodChannel(messager, "be.lebienheureux/voix")
    private val attentes = mutableMapOf<String, MethodChannel.Result>()
    private val aPreparer = mutableListOf<(Boolean) -> Unit>()
    private var moteur: TextToSpeech? = null
    private var pret: Boolean? = null

    init {
        canal.setMethodCallHandler(this)
    }

    fun fermer() {
        canal.setMethodCallHandler(null)
        moteur?.shutdown()
        moteur = null
    }

    override fun onMethodCall(appel: MethodCall, resultat: MethodChannel.Result) {
        when (appel.method) {
            "voix" -> avecMoteur { ok -> resultat.success(if (ok) voixFrancaises() else emptyList()) }
            "dire" -> avecMoteur { ok ->
                if (ok) dire(appel, resultat) else resultat.error("moteur", null, null)
            }
            "arreter" -> {
                moteur?.stop()
                attentes.keys.toList().forEach { finir(it, "arrêté") }
                resultat.success(null)
            }
            else -> resultat.notImplemented()
        }
    }

    /** Le moteur vocal met parfois une seconde à démarrer : les demandes attendent. */
    private fun avecMoteur(suite: (Boolean) -> Unit) {
        pret?.let { return suite(it) }
        aPreparer += suite
        if (moteur != null) return
        moteur = TextToSpeech(contexte) { statut ->
            fil.post {
                pret = statut == TextToSpeech.SUCCESS
                moteur?.setOnUtteranceProgressListener(ecoute)
                aPreparer.toList().forEach { it(pret == true) }
                aPreparer.clear()
            }
        }
    }

    private fun voix(): List<Voice> =
        runCatching { moteur?.voices.orEmpty() }.getOrDefault(emptySet()).filter {
            it.locale.language == "fr" &&
                !it.isNetworkConnectionRequired &&
                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features
        }

    private fun voixFrancaises() = voix().map {
        mapOf(
            "id" to it.name,
            "nom" to it.name,
            "langue" to it.locale.toLanguageTag(),
            "qualite" to when {
                it.quality >= Voice.QUALITY_VERY_HIGH -> 2
                it.quality >= Voice.QUALITY_HIGH -> 1
                else -> 0
            },
        )
    }

    private fun dire(appel: MethodCall, resultat: MethodChannel.Result) {
        val tts = moteur ?: return resultat.error("moteur", null, null)
        val texte = appel.argument<String>("texte").orEmpty()
        val fichier = File(appel.argument<String>("chemin").orEmpty())
        voix().firstOrNull { it.name == appel.argument<String>("voix") }?.let { tts.voice = it }
        val id = UUID.randomUUID().toString()
        attentes[id] = resultat
        if (tts.synthesizeToFile(texte, null, fichier, id) != TextToSpeech.SUCCESS) {
            finir(id, "refusé")
        }
    }

    private val ecoute = object : UtteranceProgressListener() {
        override fun onStart(id: String) = Unit
        override fun onDone(id: String) = finir(id, null)

        @Deprecated("Remplacé par onError(id, code)", ReplaceWith("onError(id, 0)"))
        override fun onError(id: String) = finir(id, "erreur")
        override fun onError(id: String, code: Int) = finir(id, "erreur $code")
    }

    private fun finir(id: String, erreur: String?) {
        fil.post {
            val resultat = attentes.remove(id) ?: return@post
            if (erreur == null) resultat.success(null) else resultat.error("synthese", erreur, null)
        }
    }
}
