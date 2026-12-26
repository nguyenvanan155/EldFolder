import SwiftUI

struct ScreenLayout: View {
    @Binding var folder:Folder
    @State private var page = 0
    @State private var status = ""
    @State private var size = 2
    @State private var design = false
    @Environment(\.dismiss) private var close
    private func count(_ index:Int) -> Int {
        let grid = folder.style.design.grid(index)
        return grid.rows * grid.columns
    }
    private var pages:Int { max(1,(folder.apps.count+count(1)+count(2)-1)/(count(1)+count(2))) }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:14) {
                    HStack {
                        Button { page -= 1 } label: { Image(systemName:"chevron.left.circle.fill") }.disabled(page == 0)
                        Spacer()
                        Text("Trang \(page+1) / \(pages)").font(.headline)
                        Spacer()
                        Button { page += 1 } label: { Image(systemName:"chevron.right.circle.fill") }.disabled(page+1 >= pages)
                    }.font(.title2)
                    pane(false)
                    pane(true)
                    if !status.isEmpty { Text(status).font(.subheadline.bold()).foregroundStyle(.secondary) }
                    Button("Chọn ảnh nền và lưới",systemImage:"photo") { design = true }
                    Text("Đặt hai widget FolderX • Thư mục cùng trang. Sao chép từng mã rồi dán vào Mã FX2 của widget tương ứng. Chọn Thư mục → Dùng mã đã dán, để hàng và cột ở 0. Dán lại sau khi thay đổi.").font(.footnote).foregroundStyle(.secondary)
                }.padding(.horizontal,24)
            }.navigationTitle("Phủ màn hình").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Xong") { close() } }
            .sheet(isPresented:$design) { LayoutStudio(folder:$folder,size:$size) }
            .onChange(of:page) { status = "" }
            .onChange(of:folder) { page = min(page,pages-1); status = "" }
        }
    }

    private func pane(_ lower:Bool) -> some View {
        let part = Personal.pane(folder,page:page,lower:lower)
        let grid = part.style.design.grid(lower ? 1 : 2)
        let width:CGFloat = 252
        let height:CGFloat = lower ? 118 : 264
        let cell = min((width-12)/CGFloat(grid.columns),(height-12)/CGFloat(grid.rows))-4
        return VStack(spacing:6) {
            if !part.apps.isEmpty {
                VStack(spacing:4) {
                    ForEach(0..<grid.rows,id:\.self) { r in
                        HStack(spacing:4) {
                            ForEach(0..<grid.columns,id:\.self) { c in
                                let i = r*grid.columns+c
                                Group {
                                    if part.apps.indices.contains(i), !part.apps[i].isSpacer {
                                        AppIconView(app:part.apps[i],size:cell*part.style.iconScale,
                                                    cornerStyle:part.style.cornerStyle,style:part.style)
                                    } else { Color.clear }
                                }.frame(width:cell,height:cell)
                            }
                        }
                    }
                }.frame(width:width,height:height)
                    .background { Panel(style:part.style) }
                    .clipShape(RoundedRectangle(cornerRadius:24))
                Button {
                    guard let code = FolderCode.encode(part) else { status = "Mã quá dài. Hãy bớt ảnh riêng."; return }
                    UIPasteboard.general.setItems([["public.utf8-plain-text":code]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(900)])
                    status = lower ? "Đã sao chép mã dưới" : "Đã sao chép mã trên"
                    Haptics.tap()
                } label: {
                    Label(lower ? "Mã dưới · Vừa · \(part.apps.count) ô" : "Mã trên · Lớn · \(part.apps.count) ô",systemImage:"doc.on.doc")
                }.buttonStyle(.bordered)
            }
        }
    }
}
