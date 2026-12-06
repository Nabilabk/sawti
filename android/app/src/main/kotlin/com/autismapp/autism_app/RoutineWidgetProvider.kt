package com.autismapp.autism_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.Locale

/**
 * Widget « Ma journée » : la prochaine étape de la routine de l'enfant.
 *
 * Les données viennent de l'app (lib/core/routine_widget.dart), en JSON :
 * toutes les routines de l'enfant, ses étapes (mot et image), l'avancement
 * du jour et les textes dans la langue de l'enfant. Le widget choisit ici
 * la routine du moment (même règle que routineForNow dans l'app) et ses
 * couleurs (claires ou sombres selon l'heure, comme le thème de l'app) :
 * il reste juste même quand l'app est fermée.
 */
class RoutineWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val state = WidgetState.read(widgetData.getString(DATA_KEY, null))
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context, state))
        }
    }

    private fun buildViews(context: Context, s: WidgetState): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.routine_widget)
        val dark = s.isDark()

        // Couleurs : douces le jour, bleu nuit le soir.
        views.setInt(
            R.id.widget_root,
            "setBackgroundResource",
            if (dark) R.drawable.routine_widget_bg_dark else R.drawable.routine_widget_bg_light,
        )
        val ink = if (dark) 0xFFEDEFF7.toInt() else 0xFF2D3142.toInt()
        val muted = if (dark) 0xFFB8BED6.toInt() else 0xFF5B6475.toInt()
        views.setTextColor(R.id.widget_title, muted)
        views.setTextColor(R.id.widget_label, ink)
        views.setTextColor(R.id.widget_step, muted)

        // Arabe : de droite à gauche, quelle que soit la langue du téléphone.
        views.setInt(
            R.id.widget_root,
            "setLayoutDirection",
            if (s.rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR,
        )

        // Un appui ouvre « Ma journée ».
        views.setOnClickPendingIntent(
            R.id.widget_root,
            HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse(LAUNCH_URI),
            ),
        )

        val routine = s.routineForNow()
        if (routine == null || routine.steps.isEmpty()) {
            showMessage(views, s.text("empty", context.getString(R.string.routine_widget_empty)))
            return views
        }

        val total = routine.steps.size
        val done = routine.doneToday(s.today()).coerceIn(0, total)
        views.setTextViewText(R.id.widget_title, routine.name)
        views.setViewVisibility(R.id.widget_title, View.VISIBLE)
        views.setViewVisibility(R.id.widget_progress, View.VISIBLE)
        views.setProgressBar(R.id.widget_progress, total, done, false)

        if (done >= total) {
            // Routine finie : une étoile et « Bravo ».
            views.setImageViewResource(R.id.widget_picto, R.drawable.routine_widget_star)
            views.setContentDescription(R.id.widget_picto, s.text("done", ""))
            views.setTextViewText(R.id.widget_label, s.text("done", ""))
            views.setViewVisibility(R.id.widget_label, View.VISIBLE)
            views.setViewVisibility(R.id.widget_step, View.GONE)
            return views
        }

        val step = routine.steps[done]
        val bitmap = loadBitmap(step.image)
        if (bitmap != null) {
            views.setImageViewBitmap(R.id.widget_picto, bitmap)
        } else {
            views.setImageViewResource(R.id.widget_picto, R.drawable.routine_widget_star)
        }
        // TalkBack dit toujours le mot, même en « pictogrammes seuls ».
        views.setContentDescription(R.id.widget_picto, step.label)
        views.setTextViewText(R.id.widget_label, step.label)
        // Pictogrammes seuls : le mot est caché (sauf sans image).
        views.setViewVisibility(
            R.id.widget_label,
            if (s.pictosSeuls && bitmap != null || step.label.isEmpty()) View.GONE else View.VISIBLE,
        )
        views.setTextViewText(
            R.id.widget_step,
            s.text("step", "{n} / {total}")
                .replace("{n}", (done + 1).toString())
                .replace("{total}", total.toString()),
        )
        views.setViewVisibility(R.id.widget_step, View.VISIBLE)
        return views
    }

    /** Pas de routine : l'étoile et un message. */
    private fun showMessage(views: RemoteViews, message: String) {
        views.setImageViewResource(R.id.widget_picto, R.drawable.routine_widget_star)
        views.setContentDescription(R.id.widget_picto, message)
        views.setViewVisibility(R.id.widget_title, View.GONE)
        views.setViewVisibility(R.id.widget_step, View.GONE)
        views.setViewVisibility(R.id.widget_progress, View.GONE)
        views.setTextViewText(R.id.widget_label, message)
        views.setViewVisibility(R.id.widget_label, View.VISIBLE)
    }

    /** L'image rangée par l'app (petite : 256 px au plus). */
    private fun loadBitmap(path: String): Bitmap? {
        if (path.isEmpty()) return null
        val file = File(path)
        if (!file.exists()) return null
        return try {
            BitmapFactory.decodeFile(file.absolutePath)
        } catch (error: Exception) {
            null
        }
    }

    companion object {
        /** Même clé que RoutineWidget.dataKey dans l'app. */
        const val DATA_KEY = "sawti_routine_widget"

        /** Son chemin est celui de « Ma journée » dans l'app. */
        const val LAUNCH_URI = "sawti://widget/schedule"
    }
}

