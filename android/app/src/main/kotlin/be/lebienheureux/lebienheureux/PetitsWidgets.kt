package be.lebienheureux.lebienheureux

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONException
import org.json.JSONObject
import java.time.LocalDate

/**
 * Les trois widgets qui lisent ce que l'app a déposé sur le téléphone
 * (`lib/services/petits_widgets.dart`). Ils ne vont jamais sur le réseau.
 */
abstract class PetitWidgetProvider(private val cle: String) : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        ids.forEach { dessiner(context, manager, it) }

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle,
    ) = dessiner(context, manager, id)

    private fun dessiner(context: Context, manager: AppWidgetManager, id: Int) {
        val hauteur = manager.getAppWidgetOptions(id)
            .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        manager.updateAppWidget(id, vues(context, lire(context), grand = hauteur >= GRAND))
    }

    private fun lire(context: Context): JSONObject =
        contenu(HomeWidgetPlugin.getData(context).getString(cle, null))

    /** [grand] : le lecteur a étiré le widget, il y a de la place. */
    internal abstract fun vues(context: Context, contenu: JSONObject, grand: Boolean): RemoteViews

    protected fun ouvrir(context: Context, chemin: String): PendingIntent =
        HomeWidgetLaunchIntent.getActivity(
            context, MainActivity::class.java, Uri.parse("lebienheureux://$chemin?homeWidget"),
        )

    /** Affiche [texte], ou cache la ligne s'il est vide. */
    protected fun RemoteViews.ligne(id: Int, texte: String) {
        setTextViewText(id, texte)
        setViewVisibility(id, if (texte.isEmpty()) View.GONE else View.VISIBLE)
    }

    internal companion object {
        /** Hauteur, en dp, à partir de laquelle un widget montre le détail. */
        const val GRAND = 130

        fun contenu(texte: String?): JSONObject = try {
            JSONObject(texte ?: "{}")
        } catch (e: JSONException) {
            JSONObject()
        }

        fun JSONObject.texte(cle: String) = if (isNull(cle)) "" else optString(cle)
    }
}

/** « Votre pause est prête », la notification polie. */
class PauseWidgetProvider : PetitWidgetProvider("pause") {
    override fun vues(context: Context, contenu: JSONObject, grand: Boolean): RemoteViews {
        val vues = RemoteViews(context.packageName, R.layout.pause_widget)
        vues.setOnClickPendingIntent(R.id.widget_root, ouvrir(context, "pause"))
        val annonce = contenu.texte("annonce")
        if (annonce.isNotEmpty()) vues.setTextViewText(R.id.pause_annonce, annonce)

        val titres = contenu.optJSONArray("titres")
        listOf(R.id.pause_titre_1, R.id.pause_titre_2, R.id.pause_titre_3)
            .forEachIndexed { i, id ->
                vues.ligne(id, if (grand) titres?.optString(i).orEmpty() else "")
            }
        return vues
    }
}

/** « La prochaine échéance » : la date à ne pas rater. */
class EcheanceWidgetProvider : PetitWidgetProvider("echeance") {
    override fun vues(context: Context, contenu: JSONObject, grand: Boolean): RemoteViews =
        vues(context, contenu, LocalDate.now())

    internal fun vues(context: Context, contenu: JSONObject, jour: LocalDate): RemoteViews {
        val vues = RemoteViews(context.packageName, R.layout.echeance_widget)
        vues.setOnClickPendingIntent(R.id.widget_root, ouvrir(context, "a-faire"))
        val titre = contenu.texte("titre")
        val limite = runCatching { LocalDate.parse(contenu.texte("limite")) }.getOrNull()
        // La date passée, le widget se vide sans attendre l'app.
        val valable = titre.isNotEmpty() && (limite == null || !jour.isAfter(limite))
        vues.setViewVisibility(R.id.echeance_date, if (valable) View.VISIBLE else View.GONE)
        if (!valable) return vues

        vues.setTextViewText(R.id.echeance_mois, contenu.texte("mois"))
        val quantieme = contenu.texte("jour")
        vues.setTextViewText(R.id.echeance_jour, quantieme)
        // « 31 » en grand, « vers la fin » en petit.
        vues.setTextViewTextSize(
            R.id.echeance_jour,
            android.util.TypedValue.COMPLEX_UNIT_SP,
            if (quantieme.length <= 2) 22f else 11f,
        )
        vues.setTextViewText(R.id.echeance_titre, titre)
        vues.setTextViewText(R.id.echeance_quand, contenu.texte("enClair"))
        return vues
    }
}

/** « Un dossier suivi » : son chiffre du moment, ou son dernier fait. */
class DossierWidgetProvider : PetitWidgetProvider("dossier") {
    override fun vues(context: Context, contenu: JSONObject, grand: Boolean): RemoteViews {
        val vues = RemoteViews(context.packageName, R.layout.dossier_widget)
        val nom = contenu.texte("nom")
        val id = contenu.optInt("id")
        vues.setOnClickPendingIntent(
            R.id.widget_root, ouvrir(context, if (id > 0) "dossier/$id" else "dossier"),
        )
        if (nom.isEmpty()) return vues

        val nouveautes = contenu.optInt("nouveautes")
        vues.setTextViewText(
            R.id.dossier_signe,
            if (nouveautes == 0) {
                context.getString(R.string.dossier_widget_signe)
            } else {
                context.resources.getQuantityString(
                    R.plurals.dossier_widget_nouveautes, nouveautes, nouveautes,
                )
            },
        )
        vues.setTextViewText(R.id.dossier_nom, nom)
        val compteur = contenu.texte("compteur")
        vues.ligne(R.id.dossier_compteur, compteur)
        vues.ligne(R.id.dossier_legende, if (compteur.isEmpty()) "" else contenu.texte("legende"))
        // Sans chiffre, le dernier fait ; avec, seulement s'il reste de la place.
        vues.ligne(
            R.id.dossier_fait,
            if (compteur.isEmpty() || grand) contenu.texte("fait") else "",
        )
        return vues
    }
}
