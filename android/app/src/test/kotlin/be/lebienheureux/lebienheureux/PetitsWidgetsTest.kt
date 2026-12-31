package be.lebienheureux.lebienheureux

import android.content.Context
import android.view.View
import android.widget.FrameLayout
import android.widget.RemoteViews
import android.widget.TextView
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.time.LocalDate

/** Le contenu vient de `lib/services/petits_widgets.dart` : mêmes clés. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], qualifiers = "xxhdpi")
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class PetitsWidgetsTest {
    private val context: Context = ApplicationProvider.getApplicationContext()

    private val pause = """{"edition": "édition du matin",
        "annonce": "Trois articles, cinq minutes",
        "titres": ["🎁 Un cadeau connecté : les réglages à faire avant de l’offrir",
                   "📱 iOS 27.3.1 : la mise à jour à faire avant Noël",
                   "🎄 Des fonds d’écran de Noël signés capybara"]}"""
    private val echeance = """{"titre": "Copilot : se connecter pour garder ses conversations",
        "mois": "DÉC.", "jour": "31", "enClair": "avant le 31 décembre", "limite": "2026-12-31"}"""
    private val dossier = """{"id": 46, "nom": "GTA VI", "compteur": "35",
        "legende": "jours depuis la sortie", "fait": "La version PC n’a toujours pas de date.",
        "nouveautes": 2}"""

    @Test
    fun laPauseAnnonceSaDuree() {
        val vue = poser(PauseWidgetProvider().vues(context, lire(pause), grand = false))
        assertEquals("Trois articles, cinq minutes", vue.texte(R.id.pause_annonce))
        assertEquals(View.GONE, vue.visible(R.id.pause_titre_1))
        apercu(vue, "pause_widget", largeur = 320, hauteur = 76)
    }

    @Test
    fun laPauseEtireeMontreSesTitres() {
        val vue = poser(PauseWidgetProvider().vues(context, lire(pause), grand = true))
        assertEquals("📱 iOS 27.3.1 : la mise à jour à faire avant Noël", vue.texte(R.id.pause_titre_2))
        assertEquals(View.VISIBLE, vue.visible(R.id.pause_titre_3))
        apercu(vue, "pause_widget_grand", largeur = 320, hauteur = 200)
    }

    @Test
    fun unWidgetSansContenuAttendPoliment() {
        for (contenu in listOf(null, "", "{", """{"annonce": "", "titre": "", "nom": ""}""")) {
            assertEquals(
                context.getString(R.string.pause_widget_attente),
                poser(PauseWidgetProvider().vues(context, lire(contenu), true)).texte(R.id.pause_annonce),
            )
            assertEquals(
                context.getString(R.string.echeance_widget_attente),
                poser(EcheanceWidgetProvider().vues(context, lire(contenu), true)).texte(R.id.echeance_titre),
            )
            assertEquals(
                context.getString(R.string.dossier_widget_attente),
                poser(DossierWidgetProvider().vues(context, lire(contenu), true)).texte(R.id.dossier_nom),
            )
        }
    }

    @Test
    fun lEcheanceSeffaceUneFoisPassee() {
        val widget = EcheanceWidgetProvider()
        val jourMeme = poser(widget.vues(context, lire(echeance), LocalDate.of(2026, 12, 31)))
        assertEquals("31", jourMeme.texte(R.id.echeance_jour))
        assertEquals("avant le 31 décembre", jourMeme.texte(R.id.echeance_quand))
        assertEquals(View.VISIBLE, jourMeme.visible(R.id.echeance_date))
        apercu(jourMeme, "echeance_widget", largeur = 320, hauteur = 76)

        val lendemain = poser(widget.vues(context, lire(echeance), LocalDate.of(2027, 1, 1)))
        assertEquals(View.GONE, lendemain.visible(R.id.echeance_date))
        assertEquals(
            context.getString(R.string.echeance_widget_attente),
            lendemain.texte(R.id.echeance_titre),
        )
    }

    @Test
    fun leDossierMontreSonChiffre() {
        val vue = poser(DossierWidgetProvider().vues(context, lire(dossier), grand = true))
        assertEquals("GTA VI", vue.texte(R.id.dossier_nom))
        assertEquals("35", vue.texte(R.id.dossier_compteur))
        assertEquals("DOSSIER SUIVI • 2 NOUVEAUTÉS", vue.texte(R.id.dossier_signe))
        apercu(vue, "dossier_widget", largeur = 320, hauteur = 170)
    }

    @Test
    fun sansChiffreLeDossierDonneSonDernierFait() {
        val sansChiffre = dossier.replace("\"35\"", "null")
        val vue = poser(DossierWidgetProvider().vues(context, lire(sansChiffre), grand = false))
        assertEquals(View.GONE, vue.visible(R.id.dossier_compteur))
        assertEquals(View.GONE, vue.visible(R.id.dossier_legende))
        assertEquals("La version PC n’a toujours pas de date.", vue.texte(R.id.dossier_fait))
    }

    @Test
    @Config(qualifiers = "night-xxhdpi")
    fun lEditionDeNuit() {
        val vue = poser(PauseWidgetProvider().vues(context, lire(pause), grand = true))
        assertEquals(
            0xFFF7F1E5.toInt(),
            vue.findViewById<TextView>(R.id.pause_annonce).currentTextColor,
        )
        apercu(vue, "pause_widget_nuit", largeur = 320, hauteur = 200)
    }

    private fun lire(texte: String?) = PetitWidgetProvider.contenu(texte)
    private fun poser(vues: RemoteViews): View = vues.apply(context, FrameLayout(context))
    private fun View.texte(id: Int) = findViewById<TextView>(id).text.toString()
    private fun View.visible(id: Int) = findViewById<View>(id).visibility
}
