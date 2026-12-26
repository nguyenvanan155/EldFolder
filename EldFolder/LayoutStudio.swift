import SwiftUI
import PhotosUI

struct LayoutStudio: View {
    @Binding var folder: Folder
    @Binding var size: Int
    @State private var photo: PhotosPickerItem?
    @State private var failed = false
    @Environment(\.dismiss) private var close
    private var grid: GridDimensions { folder.style.design.grid(size) }
    private func dimension(_ key:WritableKeyPath<GridDimensions,Int>) -> Binding<Int> {
        Binding(get:{grid[keyPath:key]}, set:{ value in
            var layout = grid
            layout[keyPath:key] = value
            folder.style.design.layouts[String(size)] = layout
        })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Cỡ widget",selection:$size) {
                        Text("Nhỏ").tag(0)
                        Text("Vừa").tag(1)
                        Text("Lớn").tag(2)
                    }.pickerStyle(.segmented)
                    HStack { Spacer(); mock; Spacer() }
                    Stepper("Hàng  \(grid.rows)",value:dimension(\.rows),in:1...7)
                    Stepper("Cột  \(grid.columns)",value:dimension(\.columns),in:1...7)
                    Button("Tự động") { folder.style.design.layouts.removeValue(forKey:String(size)) }
                } footer: {
                    Text("\(grid.rows * grid.columns) ô. Để hàng và cột trong Sửa tiện ích ở 0 để dùng lưới này. Lưới dày trên widget nhỏ sẽ khó chạm.")
                }
                Section("Nền widget") {
                    Toggle("Liquid Glass",isOn:$folder.style.design.glass)
                    if folder.style.design.glass {
                        PhotosPicker(selection:$photo,matching:.images) {
                            Label("Chọn ảnh nền",systemImage:"photo.on.rectangle")
                        }
                        if failed { Text("Không đọc được ảnh").foregroundStyle(.red) }
                        if folder.style.design.wallpaper != nil {
                            LabeledContent("Vị trí") { Slider(value:$folder.style.design.position,in:0...1) }
                            LabeledContent("Độ mờ") { Slider(value:$folder.style.design.blur,in:0...0.15) }
                            Button("Bỏ ảnh nền") { folder.style.design.wallpaper = nil }
                        }
                        Text("Chọn ảnh nền gốc, rồi căn theo vị trí widget. Mã FX2 chứa ảnh thu nhỏ. Khi chọn Trong suốt hoặc Nhuộm màu trên màn hình chính, iOS có thể thay nền.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section("Biểu tượng") {
                    NavigationLink {
                        PackShelf(app:folder.apps.first ?? Folder.sample.apps[0]) { folder.style.design.pack = $0 }
                    } label: { LabeledContent("Bộ icon",value:folder.style.design.pack?.name ?? "Gốc") }
                    Picker("Giao diện",selection:$folder.style.iconAppearance) {
                        Text("Hệ thống").tag("default")
                        Text("Sáng").tag("light")
                        Text("Tối").tag("dark")
                    }.pickerStyle(.segmented)
                    LabeledContent("Cỡ icon") { Slider(value:$folder.style.iconScale,in:0.7...1) }
                    Toggle("Hiện tên",isOn:$folder.style.showNames)
                }
            }.navigationTitle("Lưới & giao diện").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Xong") { close() } }
            .onChange(of:photo) { _, item in
                guard let item else { return }
                Task {
                    defer { photo = nil }
                    guard let data = try? await item.loadTransferable(type:Data.self), let jpeg = UIImage(data:data)?.widgetJPEG(wallpaper:true) else { failed = true; return }
                    failed = false
                    folder.style.design.wallpaper = jpeg
                }
            }
        }
    }
    private var mock: some View {
        let width:CGFloat = size == 0 ? 151 : 264
        let height: CGFloat = size == 1 ? 127 : size == 0 ? 151 : 264
        let cell = min((width-12)/CGFloat(grid.columns),(height-12)/CGFloat(grid.rows))-4
        return VStack(spacing:4) {
            ForEach(0..<grid.rows,id:\.self) { row in
                HStack(spacing:4) {
                    ForEach(0..<grid.columns,id:\.self) { column in
                        let i = row*grid.columns+column
                        Group {
                            if i > 0, i == grid.rows*grid.columns-1, folder.apps.count > i+1 {
                                Image(systemName:"ellipsis")
                            } else if folder.apps.indices.contains(i), !folder.apps[i].isSpacer {
                                let app = folder.apps[i]
                                VStack(spacing:0) {
                                    AppIconView(app:app,size:cell*folder.style.iconScale*(folder.style.showNames ? 0.78 : 1),
                                                cornerStyle:folder.style.cornerStyle,style:folder.style)
                                    if folder.style.showNames { Text(app.name).font(.system(size:cell*0.16)).lineLimit(1) }
                                }
                            } else { RoundedRectangle(cornerRadius:cell*0.24).fill(.secondary.opacity(0.22)) }
                        }.frame(width:cell,height:cell)
                    }
                }
            }
        }.frame(width:width,height:height)
            .background { Panel(style:folder.style) }.clipShape(RoundedRectangle(cornerRadius:24))
    }
}
