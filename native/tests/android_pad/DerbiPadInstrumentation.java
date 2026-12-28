package com.derbi.padfixture;
import android.app.Activity;
import android.app.Instrumentation;
import android.content.Intent;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.InputDevice;
import android.view.KeyEvent;

/** Native Activity dispatcher test using actual registered uinput controller device ID.
 * AOSP InputDispatcher remaps UiAutomation-injected IDs to virtual keyboard, so
 * the hybrid-source subtest deliberately exercises Activity.dispatchKeyEvent
 * on UI thread. Real physical HID test separately exercises full OS path.
 * This ephemeral fixture is same-signed only in CI, never distributed. */
public final class DerbiPadInstrumentation extends Instrumentation {
    private Bundle args;
    @Override public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        args = arguments;
        start();
    }
    @Override public void onStart() {
        Bundle result = new Bundle();
        InputDevice device = null;
        for (int id : InputDevice.getDeviceIds()) {
            InputDevice candidate = InputDevice.getDevice(id);
            if (candidate != null && candidate.getName().contains("DERBI QA USB Controller")) {
                device = candidate; break;
            }
        }
        if (device == null || (!device.supportsSource(InputDevice.SOURCE_GAMEPAD)
            && !device.supportsSource(InputDevice.SOURCE_JOYSTICK))) {
            result.putString("stream", "FAIL missing real Android HID device\n");
            finish(Activity.RESULT_CANCELED, result); return;
        }
        Intent intent = new Intent(Intent.ACTION_MAIN)
            .setClassName("com.derbi.mobile.test", "com.godot.game.GodotApp")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            .putExtra("command_line_params", new String[] {"--rendering-method", "gl_compatibility", "--", "--derbi-pad-audit"});
        final Activity game = startActivitySync(intent);
        waitForIdleSync();
        SystemClock.sleep(16000);
        int src = "gamepad".equals(args.getString("source")) ? InputDevice.SOURCE_GAMEPAD : InputDevice.SOURCE_KEYBOARD;
        String raw = args.getString("keys");
        boolean success = true;
        StringBuilder out = new StringBuilder("device=").append(device.getId()).append(" injectedSource=").append(src).append("\n");
        for (String p : raw.split(",")) {
            String[] fields = p.split(":");
            int key = Integer.parseInt(fields[0]);
            int scan = fields.length > 1 ? Integer.parseInt(fields[1]) : 0;
            long down = SystemClock.uptimeMillis();
            KeyEvent pressed = new KeyEvent(down, down, KeyEvent.ACTION_DOWN, key, 0, 0,
                device.getId(), scan, 0, src);
            final boolean[] dispatched = new boolean[2];
            runOnMainSync(() -> dispatched[0] = game.dispatchKeyEvent(pressed));
            boolean pd = dispatched[0];
            SystemClock.sleep(550);
            KeyEvent released = new KeyEvent(down, SystemClock.uptimeMillis(), KeyEvent.ACTION_UP, key, 0, 0,
                device.getId(), scan, 0, src);
            runOnMainSync(() -> dispatched[1] = game.dispatchKeyEvent(released));
            boolean pu = dispatched[1];
            out.append("key=").append(key).append(" down=").append(pd).append(" up=").append(pu).append(" scan=").append(scan).append("\n");
            success &= pd && pu;
            SystemClock.sleep((key == 96 || key == 97) ? 3500 : 900);
        }
        SystemClock.sleep(8000);
        result.putString("stream", out.toString());
        finish(success ? Activity.RESULT_OK : Activity.RESULT_CANCELED, result);
    }
}
