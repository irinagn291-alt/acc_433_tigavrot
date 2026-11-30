import SwiftUI

struct CutPoint: Codable, Equatable { var x: Double; var y: Double }
struct Cut: Codable, Equatable { var points: [CutPoint]; var width: Double }
struct Impression: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var block = 0
    var ink = 0
    var layout = 0
    var shift = 0.42
    var flipped = false
    var cuts: [Cut] = []
    var title: String { name.isEmpty ? words(blockNames[block]) : name }
}

let blockNames = ["Sentinel", "Leap", "Slumber", "Lookout", "Bamboo", "Playmates"]
let layoutNames = ["Sun disc", "Waves", "Repeat"]
let inkNames = ["Vermilion", "Lagoon", "Mulberry", "Ochre", "Indigo", "Fern"]
func words(_ text: String) -> String { NSLocalizedString(text, comment: "") }
func paint(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
}
let inks = [
    (0x75271F, 0xED7B49, 0xFFE5AF), (0x074349, 0x65B7A1, 0xEBE9CA),
    (0x4C244B, 0xD18CA3, 0xF3DBCD), (0x493726, 0xE4A53D, 0xF7EAC3),
    (0x1C3459, 0x789CBD, 0xE7E8DA), (0x243E28, 0x9EA456, 0xEDE8CE)
]

struct PrintSheet: View {
    let print: Impression
    var liveCut: Cut? = nil
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let (dark, bright, light) = inks[print.ink]
            let paper = paint(light), key = paint(dark), accent = paint(bright)
            let page = CGRect(origin: .zero, size: size)
            context.fill(Path(page), with: .color(paper))
            let margin = w * 0.065
            let plate = page.insetBy(dx: margin, dy: margin)
            context.stroke(Path(plate), with: .color(key.opacity(0.7)), lineWidth: w * 0.002)
            var panel = context
            panel.clip(to: Path(plate.insetBy(dx: w * 0.012, dy: w * 0.012)))
            let motif = Image("Block\(print.block)").renderingMode(.template)
            func stamp(_ box: CGRect) {
                var layer = panel
                if print.flipped { layer.translateBy(x: box.midX * 2, y: 0); layer.scaleBy(x: -1, y: 1) }
                var mask = layer.resolve(motif)
                mask.shading = .color(accent)
                layer.draw(mask, in: box.offsetBy(dx: w * 0.037 * print.shift, dy: -w * 0.018 * print.shift))
                mask.shading = .color(key)
                layer.draw(mask, in: box)
            }
            switch print.layout {
            case 1:
                for row in 0..<11 {
                    let y = h * 0.16 + CGFloat(row) * h * 0.072
                    var wave = Path()
                    wave.move(to: CGPoint(x: -w * 0.3, y: y))
                    wave.addQuadCurve(to: CGPoint(x: w * 1.3, y: y - h * 0.08),
                                      control: CGPoint(x: w * 0.52, y: y + h * 0.21))
                    panel.stroke(wave, with: .color(accent.opacity(0.84)), lineWidth: w * 0.018)
                }
                stamp(.init(x: w * 0.095, y: (h - w * 0.81) / 2, width: w * 0.81, height: w * 0.81))
            case 2:
                for row in 0..<3 {
                    for col in 0..<2 {
                        let side = min(plate.width / 2, plate.height / 3) * 0.94
                        let cx = plate.minX + plate.width * (CGFloat(col) + 0.5) / 2
                        let cy = plate.minY + plate.height * (CGFloat(row) + 0.5) / 3
                        stamp(.init(x: cx - side / 2, y: cy - side / 2, width: side, height: side))
                    }
                }
            default:
                let disc = CGRect(x: w * 0.20, y: h * 0.15, width: w * 0.61, height: w * 0.61)
                panel.fill(Path(ellipseIn: disc), with: .color(accent))
                for i in 0..<7 {
                    let y = h * 0.69 + CGFloat(i) * h * 0.024
                    panel.fill(Path(CGRect(x: 0, y: y, width: w, height: h * 0.004)), with: .color(accent))
                }
                stamp(.init(x: w * 0.08, y: (h - w * 0.84) * 0.52, width: w * 0.84, height: w * 0.84))
            }
            for cut in print.cuts + (liveCut.map { [$0] } ?? []) {
                guard let first = cut.points.first else { continue }
                func position(_ p: CutPoint) -> CGPoint { CGPoint(x: p.x * w, y: p.y * h) }
                let p = position(first), width = cut.width * w
                if cut.points.count == 1 {
                    panel.fill(Path(ellipseIn: CGRect(x: p.x-width/2, y: p.y-width/2, width: width, height: width)), with: .color(paper))
                } else {
                    var path = Path(); path.move(to: p)
                    for point in cut.points.dropFirst() { path.addLine(to: position(point)) }
                    panel.stroke(path, with: .color(paper), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                }
            }
            // Fine deterministic paper flecks retain their position in the exported impression.
            var grain = Path()
            for i in 0..<310 {
                let x = CGFloat((i * 253 + i * i * 19) % 997) / 997 * w
                let y = CGFloat((i * 137 + i * i * 3) % 991) / 991 * h
                grain.addRect(CGRect(x: x, y: y, width: w * 0.002, height: h * 0.0012))
            }
            context.fill(grain, with: .color(key.opacity(0.17)))
        }
        .aspectRatio(4 / 5, contentMode: .fit)
        .accessibilityLabel(Text(verbatim: print.title))
    }
}