/** Une étape : son mot et le fichier de son image (ou vide). */
data class WidgetStep(val label: String, val image: String)

/** Une routine telle que l'app l'a rangée. */
data class WidgetRoutine(
    val id: String,
    val name: String,
    val moment: String,
    val date: String,
    val done: Int,
    val steps: List<WidgetStep>,
) {
    /** Étapes faites aujourd'hui (0 si l'avancement date d'un autre jour). */
    fun doneToday(today: String): Int = if (date == today) done else 0
}

/** Toutes les données du widget. */
data class WidgetState(
    val rtl: Boolean,
    val pictosSeuls: Boolean,
    val theme: String,
    val clairDe: Int,
    val sombreDe: Int,
    val texts: Map<String, String>,
    val routines: List<WidgetRoutine>,
) {
    fun text(key: String, fallback: String): String =
        texts[key]?.takeIf { it.isNotEmpty() } ?: fallback

    private fun minutesNow(): Int {
        val now = Calendar.getInstance()
        return now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
    }

    /** Comme momentOfDay : matin avant midi, soir dès 18 h. */
    private fun momentNow(): String {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return when {
            hour < 12 -> "matin"
            hour < 18 -> "apres-midi"
            else -> "soir"
        }
    }

    /** Comme routineForNow : celle du moment, sinon la première. */
    fun routineForNow(): WidgetRoutine? {
        if (routines.isEmpty()) return null
        val moment = momentNow()
        return routines.firstOrNull { it.moment == moment } ?: routines.first()
    }

    /** Le jour au format AAAA-MM-JJ, comme routineDay dans l'app. */
    fun today(): String {
        val now = Calendar.getInstance()
        return String.format(
            Locale.ROOT,
            "%04d-%02d-%02d",
            now.get(Calendar.YEAR),
            now.get(Calendar.MONTH) + 1,
            now.get(Calendar.DAY_OF_MONTH),
        )
    }

    /** Même choix que le thème de l'app (automatique : selon l'heure). */
    fun isDark(): Boolean = when (theme) {
        "sombre" -> true
        "clair" -> false
        else -> !isBetween(minutesNow(), clairDe, sombreDe)
    }

    /** Comme isBetween dans l'app : gère le passage de minuit. */
    private fun isBetween(m: Int, start: Int, end: Int): Boolean {
        if (start == end) return false
        return if (start < end) m in start until end else (m >= start || m < end)
    }

    companion object {
        private val empty = WidgetState(
            rtl = Locale.getDefault().language == "ar",
            pictosSeuls = false,
            theme = "auto",
            clairDe = 420,
            sombreDe = 1140,
            texts = emptyMap(),
            routines = emptyList(),
        )

        fun read(raw: String?): WidgetState {
            if (raw.isNullOrEmpty()) return empty
            return try {
                val json = JSONObject(raw)
                val textsJson = json.optJSONObject("texts")
                val texts = mutableMapOf<String, String>()
                textsJson?.keys()?.forEach { key -> texts[key] = textsJson.optString(key) }
                val routinesJson = json.optJSONArray("routines")
                val routines = mutableListOf<WidgetRoutine>()
                for (i in 0 until (routinesJson?.length() ?: 0)) {
                    val r = routinesJson!!.getJSONObject(i)
                    val stepsJson = r.optJSONArray("steps")
                    val steps = mutableListOf<WidgetStep>()
                    for (j in 0 until (stepsJson?.length() ?: 0)) {
                        val st = stepsJson!!.getJSONObject(j)
                        steps.add(WidgetStep(st.optString("label"), st.optString("image")))
                    }
                    routines.add(
                        WidgetRoutine(
                            id = r.optString("id"),
                            name = r.optString("name"),
                            moment = r.optString("moment"),
                            date = r.optString("date"),
                            done = r.optInt("done"),
                            steps = steps,
                        ),
                    )
                }
                WidgetState(
                    rtl = json.optString("lang") == "ar",
                    pictosSeuls = json.optBoolean("pictosSeuls"),
                    theme = json.optString("theme", "auto"),
                    clairDe = json.optInt("clairDe", 420),
                    sombreDe = json.optInt("sombreDe", 1140),
                    texts = texts,
                    routines = routines,
                )
            } catch (error: Exception) {
                empty
            }
        }
    }
}
