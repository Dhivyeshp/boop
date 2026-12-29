import BoopCore
import SwiftUI

/// Everything that can be changed, a page for each part of Boop.
struct SettingsView: View {
    enum Section: String, CaseIterable {
        case general, look, pages, music, time, alerts, copied, today

        var title: String {
            switch self {
            case .general: return "General"
            case .look: return "Look"
            case .pages: return "Pages"
            case .music: return "Music"
            case .time: return "Time"
            case .alerts: return "Alerts"
            case .copied: return "Copied things"
            case .today: return "Today and weather"
            }
        }

        var symbol: String {
            switch self {
            case .general: return "gearshape"
            case .look: return "paintbrush"
            case .pages: return "rectangle.stack"
            case .music: return "music.note"
            case .time: return "timer"
            case .alerts: return "bell"
            case .copied: return "doc.on.clipboard"
            case .today: return "calendar"
            }
        }
    }

    @ObservedObject var model: NotchModel
    @State var section = Section.general
    @Environment(\.accessibilityReduceTransparency) private var isOpaque

    init(model: NotchModel, section: Section = .general) {
        self.model = model
        _section = State(initialValue: section)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 22) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    FaceView(face: model.face, size: 24)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Boop").font(.system(size: 15, weight: .semibold))
                        Text(Updater.current).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                    }
                }
                .padding(.bottom, 14)
                ForEach(Section.allCases, id: \.self) { item in
                    let isSelected = item == section
                    Button { section = item } label: {
                        Label(item.title, systemImage: item.symbol)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10).frame(height: 30)
                            .background { if isSelected { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.white.opacity(0.14)) } }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .frame(width: 168)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(section.title).font(.system(size: 20, weight: .semibold)).frame(height: 28)
                    page
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 24)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 40)
        .frame(width: GlassWindow.settingsSize.width, height: GlassWindow.settingsSize.height, alignment: .topLeading)
        .background {
            ZStack {
                BehindWindowBlur()
                Color.black.opacity(isOpaque ? 1 : 0.42)
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(.white)
        .tint(Color(Settings.accent.onBlack))
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var page: some View {
        switch section {
        case .general: GeneralSettings(model: model, updater: model.updater)
        case .look: LookSettings(model: model, face: model.face, time: model.time)
        case .pages: PageSettings(model: model)
        case .music: MusicSettings(model: model)
        case .time: TimeSettings(model: model, time: model.time)
        case .alerts: AlertSettings(model: model)
        case .copied: CopiedSettings(model: model, clipboard: model.clipboard)
        case .today: TodaySettings(model: model, calendar: model.calendar, tools: model.tools)
        }
    }
}

// MARK: Building blocks

private struct Card<Content: View>: View {
    var title: String?
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title { Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.7)).padding(.leading, 4) }
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(GlassPane(shape: RoundedRectangle(cornerRadius: 14, style: .continuous), strength: 0.6))
        }
    }
}

private struct Row<Control: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .medium))
                if let detail { Text(detail).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6)).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            control()
        }
        .padding(.vertical, 9)
        .frame(minHeight: 40)
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.08)).frame(height: 0.5) }
    }
}

private struct SwitchRow: View {
    let title: String
    var detail: String?
    let isOn: Bool
    let set: (Bool) -> Void

