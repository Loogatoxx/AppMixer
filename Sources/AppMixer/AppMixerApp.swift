import SwiftUI
import AppKit

@available(macOS 14.2, *)
@main
struct AppMixerApp: App {
    @StateObject private var model = MixerViewModel()

    var body: some Scene {
        MenuBarExtra("AppMixer", systemImage: "slider.vertical.3") {
            ContentView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
