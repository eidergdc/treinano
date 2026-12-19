package com.treinano.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/**
 * Servico em primeiro plano que roda enquanto um treino esta em andamento.
 *
 * Ele nao conta o tempo: quem conta e o timer em Dart. O papel deste servico
 * e impedir que o Android congele o processo quando a tela apaga. Sem ele o
 * app vira processo em cache, o timer para, e os avisos de "10s para voltar
 * a correr" so chegam pelo alarme do sistema — que e inexato e pode atrasar
 * minutos no Doze. Com o processo vivo, o aviso sai no segundo certo.
 *
 * O tipo declarado e `specialUse`. O tipo `health`, que seria o obvio para
 * um app de treino, exige BODY_SENSORS, ACTIVITY_RECOGNITION ou outra
 * permissao de sensor — e este app nao le sensor nenhum. Pedir uma delas so
 * para destravar o tipo seria pedir acesso que nao usamos.
 */
class WorkoutService : Service() {

    companion object {
        const val ACTION_START = "com.treinano.app.WORKOUT_START"
        const val ACTION_UPDATE = "com.treinano.app.WORKOUT_UPDATE"
        const val ACTION_STOP = "com.treinano.app.WORKOUT_STOP"

        const val EXTRA_TITLE = "titulo"
        const val EXTRA_TEXT = "texto"

        private const val CHANNEL_ID = "treinano_treino_ativo"
        private const val NOTIFICATION_ID = 2001
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        criarCanal()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                pararDeVez()
                return START_NOT_STICKY
            }
            ACTION_START, ACTION_UPDATE -> {
                val titulo = intent.getStringExtra(EXTRA_TITLE) ?: "Treino em andamento"
                val texto = intent.getStringExtra(EXTRA_TEXT) ?: "Toque para voltar ao treino."
                irParaPrimeiroPlano(titulo, texto)
            }
            else -> {
                // Intent nula acontece quando o sistema recria o servico.
                // Sem o estado do treino nao ha o que mostrar, entao saimos
                // em vez de deixar uma notificacao vazia presa na barra.
                pararDeVez()
                return START_NOT_STICKY
            }
        }
        return START_NOT_STICKY
    }

    private fun irParaPrimeiroPlano(titulo: String, texto: String) {
        val abrirApp = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val toque = PendingIntent.getActivity(
            this,
            0,
            abrirApp,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notificacao: Notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(titulo)
            .setContentText(texto)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(toque)
            .setOngoing(true)
            // Silenciosa: quem apita sao os avisos de descanso e de troca de
            // fase. Esta aqui e so o aviso permanente que o Android exige.
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_WORKOUT)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notificacao,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notificacao)
        }
    }

    private fun pararDeVez() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    private fun criarCanal() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val gerenciador = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (gerenciador.getNotificationChannel(CHANNEL_ID) != null) return
        val canal = NotificationChannel(
            CHANNEL_ID,
            "Treino em andamento",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Aviso permanente enquanto um treino esta acontecendo."
            setShowBadge(false)
            enableVibration(false)
            setSound(null, null)
        }
        gerenciador.createNotificationChannel(canal)
    }
}