    var body: some View {
        Row(title: title, detail: detail) {
            Toggle(title, isOn: Binding(get: { isOn }, set: set)).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}

private struct ChoiceRow<Value: Hashable>: View {
    let title: String
    var detail: String?
    let options: [(Value, String)]
    let value: Value
    let set: (Value) -> Void

    var body: some View {
        Row(title: title, detail: detail) {
            Picker(title, selection: Binding(get: { value }, set: set)) {
                ForEach(options, id: \.0) { Text($0.1).tag($0.0) }
            }
            .labelsHidden().pickerStyle(.menu).fixedSize()
        }
    }
}

/// A few good colors, and a way to any other.
private struct ColorRow: View {
    let title: String
    var detail: String?
    let choices: [String]
    var names: [String] = []
    let value: Tint
    let set: (Tint) -> Void

    var body: some View {
        Row(title: title, detail: detail) {
            HStack(spacing: 5) {
                ForEach(Array(choices.enumerated()), id: \.offset) { index, hex in
                    let isChosen = hex == value.hex, name = index < names.count ? names[index] : "\(title) \(hex)"
                    if let tint = Tint(hex: hex) {
                        Button { set(tint) } label: {
                            Circle().fill(Color(tint)).frame(width: 18, height: 18)
                                .overlay { Circle().strokeBorder(.white.opacity(0.25), lineWidth: 0.5) }
                                .overlay { if isChosen { Circle().strokeBorder(.white, lineWidth: 2).padding(-4) } }
                                .padding(4).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).help(name).accessibilityLabel(name)
                        .accessibilityAddTraits(isChosen ? .isSelected : [])
                    }
                }
                ColorPicker("Any color for \(title.lowercased())", selection: Binding(get: { Color(value) }, set: { color in
                    guard let color = NSColor(color).usingColorSpace(.sRGB) else { return }
                    set(Tint(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent))
                }), supportsOpacity: false)
                .labelsHidden().help("Any color")
            }
        }
    }
}

// MARK: Pages

private struct GeneralSettings: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var updater: Updater

    var body: some View {
        Choices(model: model)
        Card {
            SwitchRow(title: "Quiet mode", detail: "Beside the camera, only timers, events and low battery show.", isOn: Settings.isMinimal) { Settings.isMinimal = $0; model.settingsChanged() }
            SwitchRow(title: "Sounds", detail: "Boops pop. Timers always ring.", isOn: Settings.playsSounds) { Settings.playsSounds = $0; model.settingsChanged() }
            ChoiceRow(title: "Boop lives on", options: DisplayChoice.allCases.map { ($0, $0.title) }, value: Settings.display) { Settings.display = $0; model.settingsChanged() }
        }
        Card(title: "Updates") {
            SwitchRow(title: "Look for updates", detail: "Asks GitHub once a day.", isOn: Settings.checksForUpdates) { Settings.checksForUpdates = $0; updater.installWhenQuiet(); model.settingsChanged() }
            if Settings.checksForUpdates {
                SwitchRow(title: "Install updates by itself", detail: installing, isOn: Settings.installsUpdates) { Settings.installsUpdates = $0; updater.installWhenQuiet(); model.settingsChanged() }
            }
            Row(title: updater.release.map { "Boop \($0.version) is out" } ?? "You have \(Updater.current)", detail: status) {
                if let release = updater.release {
                    Button("What's new") { NSWorkspace.shared.open(release.page) }
                    Button("Update") { updater.install() }.disabled(updater.state == .installing)
                } else {
                    Button("Check now") { Task { await updater.check() } }.disabled(updater.state == .checking)
                }
            }
        }
    }

    /// Says what a restart costs with the settings as they are.
    private var installing: String {
        guard Settings.installsUpdates else { return "Nothing is installed until you say so." }
        var text = "While you're away and no timer runs. Boop closes and opens again."
        if Settings.keepsClips, !Settings.storesClips { text += " Copied things are forgotten unless you keep them after quitting." }
        if Settings.replacesPopUps { text += " macOS may ask again to let Boop replace the pop-ups." }
        return text
    }

    private var status: String? {
        switch updater.state {
        case .idle: return nil
        case .checking: return "Checking…"
        case .upToDate: return "That's the latest."
        case .installing: return "Updating. Boop opens again in a moment."
        case let .failed(why): return why
        }
    }
}

private struct LookSettings: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var face: FaceModel
    @ObservedObject var time: TimeModel

