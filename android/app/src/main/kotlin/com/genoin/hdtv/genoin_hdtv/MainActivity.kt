package com.genoin.hdtv.genoin_hdtv

import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.util.Rational
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.genoin.hdtv/pip"
    private var methodChannel: MethodChannel? = null
    private var isPlaying = true
    private var receiverRegistered = false

    private val ACTION_MEDIA_CONTROL = "com.genoin.hdtv.PIP_CONTROL"
    private val EXTRA_CONTROL_TYPE = "control_type"

    private val CONTROL_TYPE_PREV = 1
    private val CONTROL_TYPE_PLAY_PAUSE = 2
    private val CONTROL_TYPE_NEXT = 3

    private val pipReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent == null || ACTION_MEDIA_CONTROL != intent.action) return
            val controlType = intent.getIntExtra(EXTRA_CONTROL_TYPE, 0)
            when (controlType) {
                CONTROL_TYPE_PREV -> methodChannel?.invokeMethod("onPipAction", "prev")
                CONTROL_TYPE_PLAY_PAUSE -> methodChannel?.invokeMethod("onPipAction", "play_pause")
                CONTROL_TYPE_NEXT -> methodChannel?.invokeMethod("onPipAction", "next")
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        // Extend layout behind notch/cutout (Android 9+)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val attrib = window.attributes
            attrib.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            window.attributes = attrib
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "enterPipMode" -> {
                    val width = call.argument<Int>("width") ?: 16
                    val height = call.argument<Int>("height") ?: 9
                    isPlaying = call.argument<Boolean>("isPlaying") ?: true
                    val success = enterPip(width, height)
                    result.success(success)
                }
                "isPipSupported" -> {
                    result.success(isPipSupported())
                }
                "isPipActive" -> {
                    result.success(isPipActive())
                }
                "updatePlaybackState" -> {
                    isPlaying = call.argument<Boolean>("isPlaying") ?: true
                    updatePipParams()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isPipSupported(): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                packageManager.hasSystemFeature(android.content.pm.PackageManager.FEATURE_PICTURE_IN_PICTURE)
    }

    private fun isPipActive(): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && isInPictureInPictureMode
    }

    private fun enterPip(width: Int, height: Int): Boolean {
        if (!isPipSupported()) return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val params = buildPipParams(width, height)
                enterPictureInPictureMode(params)
            } catch (e: Exception) {
                false
            }
        } else {
            false
        }
    }

    private fun buildPipParams(width: Int, height: Int): PictureInPictureParams {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val builder = PictureInPictureParams.Builder()
            val aspectRatio = Rational(width.coerceAtLeast(1), height.coerceAtLeast(1))
            builder.setAspectRatio(aspectRatio)

            val actions = ArrayList<RemoteAction>()

            // 1. Previous Channel Button
            val prevIntent = Intent(ACTION_MEDIA_CONTROL).putExtra(EXTRA_CONTROL_TYPE, CONTROL_TYPE_PREV)
            val prevPending = PendingIntent.getBroadcast(this, CONTROL_TYPE_PREV, prevIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val prevAction = RemoteAction(
                Icon.createWithResource(this, android.R.drawable.ic_media_previous),
                "Previous",
                "Previous Channel",
                prevPending
            )
            actions.add(prevAction)

            // 2. Play / Pause Toggle Button
            val playPauseIntent = Intent(ACTION_MEDIA_CONTROL).putExtra(EXTRA_CONTROL_TYPE, CONTROL_TYPE_PLAY_PAUSE)
            val playPausePending = PendingIntent.getBroadcast(this, CONTROL_TYPE_PLAY_PAUSE, playPauseIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val playPauseIcon = if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
            val playPauseTitle = if (isPlaying) "Pause" else "Play"
            val playPauseAction = RemoteAction(
                Icon.createWithResource(this, playPauseIcon),
                playPauseTitle,
                playPauseTitle,
                playPausePending
            )
            actions.add(playPauseAction)

            // 3. Next Channel Button
            val nextIntent = Intent(ACTION_MEDIA_CONTROL).putExtra(EXTRA_CONTROL_TYPE, CONTROL_TYPE_NEXT)
            val nextPending = PendingIntent.getBroadcast(this, CONTROL_TYPE_NEXT, nextIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val nextAction = RemoteAction(
                Icon.createWithResource(this, android.R.drawable.ic_media_next),
                "Next",
                "Next Channel",
                nextPending
            )
            actions.add(nextAction)

            builder.setActions(actions)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                builder.setAutoEnterEnabled(true)
            }

            return builder.build()
        } else {
            throw UnsupportedOperationException("PiP requires Android 8.0+")
        }
    }

    private fun updatePipParams() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && isInPictureInPictureMode) {
            try {
                setPictureInPictureParams(buildPipParams(16, 9))
            } catch (_: Exception) {}
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (isPipSupported()) {
            enterPip(16, 9)
        }
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: android.content.res.Configuration?) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        if (isInPictureInPictureMode) {
            if (!receiverRegistered) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    registerReceiver(pipReceiver, IntentFilter(ACTION_MEDIA_CONTROL), RECEIVER_NOT_EXPORTED)
                } else {
                    registerReceiver(pipReceiver, IntentFilter(ACTION_MEDIA_CONTROL))
                }
                receiverRegistered = true
            }
        } else {
            if (receiverRegistered) {
                try {
                    unregisterReceiver(pipReceiver)
                } catch (_: Exception) {}
                receiverRegistered = false
            }
        }
        methodChannel?.invokeMethod("onPipModeChanged", isInPictureInPictureMode)
    }

    override fun onDestroy() {
        if (receiverRegistered) {
            try {
                unregisterReceiver(pipReceiver)
            } catch (_: Exception) {}
            receiverRegistered = false
        }
        super.onDestroy()
    }
}
