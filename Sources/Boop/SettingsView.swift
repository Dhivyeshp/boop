import SwiftUI

/// Everything that can be turned on and off, in one window.
struct SettingsView: View {
    let model: NotchModel
    @Environment(\.accessibilityReduceTransparency) private var isOpaque

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                FaceView(face: model.face, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Settings").font(.system(size: 20, weight: .semibold))
                    Text("Boop \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                        .font(.system(size: 12)).foregroundStyle(.white.opacity(0.6))
                }
            }
            Choices(model: model, isFull: true)
            Spacer(minLength: 0)
        }
        .padding(28)
        .padding(.top, 16)
        .frame(width: GlassWindow.settingsSize.width, height: GlassWindow.settingsSize.height, alignment: .topLeading)
        .background {
            ZStack {
                BehindWindowBlur()
                Color.black.opacity(isOpaque ? 1 : 0.42)
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}