    var body: some View {
        Card(title: "The notch") {
            ChoiceRow(title: "Theme", options: Theme.allCases.map { ($0, $0.title) }, value: Settings.theme) { Settings.theme = $0; model.settingsChanged() }
            if Settings.theme == .color {
                ColorRow(title: "Color", detail: "Bright ones are darkened for the text.", choices: ["#5C339E", "#1D4ED8", "#0F766E", "#166534", "#9F1239", "#C2410C"], value: Settings.notchColor) {
                    Settings.notchColor = $0; model.objectWillChange.send()
                }
            }
            ColorRow(title: "Accent", detail: "Timers, dates and ticks.", choices: [Settings.usualAccent.hex, "#FF5C8A", "#C084FC", "#60A5FA", "#34D399", "#FFFFFF"], value: Settings.accent) {
                Settings.accent = $0; model.objectWillChange.send()
            }
            if Settings.theme == .glass || Settings.theme == .album {
                slider("Darkness of the glass", "\(Int((Settings.darkness * 100).rounded()))%", 0.7...1.8, Settings.darkness) { Settings.darkness = $0 }
            }
            slider("Round corners", "\(Int(Settings.corners.rounded()))", 8...40, Settings.corners) { Settings.corners = $0 }
            ChoiceRow(title: "Size", options: NotchGeometry.Size.allCases.map { ($0, $0.title) }, value: Settings.size) { Settings.size = $0; model.settingsChanged() }
            slider("Opens after", String(format: "%.2f s", Settings.hoverDelay), 0...1, Settings.hoverDelay) { Settings.hoverDelay = $0 }
            slider("Bounce", "\(Int((Settings.bounce * 100).rounded()))%", 0...0.5, Settings.bounce) { Settings.bounce = $0 }
        }
        Card(title: "Boop") {
            HStack(spacing: 18) {
                CharacterView(face: face).frame(width: 150, height: 150)
                VStack(alignment: .leading, spacing: 8) {
                    Text("This is your Boop").font(.system(size: 13, weight: .medium))
                    HStack(spacing: 8) {
                        Button("Surprise me") {
                            var generator = SystemRandomNumberGenerator()
                            face.outfit = .random(from: time.log.wardrobe, using: &generator)
                        }
                        Button("Start over") { face.outfit = Outfit() }.disabled(face.outfit == Outfit())
                    }
                    .controlSize(.small)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8)
            // The coats are kept as they are; any other color takes their place.
            ColorRow(title: "Fur", choices: Coat.allCases.map { fur(Outfit(coat: $0)).hex }, names: Coat.allCases.map(\.rawValue.capitalized), value: fur(face.outfit)) { color in
                if let coat = Coat.allCases.first(where: { fur(Outfit(coat: $0)).hex == color.hex }) {
                    (face.outfit.coat, face.outfit.fur) = (coat, nil)
                } else {
                    face.outfit.fur = color
                }
            }
            ColorRow(title: "Eyes", choices: [Outfit.usualEyes.hex, "#3B82F6", "#8B5CF6", "#22A05A", "#B7791F", "#7A4A2B"], value: face.outfit.eyes) { face.outfit.eyes = $0 }
            ChoiceRow(title: "Ears", options: Outfit.Ears.allCases.map { ($0, $0.title) }, value: face.outfit.ears) { face.outfit.ears = $0 }
            ChoiceRow(title: "Wears", options: time.log.wardrobe.map { ($0, $0.title) }, value: face.outfit.extra) { extra in
                face.outfit.extra = extra
                if face.gift == extra { face.gift = .none }
            }
            if face.outfit.extra != .none {
                ColorRow(title: "\(face.outfit.extra.title) color", choices: [Outfit.usualExtra.hex, "#F5B921", "#3B82F6", "#8B5CF6", "#22A05A", "#2B2B33"], value: face.outfit.extraColor) { face.outfit.extraColor = $0 }
            }
        }
        if !time.log.toEarn.isEmpty {
            Card(title: "Still to earn") {
                ForEach(time.log.toEarn, id: \.self) { extra in
                    Row(title: extra.title, detail: time.log.missing(for: extra).map { $0.prefix(1).uppercased() + $0.dropFirst() }) {
                        Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5)).accessibilityLabel("Locked")
                    }
                }
            }
        }
        Card(title: "The small face in the notch") {
            SwitchRow(title: "Show it", detail: "When nothing else is going on.", isOn: Settings.showsFace) { model.setShowsFace($0); model.settingsChanged() }
            ChoiceRow(title: "Place", detail: "Anything else, like music, still shows beside the camera.", options: [(false, "Left of the camera"), (true, "Under the camera")], value: Settings.centersFace) { Settings.centersFace = $0; model.settingsChanged() }
            ChoiceRow(title: "Face", options: FaceStyle.allCases.map { ($0, $0.title) }, value: face.style) { face.style = $0 }
            ColorRow(title: "Color", detail: "White follows the song's cover.", choices: ["#FFFFFF", "#FF8FB1", "#C084FC", "#60A5FA", "#34D399", "#FACC15"], value: face.color) { face.color = $0 }
        }
    }

    private func fur(_ outfit: Outfit) -> Tint {
        let tone = outfit.tone(Outfit.base)
        return outfit.fur ?? Tint(red: tone.x, green: tone.y, blue: tone.z)
    }

    private func slider(_ title: String, _ shown: String, _ range: ClosedRange<Double>, _ value: Double, _ set: @escaping (Double) -> Void) -> some View {
        Row(title: title) {
            HStack(spacing: 10) {
                Slider(value: Binding(get: { value }, set: { set($0); model.objectWillChange.send() }), in: range).frame(width: 150).controlSize(.small)
                    .accessibilityLabel(title).accessibilityValue(shown)
                Text(shown).font(.system(size: 12)).monospacedDigit().foregroundStyle(.white.opacity(0.7)).frame(width: 48, alignment: .trailing)
            }
        }
    }
}

