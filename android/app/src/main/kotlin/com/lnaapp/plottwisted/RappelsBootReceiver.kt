package com.lnaapp.plottwisted

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter

/**
 * Redémarrage du téléphone ou mise à jour de l'appli : les rappels planifiés sont reposés par le récepteur du module
 * de notifications (ScheduledNotificationBootReceiver), qui affiche aussitôt ceux dont l'heure est passée pendant
 * l'extinction. Garde voulue par PT prime (22/12) : avant de lui passer la main, on retire de sa liste les rappels
 * UNIQUES dont l'heure est passée depuis plus d'une heure.
 *
 * Les rappels RÉPÉTÉS (Défi de 18 h, énigme de la semaine) passés depuis plus d'une heure ne sont pas retirés : le
 * module les reposerait à leur date d'origine, déjà passée, et les afficherait aussitôt. On avance leur date à la
 * PROCHAINE occurrence (même heure, même répétition quotidienne ou hebdomadaire). Les autres formes de répétition
 * ne sont pas touchées.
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

        /**
         * La liste après la garde : les rappels uniques passés depuis plus d'une heure sont retirés, les rappels
         * répétés (quotidien, hebdomadaire) passés depuis plus d'une heure sont avancés à leur prochaine occurrence
         * (même heure, même répétition). Null si rien ne change.
         */
        fun filtrer(json: String, maintenant: Long): String? {
            val liste = JSONArray(json)
            val gardes = JSONArray()
            var changements = 0
            for (i in 0 until liste.length()) {
                val rappel = liste.getJSONObject(i)
                when (traiter(rappel, maintenant)) {
                    RETIRER -> changements++
                    AVANCE -> {
                        changements++
                        gardes.put(rappel)
                    }
                    else -> gardes.put(rappel)
                }
            }
            return if (changements == 0) null else gardes.toString()
        }

        private const val GARDER = 0
        private const val RETIRER = 1
        private const val AVANCE = 2

        private fun renseigne(rappel: JSONObject, cle: String): Boolean = rappel.has(cle) && !rappel.isNull(cle)

        /**
         * Que faire de ce rappel : le GARDER tel quel, le RETIRER (unique et périmé), ou l'AVANCE (répété : la date
         * enregistrée est remplacée par la prochaine occurrence, dans [rappel]). Un rappel dont la forme n'est pas
         * connue (répétition par durée, jour du mois, date) est gardé tel quel, comme avant.
         */
        private fun traiter(rappel: JSONObject, maintenant: Long): Int {
            if (renseigne(rappel, "repeatInterval") || renseigne(rappel, "repeatIntervalMilliseconds")) return GARDER
            val quand = rappel.optString("scheduledDateTime", "")
            val fuseau = rappel.optString("timeZoneName", "")
            if (quand.isEmpty() || fuseau.isEmpty()) return GARDER
            val zone = ZoneId.of(fuseau)
            var local = LocalDateTime.parse(quand)
            val limite = maintenant - UNE_HEURE_MS
            if (local.atZone(zone).toInstant().toEpochMilli() >= limite) return GARDER

            val frequence = if (renseigne(rappel, "scheduledNotificationRepeatFrequency")) {
                rappel.optString("scheduledNotificationRepeatFrequency", "")
            } else ""
            val composantes = if (renseigne(rappel, "matchDateTimeComponents")) {
                rappel.optString("matchDateTimeComponents", "")
            } else ""
            if (frequence.isEmpty() && composantes.isEmpty()) return RETIRER // rappel unique périmé

            val parSemaine = when {
                frequence == "Weekly" || composantes == "DayOfWeekAndTime" -> true
                frequence == "Daily" || composantes == "Time" -> false
                else -> return GARDER // répétition inconnue : on ne touche à rien
            }
            var tours = 0
            while (local.atZone(zone).toInstant().toEpochMilli() < limite && tours < 5000) {
                local = if (parSemaine) local.plusWeeks(1) else local.plusDays(1)
                tours++
            }
            if (local.atZone(zone).toInstant().toEpochMilli() < limite) return GARDER
            rappel.put("scheduledDateTime", DateTimeFormatter.ISO_LOCAL_DATE_TIME.format(local))
            return AVANCE
        }
    }
}
