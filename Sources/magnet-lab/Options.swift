import CoreGraphics
import MagnetDomain
import MagnetPlatform

/// Command-line options: `--name value` pairs and flags; whatever's left are positional arguments.
struct Options {
    private var named: [String: String] = [:]
    private var repeated: [String: [String]] = [:]
    private var flags: Set<String> = []
    private(set) var rest: [String] = []

    init(_ arguments: [String]) {
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            if argument.hasPrefix("--") {
                let name = String(argument.dropFirst(2))
                if index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") {
                    named[name] = arguments[index + 1]
                    repeated[name, default: []].append(arguments[index + 1])
                    index += 1
                } else {
                    flags.insert(name)
                }
            } else {
                rest.append(argument)
            }
            index += 1
        }
    }

    func string(_ name: String) -> String? { named[name] }
    func double(_ name: String) -> Double? { named[name].flatMap(Double.init) }
    func flag(_ name: String) -> Bool { flags.contains(name) }
    func point(_ name: String) -> CGPoint? { named[name].flatMap(Self.point) }
    /// Every `--name X,Y,W,H`.
    func rects(_ name: String) -> [CGRect] { (repeated[name] ?? []).compactMap(Self.rect) }

    /// `--display 3440x1440`: a made-up display with a 33 pt menu bar; else the real main display.
    @MainActor
    func display() -> Display {
        if let text = named["display"] {
            let parts = text.lowercased().split(separator: "x").compactMap { Double($0) }
            if parts.count == 2 {
                let frame = CGRect(x: 0, y: 0, width: parts[0], height: parts[1])
                return Display(frame: frame, visibleFrame: CGRect(x: 0, y: 0, width: parts[0], height: parts[1] - 33))
            }
        }
        return Screens().displays.first ?? Display(frame: CGRect(x: 0, y: 0, width: 3440, height: 1440),
                                                   visibleFrame: CGRect(x: 0, y: 0, width: 3440, height: 1407))
    }

    /// "X,Y".
    static func point(_ text: String) -> CGPoint? {
        let parts = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        return parts.count == 2 ? CGPoint(x: parts[0], y: parts[1]) : nil
    }

    /// "X,Y,W,H".
    static func rect(_ text: String) -> CGRect? {
        let parts = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        return parts.count == 4 ? CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3]) : nil
    }
}

extension CGRect {
    var text: String { "x \(Int(minX)) y \(Int(minY)) w \(Int(width)) h \(Int(height))" }
}

extension CGPoint {
    var text: String { "\(Int(x)),\(Int(y))" }
}
