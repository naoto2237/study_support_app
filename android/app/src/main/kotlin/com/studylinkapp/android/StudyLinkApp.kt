package com.studylinkapp.android

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.pravera.flutter_foreground_task.FlutterForegroundTaskLifecycleListener
import com.pravera.flutter_foreground_task.FlutterForegroundTaskPlugin
import com.pravera.flutter_foreground_task.FlutterForegroundTaskStarter
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// 減るタイマーが終わったことを、音と振動のある通知で知らせる。
// アプリの画面と、通知のタイマー（アプリを閉じても動く側）の両方から呼べる。
class StudyLinkApp : Application() {
    override fun onCreate() {
        super.onCreate()

        FlutterForegroundTaskPlugin.addTaskLifecycleListener(
            object : FlutterForegroundTaskLifecycleListener {
                override fun onEngineCreate(flutterEngine: FlutterEngine?) {
                    flutterEngine?.let { TimerAlert.register(applicationContext, it) }
                }

                override fun onTaskStart(starter: FlutterForegroundTaskStarter) {}
                override fun onTaskRepeatEvent() {}
                override fun onTaskDestroy() {}
                override fun onEngineWillDestroy() {}
            }
        )
    }
}

object TimerAlert {
    private const val CHANNEL = "timer_finished"
    private const val ID = 7301

    fun register(context: Context, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "study_link/timer_alert")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        show(context)
                        result.success(null)
                    }
                    "cancel" -> {
                        NotificationManagerCompat.from(context).cancel(ID)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun show(context: Context) {
        val manager = NotificationManagerCompat.from(context)
        if (!manager.areNotificationsEnabled()) return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL, "タイマーの終わり", NotificationManager.IMPORTANCE_HIGH
            ).apply { enableVibration(true) }
            context.getSystemService(NotificationManager::class.java)
                .createNotificationChannel(channel)
        }

        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            PendingIntent.getActivity(
                context, 0, it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("タイマーが終わりました")
            .setContentText("おつかれさまでした")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            // 画面と通知のタイマーの両方から呼ばれても、鳴るのは1回だけ
            .setOnlyAlertOnce(true)
            .setAutoCancel(true)
            .setContentIntent(open)
            .build()

        try {
            manager.notify(ID, notification)
        } catch (e: SecurityException) {
            // 通知が許されていないときは、何もしない
        }
    }
}
