package com.berkanyldrim.noobducky;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Intent;
import android.os.Build;
import android.os.SystemClock;
import com.google.firebase.messaging.FirebaseMessaging;

/** Notices from the server. push.gd calls these; Firebase itself shows what arrives while the app is closed. */
public final class Push {
	private static final String CHANNEL = "match"; // the same as in server/internal/push
	private static final int RETRY_MS = 30_000;

	private static volatile String token = "";
	private static long asked = -RETRY_MS;

	/** This phone's address, or "" while there is none. Call it again and again. */
	public static String token(Activity activity) {
		NotificationManager manager = activity.getSystemService(NotificationManager.class);
		if (!manager.areNotificationsEnabled()) {
			return "";
		}
		long now = SystemClock.elapsedRealtime();
		if (token.isEmpty() && now - asked >= RETRY_MS) {
			asked = now;
			if (Build.VERSION.SDK_INT >= 26) {
				manager.createNotificationChannel(new NotificationChannel(CHANNEL, "Maçlar", NotificationManager.IMPORTANCE_HIGH));
			}
			try {
				FirebaseMessaging.getInstance().getToken().addOnSuccessListener(got -> token = got);
			} catch (IllegalStateException e) {
				// built without google-services.json
			}
		}
		return token;
	}

	/** Android asks at most twice, and before 13 not at all. */
	public static void ask(Activity activity) {
		if (Build.VERSION.SDK_INT >= 33) {
			activity.runOnUiThread(() -> activity.requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, 7301));
		}
	}

	/** The room of the notice that was tapped, once. */
	public static String tapped(Activity activity) {
		Intent intent = activity.getIntent();
		String room = intent == null ? null : intent.getStringExtra("room");
		if (room == null) {
			return "";
		}
		intent.removeExtra("room");
		return room;
	}
}
