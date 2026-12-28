package be.lebienheureux.lebienheureux

import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View
import java.io.File

/** Dessine un widget comme sur l'écran d'accueil et garde l'image dans
 *  `build/widget-preview/`, pour vérification visuelle. */
fun apercu(vue: View, nom: String, largeur: Int, hauteur: Int) {
    val densite = vue.resources.displayMetrics.density
    val l = (largeur * densite).toInt()
    val h = (hauteur * densite).toInt()
    vue.measure(
        View.MeasureSpec.makeMeasureSpec(l, View.MeasureSpec.EXACTLY),
        View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY),
    )
    vue.layout(0, 0, l, h)
    val image = Bitmap.createBitmap(l, h, Bitmap.Config.ARGB_8888)
    Canvas(image).apply {
        drawColor(0xFF5B6B7A.toInt()) // fond d'écran fictif
        vue.draw(this)
    }
    val dossier = File("build/widget-preview").apply { mkdirs() }
    File(dossier, "$nom.png").outputStream().use {
        image.compress(Bitmap.CompressFormat.PNG, 100, it)
    }
}