private struct PageSettings: View {
    @ObservedObject var model: NotchModel

    var body: some View {
        Card {
            let all = model.pages.all.compactMap(Page.init)
            ForEach(all, id: \.self) { page in
                let isShown = !model.pages.hidden.contains(page.rawValue)
                Row(title: page.title) {
                    HStack(spacing: 6) {
                        move("chevron.up", "Move \(page.title) up", page, -1).disabled(page == all.first)
                        move("chevron.down", "Move \(page.title) down", page, 1).disabled(page == all.last)
                        Toggle(page.title, isOn: Binding(get: { isShown }, set: { _ in model.arrangePages { $0.toggle(page.rawValue) } }))
                            .labelsHidden().toggleStyle(.switch).controlSize(.small)
                            .disabled(isShown && model.pages.visible.count == 1)
                    }
                }
            }
        }
    }

    private func move(_ symbol: String, _ label: String, _ page: Page, _ step: Int) -> some View {
        Button { model.arrangePages { $0.move(page.rawValue, by: step) } } label: { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).frame(width: 22, height: 22) }
            .buttonStyle(.borderless).help(label).accessibilityLabel(label)
    }
}

private struct MusicSettings: View {
    @ObservedObject var model: NotchModel

    var body: some View {
        Card {
            SwitchRow(title: "Show the title of a new song", detail: "For a moment, beside the camera.", isOn: Settings.peeksAtSongs) { Settings.peeksAtSongs = $0; model.settingsChanged() }
            SwitchRow(title: "Lyrics", detail: "Sends the title, artist and length of each song to lrclib.net, which is free and needs no account.", isOn: Settings.showsLyrics) { Settings.showsLyrics = $0; model.settingsChanged() }
            SwitchRow(title: "Swipe the closed notch to skip", detail: "Two fingers sideways. The notch then waits a little longer before it opens.", isOn: Settings.swipesSongs) { Settings.swipesSongs = $0; model.settingsChanged() }
        }
    }
}

