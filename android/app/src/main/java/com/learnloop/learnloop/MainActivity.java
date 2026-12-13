package com.learnloop.learnloop;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public final class MainActivity extends FlutterActivity {
    @Override
    public void configureFlutterEngine(FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), "learnloop/storage")
                .setMethodCallHandler((call, result) -> {
                    if ("directory".equals(call.method)) {
                        result.success(getFilesDir().getAbsolutePath());
                    } else {
                        result.notImplemented();
                    }
                });
    }
}
