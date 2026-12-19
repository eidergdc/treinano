package com.treinano.app

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private companion object {
        const val CANAL = "com.treinano.app/workout_service"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL)
            .setMethodCallHandler { chamada, resposta ->
                when (chamada.method) {
                    "start", "update" -> {
                        val acao =
                            if (chamada.method == "start") WorkoutService.ACTION_START
                            else WorkoutService.ACTION_UPDATE
                        val intent = Intent(this, WorkoutService::class.java).apply {
                            action = acao
                            putExtra(WorkoutService.EXTRA_TITLE, chamada.argument<String>("titulo"))
                            putExtra(WorkoutService.EXTRA_TEXT, chamada.argument<String>("texto"))
                        }
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            resposta.success(true)
                        } catch (erro: Exception) {
                            // Em Android 12+ iniciar um servico em primeiro plano
                            // com o app em segundo plano lanca excecao. Nao e
                            // fatal: o treino continua, so sem a garantia de que
                            // o processo fica vivo com a tela apagada.
                            resposta.success(false)
                        }
                    }
                    "stop" -> {
                        val intent = Intent(this, WorkoutService::class.java).apply {
                            action = WorkoutService.ACTION_STOP
                        }
                        try {
                            startService(intent)
                        } catch (_: Exception) {
                            // Servico ja parado ou app em segundo plano: nada a fazer.
                        }
                        resposta.success(true)
                    }
                    else -> resposta.notImplemented()
                }
            }
    }
}