private struct TimeSettings: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var time: TimeModel
    @State private var search = ""

    var body: some View {
        Card(title: "Timers") {
            SwitchRow(title: "Ring again", detail: "Every minute, up to three times, until you open the notch.", isOn: Settings.repeatsRing) { Settings.repeatsRing = $0; model.settingsChanged() }
        }
        Card(title: "Focus sessions") {
            length("Work", Settings.focusWork, 5...120, 5) { Settings.focusWork = $0 }
            length("Break", Settings.focusRest, 1...30, 1) { Settings.focusRest = $0 }
            length("Long break", Settings.focusLongRest, 5...60, 5) { Settings.focusLongRest = $0 }
            Row(title: "Rounds") { stepper("\(Settings.focusRounds)", "Rounds", Settings.focusRounds, 1...8, 1) { Settings.focusRounds = $0 } }
        }
        Card(title: "Clocks") {
            ForEach(time.clocks) { clock in
                Row(title: clock.city, detail: clock.difference(from: .current, at: Date())) { Button("Remove") { time.remove(clock) } }
            }
            if time.clocks.count < TimeModel.mostClocks {
                Row(title: "Add a city") { TextField("Tokyo", text: $search).textFieldStyle(.roundedBorder).frame(width: 150) }
                if search.count > 2, WorldClock.search(search).isEmpty {
                    Row(title: "No city by that name", detail: "Try a bigger one nearby.") { EmptyView() }
                }
                ForEach(WorldClock.search(search)) { clock in
                    Row(title: clock.city, detail: clock.zone.identifier.replacingOccurrences(of: "_", with: " ")) {
                        Button("Add") {
                            time.add(clock)
                            search = ""
                        }
                    }
                }
            }
        }
        Card(title: "Breaks from the screen") {
            ForEach(BreakReminders.Kind.allCases, id: \.self) { kind in
                SwitchRow(title: kind.text, detail: "After \(kind.minutes) minutes at the Mac.", isOn: Settings.breaks.contains(kind.rawValue)) { on in
                    Settings.breaks = Settings.breaks.filter { $0 != kind.rawValue } + (on ? [kind.rawValue] : [])
                    model.settingsChanged()
                }
            }
        }
    }

    private func length(_ title: String, _ value: Int, _ range: ClosedRange<Int>, _ step: Int, _ set: @escaping (Int) -> Void) -> some View {
        Row(title: title) { stepper("\(value) min", title, value, range, step, set) }
    }

    private func stepper(_ shown: String, _ title: String, _ value: Int, _ range: ClosedRange<Int>, _ step: Int, _ set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 8) {
            Text(shown).font(.system(size: 12)).monospacedDigit().foregroundStyle(.white.opacity(0.7))
            Stepper(title, value: Binding(get: { value }, set: { set($0); model.objectWillChange.send(); time.objectWillChange.send() }), in: range, step: step).labelsHidden()
                .accessibilityLabel(title).accessibilityValue(shown)
        }
    }
}

private struct AlertSettings: View {
    @ObservedObject var model: NotchModel
    @StateObject private var assistant = AssistantSwitch()
    @State private var hasCopied = false

    var body: some View {
        Card(title: "Claude Code") {
            SwitchRow(title: "Tell me when Claude is done or needs me", detail: assistant.problem ?? AssistantSwitch.detail, isOn: assistant.isOn, set: assistant.set)
            if assistant.isOn { Row(title: "See how it looks") { Button("Try it") { model.show(.approve) } } }
        }
        Card {
            SwitchRow(title: "Microphone and camera", detail: "When an app starts or stops using them. Headsets with a microphone built in aren't covered.", isOn: Settings.alertsMedia) { Settings.alertsMedia = $0; model.settingsChanged() }
            SwitchRow(title: "Going offline", detail: "And coming back.", isOn: Settings.alertsNetwork) { Settings.alertsNetwork = $0; model.settingsChanged() }
            SwitchRow(title: "Caps Lock and keyboard language", isOn: Settings.alertsKeyboard) { Settings.alertsKeyboard = $0; model.settingsChanged() }
            SwitchRow(title: "Low battery on wireless devices", detail: "Mouse, keyboard and headphones, at \(DeviceBattery.lowAt)%.", isOn: Settings.alertsDevices) { Settings.alertsDevices = $0; model.settingsChanged() }
            SwitchRow(title: "Downloads", detail: "macOS asks if Boop may look in your Downloads folder.", isOn: Settings.alertsDownloads) { Settings.alertsDownloads = $0; model.settingsChanged() }
        }
        Card(title: "From other apps and scripts") {
            Row(title: "Builds and long commands", detail: "Paste the setup into Terminal once. Then write boop in front, as in: boop npm run build") {
                Button(hasCopied ? "Copied" : "Copy setup") {
                    NSPasteboard.general.clearContents()
                    hasCopied = NSPasteboard.general.setString(LiveTask.setup, forType: .string)
                }
            }
            Row(title: "Show anything with a link", detail: "open \"boop://show?text=Build+done&symbol=hammer.fill&seconds=5\"") { EmptyView() }.textSelection(.enabled)
        }
    }
}

