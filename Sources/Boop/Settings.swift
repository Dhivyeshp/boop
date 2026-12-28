import BoopCore
import Foundation

/// Anything that fits in the user defaults.
protocol Storable {
    init?(stored: Any)
    var stored: Any { get }
}

extension Bool: Storable {}
extension Int: Storable {}
extension Double: Storable {}
extension String: Storable {}
extension Data: Storable {}
extension Array: Storable where Element: Storable {}

extension Storable {
    init?(stored: Any) {
        guard let value = stored as? Self else { return nil }
        self = value
    }
    var stored: Any { self }
}

extension Storable where Self: RawRepresentable, RawValue == String {
    init?(stored: Any) { self.init(rawValue: stored as? String ?? "") }
    var stored: Any { rawValue }
}

/// A setting that is kept between launches. A stored value that makes no sense counts as not set.
@propertyWrapper
struct Stored<Value: Storable> {
    private let key: String
    private let usual: Value

    init(wrappedValue: Value, _ key: String) { (self.key, usual) = (key, wrappedValue) }

    var wrappedValue: Value {
        get { UserDefaults.standard.object(forKey: key).flatMap(Value.init(stored:)) ?? usual }
        nonmutating set { UserDefaults.standard.set(newValue.stored, forKey: key) }
    }
}

extension Tint: Storable {
    init?(stored: Any) { self.init(hex: stored as? String ?? "") }
    var stored: Any { hex }

    static let white = Tint(red: 1, green: 1, blue: 1)
}

/// How the open notch looks.
enum Theme: String, CaseIterable, Storable {
    case glass, black, album, color
    var title: String { self == .glass ? "Glass" : self == .black ? "Black" : self == .album ? "Album colors" : "My color" }
}

/// Which screen Boop lives on.
enum DisplayChoice: String, CaseIterable, Storable {
    case automatic, main, pointer
    var title: String { self == .automatic ? "With the notch" : self == .main ? "Main display" : "Follow the pointer" }
}

extension NotchGeometry.Size: Storable {
    var title: String { self == .compact ? "Compact" : self == .regular ? "Regular" : "Large" }
}

/// Whatever needs a permission, sees something private or asks the internet is off until chosen.
enum Settings {
    @Stored("replacesPopUps") static var replacesPopUps = false
    @Stored("keepsClips") static var keepsClips = false
    @Stored("showsNextEvent") static var showsNextEvent = false
    @Stored("hasSeenWelcome") static var hasSeenWelcome = false
    @Stored("pageOrder") static var pageOrder: [String] = []
    @Stored("hiddenPages") static var hiddenPages: [String] = []
    @Stored("size") static var size = NotchGeometry.Size.regular
    @Stored("theme") static var theme = Theme.glass
    @Stored("notchColor") static var notchColor = Tint(red: 0.36, green: 0.2, blue: 0.62)
    @Stored("accent") static var accent = usualAccent
    static let usualAccent = Tint(red: 1, green: 0.62, blue: 0.04)
    /// Of the glass: 1 is as designed, more hides what is behind it.
    @Stored("darkness") static var darkness = 1.0
    @Stored("corners") static var corners = 26.0
    @Stored("hoverDelay") static var hoverDelay = 0.08
    @Stored("bounce") static var bounce = 0.2
    @Stored("isMinimal") static var isMinimal = false
    @Stored("playsSounds") static var playsSounds = true
    @Stored("display") static var display = DisplayChoice.automatic
    @Stored("peeksAtSongs") static var peeksAtSongs = true
    @Stored("showsLyrics") static var showsLyrics = false
    @Stored("swipesSongs") static var swipesSongs = false
    @Stored("boops") static var boops = 0
    @Stored("centersFace") static var centersFace = false
    @Stored("hidesFace") private static var hidesFace = false
    static var showsFace: Bool {
        get { !hidesFace }
        set { hidesFace = !newValue }
    }
}
