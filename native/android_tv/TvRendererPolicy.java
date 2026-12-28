package com.godot.game;

import android.app.Activity;
import android.app.UiModeManager;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.util.Log;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/** TV-only initial renderer policy, applied before Godot creates any graphics surface.
 * Keep the already-working mobile renderer on Vulkan-capable physical TVs.
 * Choose the supported Compatibility path only when the TV reports no
 * Vulkan 1.0 hardware feature. Phone behavior and saved quality are unchanged.
 */
public final class TvRendererPolicy {
    private TvRendererPolicy() {}

    public static void apply(Activity activity) {
        UiModeManager ui = (UiModeManager) activity.getSystemService(Context.UI_MODE_SERVICE);
        PackageManager pm = activity.getPackageManager();
        boolean television = (ui != null && ui.getCurrentModeType() == Configuration.UI_MODE_TYPE_TELEVISION)
            || (pm.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
                && !pm.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN));
        if (!television) return;
        Intent intent = activity.getIntent();
        if (intent == null) return;
        String[] incoming = intent.getStringArrayExtra("command_line_params");
        List<String> args = new ArrayList<>();
        if (incoming != null) args.addAll(Arrays.asList(incoming));
        int marker = args.indexOf("--");
        int boundary = marker < 0 ? args.size() : marker;
        for (int i = 0; i < boundary; i++) {
            if ("--rendering-method".equals(args.get(i)) || "--rendering-driver".equals(args.get(i))) {
                Log.i("DERBITvRenderer", "TV explicit renderer override retained");
                return;
            }
        }
        if (android.os.Build.VERSION.SDK_INT >= 24
                && pm.hasSystemFeature(PackageManager.FEATURE_VULKAN_HARDWARE_VERSION, 0x00400000)) {
            Log.i("DERBITvRenderer", "Android TV Vulkan capability present; project renderer retained");
            return;
        }
        args.add(boundary, "--rendering-method");
        args.add(boundary + 1, "gl_compatibility");
        intent.putExtra("command_line_params", args.toArray(new String[0]));
        Log.i("DERBITvRenderer", "Android TV automatic gl_compatibility before Godot startup");
    }
}