@MainActor final class Press: ObservableObject {
    struct Drawer: Codable { var prints: [Impression]; var current: UUID }
    @Published private(set) var drawer: Drawer
    @Published var problem = false
    @Published private(set) var past: [Impression] = []
    @Published private(set) var future: [Impression] = []
    private let url: URL
    var current: Impression { drawer.prints.first { $0.id == drawer.current } ?? drawer.prints[0] }
    init() {
        let first = Impression()
        url = URL.applicationSupportDirectory.appending(path: "print-drawer.json")
        drawer = Drawer(prints: [first], current: first.id)
        if FileManager.default.fileExists(atPath: url.path) {
            do {
                let saved = try JSONDecoder().decode(Drawer.self, from: Data(contentsOf: url))
                if !saved.prints.isEmpty, saved.prints.allSatisfy({ blockNames.indices.contains($0.block) && inks.indices.contains($0.ink) && layoutNames.indices.contains($0.layout) }) { drawer = saved }
                else { problem = true }
            } catch { problem = true }
        }
    }
    func save() {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(drawer).write(to: url, options: .atomic)
        } catch { problem = true }
    }
    func edit(_ change: (inout Impression) -> Void) {
        var next = current; change(&next)
        guard next != current else { return }
        past.append(current); if past.count > 45 { past.removeFirst() }
        future.removeAll(); replace(next)
    }
    private func replace(_ item: Impression) {
        guard let index = drawer.prints.firstIndex(where: { $0.id == item.id }) else { return }
        drawer.prints[index] = item; save()
    }
    func undo() { guard let last = past.popLast() else { return }; future.append(current); replace(last) }
    func redo() { guard let next = future.popLast() else { return }; past.append(current); replace(next) }
    func open(_ id: UUID) {
        guard drawer.prints.contains(where: { $0.id == id }) else { return }
        drawer.current = id; past.removeAll(); future.removeAll(); save()
    }
    func add(copy: Bool) {
        var next = copy ? current : Impression()
        next.id = UUID()
        if copy { next.name = current.title + " II" }
        drawer.prints.insert(next, at: 0); open(next.id)
    }
    func makeEdition(_ preset: Impression) {
        var next = preset
        next.id = UUID()
        drawer.prints.insert(next, at: 0)
        open(next.id)
    }
    func remove(_ id: UUID) {
        drawer.prints.removeAll { $0.id == id }
        if drawer.prints.isEmpty { drawer.prints = [Impression()] }
        open(drawer.prints.contains { $0.id == drawer.current } ? drawer.current : drawer.prints[0].id)
    }
}
