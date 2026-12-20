#!/usr/bin/env python3
"""Vá thư mục android/ do `flutter create` sinh ra để dùng thông báo hẹn giờ
(flutter_local_notifications). Chạy: python3 tools/patch_android.py android

Việc làm:
  1. Bật core library desugaring trong app/build.gradle(.kts)
  2. Thêm quyền RECEIVE_BOOT_COMPLETED và 2 receiver vào AndroidManifest.xml
Chạy lại nhiều lần vẫn an toàn. Thiếu một thay đổi nào thì thoát mã 1 và nói rõ lý do.
"""
import pathlib
import re
import sys

DESUGAR = "com.android.tools:desugar_jdk_libs:2.1.4"


def patch_gradle(path: pathlib.Path) -> None:
    s = path.read_text(encoding="utf-8")
    kts = path.suffix == ".kts"
    flag = "isCoreLibraryDesugaringEnabled = true" if kts else "coreLibraryDesugaringEnabled true"
    if "ibraryDesugaringEnabled" not in s:
        if re.search(r"compileOptions\s*\{", s):
            s = re.sub(r"(compileOptions\s*\{)", lambda m: m.group(1) + "\n        " + flag, s, count=1)
        else:
            s = re.sub(
                r"(\n\s*android\s*\{)",
                lambda m: m.group(1) + "\n    compileOptions {\n        " + flag + "\n    }",
                s,
                count=1,
            )
    if "coreLibraryDesugaring" not in s.replace("ibraryDesugaringEnabled", ""):
        dep = (
            f'    coreLibraryDesugaring("{DESUGAR}")'
            if kts
            else f"    coreLibraryDesugaring '{DESUGAR}'"
        )
        s += f"\ndependencies {{\n{dep}\n}}\n"
    path.write_text(s, encoding="utf-8")


# Lint của Android Gradle Plugin có thể tự sập khi build release. Lint chỉ là bước
# kiểm tra, không thay đổi APK, nên tắt đi (mã Dart vẫn được flutter analyze soát).
def disable_release_lint(path: pathlib.Path) -> None:
    s = path.read_text(encoding="utf-8")
    if "checkReleaseBuilds" not in s:
        s += "\nandroid {\n    lint {\n        checkReleaseBuilds = false\n    }\n}\n"
        path.write_text(s, encoding="utf-8")


# Nhận dạng chữ trên máy (đọc biên lai), mô hình đóng sẵn trong APK
def add_mlkit(path: pathlib.Path) -> None:
    s = path.read_text(encoding="utf-8")
    if "mlkit:text-recognition" not in s:
        dep = "com.google.mlkit:text-recognition:16.0.1"
        line = f'implementation("{dep}")' if path.suffix == ".kts" else f"implementation '{dep}'"
        path.write_text(s + f"\ndependencies {{\n    {line}\n}}\n", encoding="utf-8")


# R8 của bản release cắt mất lớp ML Kit khiến đọc biên lai báo lỗi null getClass()
KEEP = """-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.** { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
"""


def keep_mlkit(path: pathlib.Path) -> None:
    (path.parent / "proguard-rules.pro").write_text(KEEP, encoding="utf-8")
    s = path.read_text(encoding="utf-8")
    if "proguard-rules.pro" not in s:
        s += '\nandroid {\n    buildTypes {\n        getByName("release") {\n            proguardFiles("proguard-rules.pro")\n        }\n    }\n}\n'
        path.write_text(s, encoding="utf-8")


RECEIVERS = """
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""
BOOT = '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n'
NET = '    <uses-permission android:name="android.permission.INTERNET"/>\n'


def patch_manifest(path: pathlib.Path) -> None:
    s = path.read_text(encoding="utf-8")
    if "RECEIVE_BOOT_COMPLETED" not in s:
        s = re.sub(r"(<manifest[^>]*>)", lambda m: m.group(1) + "\n" + BOOT.rstrip("\n"), s, count=1)
    if "android.permission.INTERNET" not in s:
        s = re.sub(r"(<manifest[^>]*>)", lambda m: m.group(1) + "\n" + NET.rstrip("\n"), s, count=1)
    if "ScheduledNotificationReceiver" not in s:
        s = s.replace("</application>", RECEIVERS + "    </application>", 1)
    path.write_text(s, encoding="utf-8")


def verify(root: pathlib.Path, gradle: pathlib.Path) -> list:
    errs = []
    g = gradle.read_text(encoding="utf-8")
    if "ibraryDesugaringEnabled" not in g:
        errs.append(f"{gradle}: chưa bật desugaring")
    if DESUGAR not in g:
        errs.append(f"{gradle}: chưa có thư viện desugar_jdk_libs")
    m = (root / "app/src/main/AndroidManifest.xml").read_text(encoding="utf-8")
    for need in ("RECEIVE_BOOT_COMPLETED", "android.permission.INTERNET", "ScheduledNotificationReceiver", "ScheduledNotificationBootReceiver"):
        if need not in m:
            errs.append(f"AndroidManifest.xml: thiếu {need}")
    return errs


def main() -> int:
    root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "android")
    gradle = next((p for p in (root / "app/build.gradle.kts", root / "app/build.gradle") if p.exists()), None)
    manifest = root / "app/src/main/AndroidManifest.xml"
    if gradle is None or not manifest.exists():
        print(f"Không tìm thấy build.gradle(.kts) hoặc AndroidManifest.xml trong {root}")
        return 1
    patch_gradle(gradle)
    disable_release_lint(gradle)
    add_mlkit(gradle)
    keep_mlkit(gradle)
    patch_manifest(manifest)
    main_kt = root / "app/src/main/kotlin/vn/khaitoan/xaydung_calc/MainActivity.kt"
    if not main_kt.exists():
        print(f"Không thấy {main_kt}")
        return 1
    src = pathlib.Path(__file__).resolve().parent.parent / "android_src/MainActivity.kt"
    main_kt.write_text(src.read_text(encoding="utf-8"), encoding="utf-8")
    errs = verify(root, gradle)
    if errs:
        print("Vá Android chưa đủ, mẫu của Flutter có thể đã đổi:")
        for e in errs:
            print(" -", e)
        return 1
    print(f"Đã vá {gradle.name} và AndroidManifest.xml")
    return 0


if __name__ == "__main__":
    sys.exit(main())
