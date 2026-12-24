#!/usr/bin/env bash
# Generates android/ and ios/ and adds iOS permission texts.
set -euo pipefail
had_test=$([ -f test/widget_test.dart ] && echo 1 || echo 0)
flutter create --platforms=android,ios --org com.example --project-name scanpro .
[ "$had_test" = 1 ] || rm -f test/widget_test.dart
# camera_android_camerax needs concurrent-futures at compile time.
if ! grep -q concurrent-futures android/build.gradle.kts; then
  cat >>android/build.gradle.kts <<'G'
subprojects {
    if (name == "camera_android_camerax") {
        plugins.withId("com.android.library") {
            dependencies.add("implementation", "androidx.concurrent:concurrent-futures:1.2.0")
        }
    }
}
G
fi
if [ -n "${ANDROID_KEYSTORE_PATH:-}" ]; then
  cat >>android/app/build.gradle.kts <<'G'
android {
    signingConfigs {
        create("ci") {
            storeFile = file(System.getenv("ANDROID_KEYSTORE_PATH"))
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
        }
    }
    buildTypes { getByName("release") { signingConfig = signingConfigs.getByName("ci") } }
}
G
fi
if [ "$(uname)" = Darwin ]; then
  for k in NSCameraUsageDescription NSPhotoLibraryUsageDescription; do
    plutil -replace $k -string "ScanPro uses this to add document pages." ios/Runner/Info.plist
  done
  plutil -replace CFBundleLocalizations -json '["en","ru"]' ios/Runner/Info.plist
  # Tesseract on iOS reads tessdata from the app bundle, not from Flutter assets.
  rm -rf ios/Runner/tessdata && cp -R assets/tessdata ios/Runner/tessdata
  ruby -e 'require "xcodeproj"' 2>/dev/null || gem install xcodeproj
  ruby <<'RUBY'
require "xcodeproj"
project = Xcodeproj::Project.open("ios/Runner.xcodeproj")
group = project.main_group["Runner"]
unless group.files.any? { |f| f.path == "tessdata" }
  ref = group.new_reference("tessdata")
  ref.last_known_file_type = "folder"
  project.targets.find { |t| t.name == "Runner" }.resources_build_phase.add_file_reference(ref)
  project.save
end
RUBY
fi
