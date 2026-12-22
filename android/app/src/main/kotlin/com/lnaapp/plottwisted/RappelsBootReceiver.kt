package com.lnaapp.plottwisted

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDateTime
import java.time.ZoneId

/**
 * Redémarrage du téléphone ou mise à jour de l'appli : les rappels planifiés sont reposés par le récepteur du module
 * de notifications (ScheduledNotificationBootReceiver), qui affiche aussitôt ceux dont l'heure est passée pendant
 * l'extinction. Garde voulue par PT prime (22/12) : avant de lui passer la main, on retire de sa liste les rappels
 * UNIQUES dont l'heure est passée depuis plus d'une heure. Les rappels qui reviennent (heure du jour, répétition) ne
 * sont pas touchés : le module calcule lui-même leur prochaine date.
 *
 * L'énigme du jour déjà trouvée n'a plus de rappel ce jour-là : le jeu l'annule dès qu'elle est trouvée (rappels
 * datés, ids 30 à 43), il n'est donc plus dans la liste.
 *
 * La liste est celle que le module enregistre (SharedPreferences « scheduled_notifications », tableau JSON des
 * NotificationDetails : `scheduledDateTime` en heure locale ISO et `timeZoneName`). Toute erreur de lecture laisse le
 * module faire comme avant, sans garde.
 */
class RappelsBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            retirerRappelsPerimes(context, System.currentTimeMillis())
        } catch (e: Exception) {
            // Jamais bloquant : au pire, le comportement du module sans la garde.
        }
        ScheduledNotificationBootReceiver().onReceive(context, intent)
    }

    companion object {
        private const val LISTE = "scheduled_notifications"
        private const val UNE_HEURE_MS = 60L * 60L * 1000L

        fun retirerRappelsPerimes(context: Context, maintenant: Long) {
            val prefs = context.getSharedPreferences(LISTE, Context.MODE_PRIVATE)
            val json = prefs.getString(LISTE, null) ?: return
            val gardes = filtrer(json, maintenant) ?: return
            prefs.edit().putString(LISTE, gardes).commit()
        }

        /** La liste sans les rappels uniques passés depuis plus d'une heure ; null si rien ne change. */
        fun filtrer(json: String, maintenant: Long): String? {
            val liste = JSONArray(json)
            val gardes = JSONArray()
            var retires = 0
            for (i in 0 until liste.length()) {
                val rappel = liste.getJSONObject(i)
                if (estPerime(rappel, maintenant)) retires++ else gardes.put(rappel)
            }
            return if (retires == 0) null else gardes.toString()
        }

        private fun renseigne(rappel: JSONObject, cle: String): Boolean = rappel.has(cle) && !rappel.isNull(cle)

        private fun estPerime(rappel: JSONObject, maintenant: Long): Boolean {
            if (renseigne(rappel, "repeatInterval") || renseigne(rappel, "repeatIntervalMilliseconds") ||
                renseigne(rappel, "matchDateTimeComponents") ||
                renseigne(rappel, "scheduledNotificationRepeatFrequency")
            ) {
                return false
            }
            val quand = rappel.optString("scheduledDateTime", "")
            val fuseau = rappel.optString("timeZoneName", "")
            if (quand.isEmpty() || fuseau.isEmpty()) return false
            val instant = LocalDateTime.parse(quand).atZone(ZoneId.of(fuseau)).toInstant().toEpochMilli()
            return instant < maintenant - UNE_HEURE_MS
        }
    }
}
