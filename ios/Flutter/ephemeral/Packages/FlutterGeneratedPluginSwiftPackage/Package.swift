// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.
//
// Generated file. Do not edit.
//

import PackageDescription

let package = Package(
    name: "FlutterGeneratedPluginSwiftPackage",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "FlutterGeneratedPluginSwiftPackage", type: .static, targets: ["FlutterGeneratedPluginSwiftPackage"])
    ],
    dependencies: [
        .package(name: "flutter_keyboard_visibility_temp_fork", path: "../.packages/flutter_keyboard_visibility_temp_fork-0.1.6"),
        .package(name: "flutter_local_notifications", path: "../.packages/flutter_local_notifications-23.0.4"),
        .package(name: "flutter_secure_storage_darwin", path: "../.packages/flutter_secure_storage_darwin-0.4.3"),
        .package(name: "google_sign_in_ios", path: "../.packages/google_sign_in_ios-6.4.0"),
        .package(name: "image_picker_ios", path: "../.packages/image_picker_ios-0.8.13+16"),
        .package(name: "integration_test", path: "../.packages/integration_test"),
        .package(name: "is_ios_simulator", path: "../.packages/is_ios_simulator-1.0.1"),
        .package(name: "package_info_plus", path: "../.packages/package_info_plus-10.2.2"),
        .package(name: "quill_native_bridge_ios", path: "../.packages/quill_native_bridge_ios-0.0.3"),
        .package(name: "sentry_flutter", path: "../.packages/sentry_flutter-10.6.0"),
        .package(name: "share_plus", path: "../.packages/share_plus-13.3.1"),
        .package(name: "shared_preferences_foundation", path: "../.packages/shared_preferences_foundation-2.6.2"),
        .package(name: "url_launcher_ios", path: "../.packages/url_launcher_ios-6.4.2"),
        .package(name: "workmanager_apple", path: "../.packages/workmanager_apple-0.9.11"),
        .package(name: "FlutterFramework", path: "../.packages/FlutterFramework")
    ],
    targets: [
        .target(
            name: "FlutterGeneratedPluginSwiftPackage",
            dependencies: [
                .product(name: "flutter-keyboard-visibility-temp-fork", package: "flutter_keyboard_visibility_temp_fork"),
                .product(name: "flutter-local-notifications", package: "flutter_local_notifications"),
                .product(name: "flutter-secure-storage-darwin", package: "flutter_secure_storage_darwin"),
                .product(name: "google-sign-in-ios", package: "google_sign_in_ios"),
                .product(name: "image-picker-ios", package: "image_picker_ios"),
                .product(name: "integration-test", package: "integration_test"),
                .product(name: "is-ios-simulator", package: "is_ios_simulator"),
                .product(name: "package-info-plus", package: "package_info_plus"),
                .product(name: "quill-native-bridge-ios", package: "quill_native_bridge_ios"),
                .product(name: "sentry-flutter", package: "sentry_flutter"),
                .product(name: "share-plus", package: "share_plus"),
                .product(name: "shared-preferences-foundation", package: "shared_preferences_foundation"),
                .product(name: "url-launcher-ios", package: "url_launcher_ios"),
                .product(name: "workmanager-apple", package: "workmanager_apple"),
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ]
        )
    ]
)
