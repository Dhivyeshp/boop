import BoopCore
import SwiftUI

/// Small things that are handy to have one glance away.
struct ToolsView: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var tools: ToolsModel
    let isVisible: Bool

    var body: some View {
        // Something that stays: when the mirror takes the place of the tools, the page hasn't left the screen.
        ZStack {
            Color.clear
            MirrorSwitch(mirror: tools.mirror) {
                HStack(spacing: 8) {
                    tile { WeatherTile(tools: tools) }
                    tile { UsageTile(usage: tools.usage, tools: tools) }
                    ButtonGrid(tools: tools, awake: model.keepAwake).frame(width: 164)
                }
            }
        }
        .onChange(of: isVisible) { tools.setVisible($0) }
        .onAppear { tools.setVisible(isVisible) }
        .onDisappear { tools.setVisible(false) }
    }

    private func tile<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassPane(shape: RoundedRectangle(cornerRadius: 14, style: .continuous), strength: 0.7))
    }
}

/// The mirror takes the whole page while it is on.
private struct MirrorSwitch<Content: View>: View {
    @ObservedObject var mirror: MirrorModel
    @ViewBuilder let content: () -> Content

    var body: some View {
        if mirror.isOn {
            ZStack {
                Color.white.opacity(0.08)
                if let picture = mirror.picture { MirrorView(picture: picture) } else { ProgressView().controlSize(.small) } // until the camera has woken up
            }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Button(action: mirror.turnOff) { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)) }
                        .buttonStyle(RoundButtonStyle(size: 28)).padding(10).help("Close the mirror").accessibilityLabel("Close the mirror")
                }
                .accessibilityLabel("Mirror")
        } else {
            content().overlay(alignment: .bottom) {
                if let problem = mirror.problem { Text(problem).font(.system(size: 11, weight: .medium)).foregroundStyle(.orange) }
            }
        }
    }
}

private struct WeatherTile: View {
    @ObservedObject var tools: ToolsModel

    var body: some View {
        if let weather = tools.weather {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: weather.symbol).symbolRenderingMode(.multicolor).font(.system(size: 19))
                    Text(Weather.degrees(weather.temperature)).font(.system(size: 24, weight: .semibold, design: .rounded))
                }
                Text(weather.words).font(.system(size: 11, weight: .medium))
                Text("\(tools.place?.name ?? "Here"), \(Weather.degrees(weather.low)) to \(Weather.degrees(weather.high))")
                    .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 5) {
                Image(systemName: "cloud.sun").font(.system(size: 18))
                Text(tools.weatherProblem ?? (tools.place == nil ? "Set your city in the settings" : "Looking outside…"))
                    .font(.system(size: 11)).multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
        }
    }
}

private struct UsageTile: View {
    @ObservedObject var usage: SystemUsage
    @ObservedObject var tools: ToolsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 3.5) {
            meter("Processor", usage.processor ?? 0)
            meter("Memory", usage.memory)
            row("Network") {
                Label(usage.down, systemImage: "arrow.down").labelStyle(.titleAndIcon)
                    .accessibilityLabel("Down \(usage.down), up \(usage.up)")
            }
            if let device = tools.devices.min(by: { $0.percent < $1.percent }) {
                row(device.name) { Text("\(device.percent)%").foregroundStyle(device.percent <= DeviceBattery.lowAt ? Color.orange : .white) }
            }
            if let assistant = tools.assistant {
                row("Claude Code") { Text("\(AssistantUsage.short(assistant.tokens)) tokens") }
            }
        }
        .font(.system(size: 10, weight: .medium))
        .monospacedDigit()
    }

    private func row<Value: View>(_ name: String, @ViewBuilder _ value: () -> Value) -> some View {
        HStack(spacing: 6) {
            Text(name).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 0)
            value().lineLimit(1).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private func meter(_ name: String, _ share: Double) -> some View {
        row(name) {
            HStack(spacing: 6) {
                Capsule().fill(.white.opacity(0.2)).frame(width: 40, height: 4)
                    .overlay(alignment: .leading) { Capsule().fill(share > 0.85 ? Color.orange : .white).frame(width: 40 * share) }
                    .animation(.easeOut(duration: 0.4), value: share)
                Text("\(Int((share * 100).rounded()))%").rolling(share).frame(width: 30, alignment: .trailing)
            }
        }
    }
}

private struct ButtonGrid: View {
    @ObservedObject var tools: ToolsModel
    @ObservedObject var awake: KeepAwake

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                tool("person.crop.square", "Mirror", action: tools.mirror.turnOn)
                tool("eyedropper", "Color", action: tools.pickColor)
            }
            HStack(spacing: 8) {
                tool(awake.isOn ? "cup.and.saucer.fill" : "cup.and.saucer", "Awake", isOn: awake.isOn) { awake.set(!awake.isOn) }
                Menu {
                    if tools.shortcuts.isEmpty { Text("No shortcuts yet") }
                    ForEach(tools.shortcuts, id: \.self) { name in Button(name) { tools.run(shortcut: name) } }
                } label: {
                    face("square.2.layers.3d", "Shortcuts", isOn: false)
                }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            }
        }
    }

    private func tool(_ symbol: String, _ name: String, isOn: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { face(symbol, name, isOn: isOn) }.buttonStyle(.plain).accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func face(_ symbol: String, _ name: String, isOn: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium)).frame(height: 17)
            Text(name).font(.system(size: 10, weight: .medium))
        }
        .foregroundStyle(isOn ? Color.black : .white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            if isOn { shape.fill(.white.opacity(0.92)) } else { GlassPane(shape: shape, strength: 0.8) }
        }
        .contentShape(Rectangle())
    }
}