private struct CopiedSettings: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var clipboard: ClipboardMonitor

    var body: some View {
        Card {
            SwitchRow(title: "Keep what I copy", detail: "The last \(ClipHistory.limit) things. Skips passwords from password managers.", isOn: Settings.keepsClips) { model.setKeepsClips($0); model.settingsChanged() }
            SwitchRow(title: "Keep it after quitting", detail: "Text and files, but not pictures, in a file only you can read. It isn't encrypted.", isOn: Settings.storesClips) { Settings.storesClips = $0; model.settingsChanged() }
        }
        Card(title: "Never keep what is copied from") {
            ForEach(Settings.ignoredApps, id: \.self) { id in
                Row(title: Self.name(of: id)) {
                    Button("Remove") {
                        Settings.ignoredApps.removeAll { $0 == id }
                        model.settingsChanged()
                    }
                }
            }
            Row(title: "Add an app", detail: "One that is open right now.") {
                Menu("Choose") {
                    ForEach(Self.openApps, id: \.self) { id in
                        Button(Self.name(of: id)) {
                            Settings.ignoredApps.append(id)
                            model.settingsChanged()
                        }
                    }
                }
                .fixedSize()
            }
        }
    }

    private static var openApps: [String] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.bundleIdentifier)
            .filter { !Settings.ignoredApps.contains($0) }.sorted { name(of: $0) < name(of: $1) }
    }

    private static func name(of id: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { FileManager.default.displayName(atPath: $0.path) } ?? id
    }
}

private struct TodaySettings: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var calendar: CalendarMonitor
    @ObservedObject var tools: ToolsModel
    @State private var city = ""
    @State private var problem: String?

    var body: some View {
        Card(title: "Calendar") {
            SwitchRow(title: "Events", detail: "Only read on this Mac.", isOn: calendar.readsEvents) { on in
                if on { model.askForEvents() } else { Task { _ = await model.setShowsNextEvent(false) } }
            }
            ForEach(calendar.sources) { source in
                Row(title: source.title) {
                    HStack(spacing: 8) {
                        Circle().fill(Color(nsColor: source.color)).frame(width: 9, height: 9)
                        Toggle(source.title, isOn: Binding(get: { !Settings.hiddenCalendars.contains(source.id) }, set: { on in
                            Settings.hiddenCalendars = Settings.hiddenCalendars.filter { $0 != source.id } + (on ? [] : [source.id])
                            model.settingsChanged()
                        }))
                        .labelsHidden().toggleStyle(.switch).controlSize(.mini)
                    }
                }
            }
            SwitchRow(title: "Reminders due today", detail: "Tick them off from the notch.", isOn: calendar.readsTasks) { on in
                if on { model.askForTasks() } else { Task { _ = await model.setShowsTasks(false) } }
            }
        }
        Card(title: "Weather") {
            Row(title: "City", detail: problem ?? tools.place.map { "Showing \($0.name)" } ?? "Looked up at open-meteo.com. Afterwards only a rough position is sent.") {
                TextField(tools.place?.name ?? "Oslo", text: $city).textFieldStyle(.roundedBorder).frame(width: 104).onSubmit(setCity)
                Button("Set", action: setCity)
            }
            SwitchRow(title: "Fahrenheit", isOn: Settings.usesFahrenheit) { Settings.usesFahrenheit = $0; tools.refreshWeather(now: true); model.settingsChanged() }
        }
        Card(title: "Coding assistant") {
            SwitchRow(title: "Claude Code tokens today", detail: "Added up from the logs in ~/.claude on this Mac. Limits of your plan aren't in there.", isOn: Settings.showsAssistant) { Settings.showsAssistant = $0; model.settingsChanged() }
        }
    }

    /// An empty field turns the weather off.
    private func setCity() {
        Task {
            problem = await tools.setCity(city) ? nil : "Couldn't find that city"
            if problem == nil { city = "" }
        }
    }
}
