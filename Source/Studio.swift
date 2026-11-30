import SwiftUI
import UniformTypeIdentifiers

@main struct StripeAtelierApp: App {
    @StateObject private var press = Press()
    var body: some Scene { WindowGroup { Studio(press: press) } }
}

struct PrintFile: FileDocument {
    static var readableContentTypes: [UTType] { [.png] }
    let bytes: Data
    init(bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: bytes) }
}

struct Studio: View {
    @ObservedObject var press: Press
    @Environment(\.horizontalSizeClass) private var size
    @State private var gallery = false
    @State private var carving = false
    @State private var broad = false
    @State private var draftCut: Cut?
    @State private var exportFile: PrintFile?
    @State private var export = false
    @State private var registration: Double?
    @State private var renaming = false
    @State private var newTitle = ""
    private let charcoal = paint(0x332820)
    private let red = paint(0x962E28)
    private let ground = paint(0xF5F1E8)

    var body: some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .center) {
                            Text("Tigavrot").font(.system(.largeTitle, design: .serif).weight(.semibold))
                            Spacer()
                            Button { gallery = true } label: { Image(systemName: "square.grid.2x2").font(.title3).frame(width: 44, height: 44) }
                                .accessibilityLabel(Text("Print drawer")).accessibilityIdentifier("drawer")
                        }.id("benchTop")
                        Rectangle().fill(charcoal).frame(height: 2)
                        if size == .regular && geo.size.width > 680 {
                            HStack(alignment: .top, spacing: 30) {
                                bench.frame(maxWidth: .infinity)
                                controls.frame(width: min(355, geo.size.width * 0.38))
                            }
                        } else { bench; controls }
                        editions
                    }.padding(.horizontal, size == .regular ? 32 : 18).padding(.vertical, 10)
                    .frame(maxWidth: 1120)
                    .frame(maxWidth: .infinity)
                }
                .scrollDisabled(carving && draftCut != nil)
                .onChange(of: press.drawer.current) { _, _ in proxy.scrollTo("benchTop", anchor: .top) }
            }
        }
        .background(ground).foregroundStyle(charcoal).tint(red).preferredColorScheme(.light)
        .sheet(isPresented: $gallery) { DrawerView(press: press).presentationDragIndicator(.visible) }
        .alert("Name this print", isPresented: $renaming) {
            TextField("Print name", text: $newTitle)
            Button("Save") { press.edit { $0.name = String(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60)) } }
            Button("Cancel", role: .cancel) {}
        }
        .alert("The file could not be opened or saved.", isPresented: $press.problem) { Button("OK") {} }
        .fileExporter(isPresented: $export, document: exportFile, contentType: .png, defaultFilename: press.current.title) { result in
            if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError { press.problem = true }
            exportFile = nil
        }
    }

    private var currentPreview: Impression {
        var item = press.current
        item.shift = registration ?? item.shift
        return item
    }
    private var bench: some View {
        VStack(spacing: 10) {
            HStack {
                Button { newTitle = press.current.title; renaming = true } label: {
                    HStack { Text(verbatim: press.current.title).font(.title3.weight(.medium)); Image(systemName: "pencil").font(.caption) }
                }.accessibilityIdentifier("rename")
                Spacer()
                Button { press.undo() } label: { Image(systemName: "arrow.uturn.backward").frame(width: 40, height: 40) }
                    .disabled(press.past.isEmpty).accessibilityLabel(Text("Undo")).accessibilityIdentifier("undo")
                Button { press.redo() } label: { Image(systemName: "arrow.uturn.forward").frame(width: 40, height: 40) }
                    .disabled(press.future.isEmpty).accessibilityLabel(Text("Redo"))
            }
            ZStack {
                paint(0xE0D9CA)
                let preview = currentPreview
                PrintSheet(print: preview, liveCut: draftCut)
                    .background(.clear)
                    .overlay {
                        if carving {
                            GeometryReader { g in
                                Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let point = CutPoint(x: min(1,max(0,value.location.x/g.size.width)), y: min(1,max(0,value.location.y/g.size.height)))
                                        if draftCut == nil { draftCut = Cut(points: [], width: broad ? 0.045 : 0.017) }
                                        if draftCut?.points.last != point { draftCut?.points.append(point) }
                                    }.onEnded { _ in
                                        if let cut = draftCut { press.edit { $0.cuts.append(cut) } }
                                        draftCut = nil
                                    })
                            }
                        }
                    }
                    .shadow(color: .black.opacity(0.18), radius: 5, y: 3).padding(14)
            }.aspectRatio(size == .regular ? 0.87 : 1.12, contentMode: .fit)
            .accessibilityIdentifier("printingSurface")
            HStack {
                Button { carving.toggle(); draftCut = nil } label: {
                    Label { Text(verbatim: words(carving ? "Finish carving" : "Carve by hand")) } icon: { Image(systemName: carving ? "checkmark" : "pencil.tip") }
                }.buttonStyle(.bordered).accessibilityIdentifier("carve")
                Spacer()
                if carving {
                    Button { broad.toggle() } label: { Text(verbatim: words(broad ? "Broad cut" : "Fine cut")) }.buttonStyle(.bordered)
                } else {
                    Button { makeExport() } label: { Label("Export PNG", systemImage: "square.and.arrow.up").foregroundStyle(.white) }
                        .buttonStyle(.borderedProminent).accessibilityIdentifier("export")
                }
            }
        }
    }
    private let editionsList = [
        Impression(block: 4, ink: 1, layout: 2, shift: 0.9),
        Impression(block: 2, ink: 4, layout: 1, shift: 0.15),
        Impression(block: 5, ink: 2, layout: 0, shift: 0.8)
    ]
    private var editions: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            heading("Start from a print")
            HStack(alignment: .top, spacing: 10) {
                ForEach(Array(editionsList.enumerated()), id: \.offset) { index, design in
                    Button { press.makeEdition(design) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            PrintSheet(print: design)
                                .frame(maxHeight: size == .regular ? 225 : 120)
                                .frame(maxWidth: .infinity)
                                .padding(8).background(paint(0xE6DFD2))
                            HStack(spacing: 5) { Image(systemName: "plus.circle"); Text(verbatim: design.title).font(.caption.weight(.medium)) }
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("preset" + String(index))
                }
            }
        }.padding(.bottom,12)
    }
    private func heading(_ text: String) -> some View {
        Text(verbatim: words(text).uppercased()).font(.system(.caption, design: .monospaced).weight(.bold)).tracking(1.4)
    }
    private var controls: some View {
        VStack(alignment: .leading, spacing: 13) {
            heading("Woodblocks")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 6) {
                ForEach(blockNames.indices, id: \.self) { i in
                    Button { press.edit { $0.block = i } } label: {
                        Image("Block\(i)").renderingMode(.template).resizable().scaledToFit().padding(5)
                            .aspectRatio(1, contentMode: .fit).foregroundStyle(charcoal)
                            .background(press.current.block == i ? paint(0xFFDCA4) : .white.opacity(0.6))
                            .border(press.current.block == i ? red : charcoal.opacity(0.18), width: press.current.block == i ? 2 : 1)
                    }.accessibilityLabel(Text(verbatim: words(blockNames[i]))).accessibilityIdentifier("block\(i)")
                }
            }
            Divider()
            HStack { heading("Ink pair"); Spacer(); Text(verbatim: words(inkNames[press.current.ink])).font(.caption) }
            HStack(spacing: 5) {
                ForEach(inks.indices, id: \.self) { i in
                    Button { press.edit { $0.ink = i } } label: {
                        HStack(spacing: 0) { paint(inks[i].0); paint(inks[i].1) }
                            .frame(height: 32).padding(3).overlay(Rectangle().stroke(i == press.current.ink ? charcoal : .clear, lineWidth: 2))
                    }.accessibilityLabel(Text(verbatim: words(inkNames[i]))).accessibilityIdentifier("ink\(i)")
                }
            }
            heading("Composition")
            Picker("Composition", selection: Binding(get: { press.current.layout }, set: { i in press.edit { $0.layout = i } })) {
                ForEach(layoutNames.indices, id: \.self) { i in Text(verbatim: words(layoutNames[i])).tag(i) }
            }.pickerStyle(.segmented)
            Toggle("Mirror block", isOn: Binding(get: { press.current.flipped }, set: { f in press.edit { $0.flipped = f } }))
            HStack {
                Text("Ink offset")
                Slider(value: Binding(get: { registration ?? press.current.shift }, set: { registration = $0 }), in: 0...1) { active in
                    if !active, let v = registration { press.edit { $0.shift = v }; registration = nil }
                }.accessibilityLabel(Text("Ink offset"))
            }
        }.padding(.bottom, 14)
    }
    @MainActor private func makeExport() {
        let sheet = PrintSheet(print: press.current).frame(width: 1024, height: 1280)
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 2
        guard let data = renderer.uiImage?.pngData() else { press.problem = true; return }
        exportFile = PrintFile(bytes: data); export = true
    }
}

struct DrawerView: View {
    @ObservedObject var press: Press
    @Environment(\.dismiss) var dismiss
    @State private var delete: UUID?
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 135))], spacing: 16) {
                    ForEach(press.drawer.prints) { item in
                        VStack(alignment: .leading) {
                            Button { press.open(item.id); dismiss() } label: { PrintSheet(print: item) }
                            HStack {
                                Text(verbatim: item.title).lineLimit(2)
                                Spacer()
                                Button { delete = item.id } label: { Image(systemName: "trash") }
                                    .accessibilityLabel(Text("Delete print"))
                            }
                        }
                    }
                }.padding()
            }.background(paint(0xF5F1E8))
            .navigationTitle("Print drawer")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button("Duplicate current") { press.add(copy: true); dismiss() }.accessibilityIdentifier("duplicate")
                    Spacer()
                    Button("New print") { press.add(copy: false); dismiss() }
                }
            }
            .confirmationDialog("Delete this print?", isPresented: Binding(get: { delete != nil }, set: { if !$0 { delete = nil } })) {
                Button("Delete print", role: .destructive) { if let id = delete { press.remove(id) }; delete = nil }
            }
        }.tint(paint(0x962E28)).preferredColorScheme(.light)
    }
}
