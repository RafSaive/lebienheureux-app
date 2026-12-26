package be.lebienheureux.lebienheureux

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.content.IntentCompat
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import java.io.File

/** Ce qui entre dans l'app (menu Partager, liens) et ce qui en sort (e-mail). */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class EntreesTest {
    private val context: Context = ApplicationProvider.getApplicationContext()

    @Test
    fun unTextePartageVaAuLabo() {
        val partage = Intent(Intent.ACTION_SEND).setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, "Regarde https://exemple.be/?fbclid=1")
        assertEquals(mapOf("texte" to "Regarde https://exemple.be/?fbclid=1"), Portier.entree(partage))
        assertNull(Portier.entree(Intent(Intent.ACTION_SEND).setType("text/plain")))
    }

    @Test
    fun unLienDuJournalEntre() {
        val lien = "https://lebienheureux.be/2026/12/mon-article/"
        assertEquals(
            mapOf("lien" to lien),
            Portier.entree(Intent(Intent.ACTION_VIEW, Uri.parse(lien))),
        )
        assertNull(Portier.entree(Intent(Intent.ACTION_VIEW, Uri.parse("file:///etc/hosts"))))
        assertNull(Portier.entree(Intent(Intent.ACTION_MAIN)))
    }

    @Test
    fun lEmailEstPretMaisPasEnvoye() {
        val email = Courrier.intention(context, "a@exemple.be", "Question", "Bonjour,", null)
        assertEquals(Intent.ACTION_SENDTO, email.action)
        assertEquals("mailto:", email.dataString)
        assertEquals(listOf("a@exemple.be"), email.getStringArrayExtra(Intent.EXTRA_EMAIL)?.toList())
        assertEquals("Question", email.getStringExtra(Intent.EXTRA_SUBJECT))
        assertEquals("Bonjour,", email.getStringExtra(Intent.EXTRA_TEXT))
    }

    /**
     * En un seul test : FileProvider retient le dossier temporaire du premier
     * appel, et Robolectric en change à chaque test.
     */
    @Test
    fun seuleUneCaptureDuDossierTemporaireEstPretee() {
        val prive = File(context.filesDir, "favoris.json").apply { writeText("{}") }
        val sans = Courrier.intention(context, "a@exemple.be", "Alerte", "", prive)
        assertEquals(Intent.ACTION_SENDTO, sans.action)
        assertNull(IntentCompat.getParcelableExtra(sans, Intent.EXTRA_STREAM, Uri::class.java))

        val capture = File(context.cacheDir, "capture.png").apply { writeText("image") }
        val avec = Courrier.intention(context, "a@exemple.be", "Alerte", "", capture)
        assertEquals(Intent.ACTION_SEND, avec.action)
        assertEquals(Intent.ACTION_SENDTO, avec.selector?.action)
        val joint = IntentCompat.getParcelableExtra(avec, Intent.EXTRA_STREAM, Uri::class.java)
        assertNotNull(joint)
        assertEquals("${context.packageName}.pieces", joint?.authority)
    }
}
