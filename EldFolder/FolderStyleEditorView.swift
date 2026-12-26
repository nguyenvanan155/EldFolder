import PhotosUI
import SwiftUI

struct FolderStyleEditorView: View {
    @Binding var folder: Folder
    @State private var photoItem: PhotosPickerItem?

    private let symbols = [
        "square.grid.3x3.fill", "folder.fill", "star.fill", "heart.fill",
        "gamecontroller.fill", "music.note", "camera.fill", "message.fill",
        "briefcase.fill", "graduationcap.fill", "cart.fill", "house.fill",
        "bolt.fill", "flame.fill", "leaf.fill", "airplane",
        "dumbbell.fill", "book.fill", "film.fill", "globe",
    ]
    private let emojis = ["📁", "⭐️", "❤️", "🎮", "🎵", "📸", "💬", "💼",
                          "🎓", "🛒", "🏠", "⚡️", "🔥", "🌿", "✈️", "💪"]

    var body: some View {
        Form {
            Section("style.preview") {
                HStack {
                    Spacer()
                    FolderIconView(folder: folder, size: 96)
                    Spacer()
                }
                .listRowBackground(Color.clear)
            }

            Section("style.kind") {
                Picker("style.kind", selection: $folder.style.iconKind) {
                    Text("style.kind.symbol").tag(FolderIconKind.sfSymbol)
                    Text("style.kind.emoji").tag(FolderIconKind.emoji)
                    Text("style.kind.gradient").tag(FolderIconKind.gradient)
                    Text("style.kind.photo").tag(FolderIconKind.customImage)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                switch folder.style.iconKind {
                case .sfSymbol:
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5),
                              spacing: 12) {
                        ForEach(symbols, id: \.self) { symbol in
                            Button {
                                folder.style.symbolName = symbol
                                Haptics.tap()
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(folder.style.symbolName == symbol
                                                  ? Color.accentColor.opacity(0.25)
                                                  : Color.secondary.opacity(0.12)))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(symbol)
                            .accessibilityAddTraits(
                                folder.style.symbolName == symbol ? .isSelected : [])
                        }
                    }
                case .emoji:
                    TextField("style.emoji", text: $folder.style.emoji)
                        .font(.title2)
                        .onChange(of: folder.style.emoji) { _, newValue in
                            // Chỉ giữ một emoji/ký tự đầu tiên
                            if newValue.count > 1 {
                                folder.style.emoji = String(newValue.prefix(1))
                            }
                        }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8),
                              spacing: 8) {
                        ForEach(emojis, id: \.self) { emoji in
                            Button {
                                folder.style.emoji = emoji
                            } label: {
                                Text(emoji)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(emoji)
                        }
                    }
                case .gradient:
                    EmptyView()
                case .customImage:
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("style.choosePhoto", systemImage: "photo.on.rectangle")
                    }
                }
            }

            Section {
                ColorPicker("style.color1", selection: colorBinding(\.colorHex1), supportsOpacity: false)
                ColorPicker("style.color2", selection: colorBinding(\.colorHex2), supportsOpacity: false)
                Picker("style.corner", selection: $folder.style.cornerStyle) {
                    Text("corner.rounded").tag(CornerStyle.rounded)
                    Text("corner.squircle").tag(CornerStyle.squircle)
                    Text("corner.circle").tag(CornerStyle.circle)
                    Text("corner.sharp").tag(CornerStyle.sharp)
                }
                Picker("style.background", selection: $folder.style.backgroundStyle) {
                    Text("style.background.gradient").tag(FolderBackgroundStyle.gradient)
                    Text("style.background.solid").tag(FolderBackgroundStyle.solid)
                    Text("style.background.transparent").tag(FolderBackgroundStyle.transparent)
                }
                HStack {
                    Text("style.iconSize")
                    Slider(value: $folder.style.iconScale, in: 0.7...1.0, step: 0.05)
                }
                Toggle("style.showNames", isOn: $folder.style.showNames)
                Toggle("Liquid Glass", isOn:$folder.style.design.glass)
                if folder.style.backgroundStyle == .transparent {
                    Picker("style.transparentMode", selection: $folder.style.frostedTransparent) {
                        Text("style.transparentFull").tag(false)
                        Text("style.transparentFrosted").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                HStack {
                    Text("style.brightness")
                    Slider(value: $folder.style.brightness, in: -0.5...0.5, step: 0.05)
                }
                HStack {
                    Text("style.opacity")
                    Slider(value: $folder.style.opacity, in: 0.1...1.0, step: 0.05)
                    Text("\(Int(folder.style.opacity * 100))%")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Toggle("style.darkenDark", isOn: $folder.style.darkenInDarkMode)
                Picker("style.iconAppearance", selection: $folder.style.iconAppearance) {
                    Text("style.appearance.default").tag("default")
                    Text("style.appearance.light").tag("light")
                    Text("style.appearance.dark").tag("dark")
                }
                .pickerStyle(.segmented)
            }
        }
        .navigationTitle("style.title")
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                defer { photoItem = nil }
                guard let data = try? await item.loadTransferable(type: Data.self) else { return }
                let cropped = await Task.detached {
                    UIImage(data: data)?.centerCroppedSquare()
                }.value
                guard let cropped else { return }
                let fileName = "folder-\(folder.id).png"
                if IconStore.save(image: cropped, fileName: fileName) != nil {
                    folder.style.customImageFileName = fileName
                }
            }
        }
    }

    private func colorBinding(_ keyPath: WritableKeyPath<FolderStyle, String>) -> Binding<Color> {
        Binding(
            get: { Color(hex: folder.style[keyPath: keyPath]) },
            set: { folder.style[keyPath: keyPath] = $0.hexString }
        )
    }
}
